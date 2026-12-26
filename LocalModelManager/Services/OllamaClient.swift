import Foundation

enum OllamaAPIError: LocalizedError {
    case invalidURL(String)
    case httpError(Int, String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let u): return "无效的接口地址：\(u)"
        case .httpError(let code, let msg): return "HTTP \(code)：\(msg)"
        case .decodingError(let msg): return "响应解析失败：\(msg)"
        }
    }
}

enum OllamaClient {
    static func fetchVersion(baseURL: String) async throws -> String {
        let url = try makeURL(baseURL, path: "/api/version")
        var req = URLRequest(url: url)
        req.timeoutInterval = 3
        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let v = json["version"] as? String
        {
            return v
        }
        return "unknown"
    }

    static func fetchInstalledModels(baseURL: String) async throws -> [InstalledModel] {
        let url = try makeURL(baseURL, path: "/api/tags")
        var req = URLRequest(url: url)
        req.timeoutInterval = 5
        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let modelsArr = root["models"] as? [[String: Any]]
        else {
            return []
        }

        return modelsArr.compactMap { m in
            guard let name = m["name"] as? String else { return nil }
            let size = (m["size"] as? NSNumber)?.int64Value ?? 0
            let mod = (m["modified_at"] as? String) ?? ""
            let digest = (m["digest"] as? String) ?? ""
            let details = (m["details"] as? [String: Any]) ?? [:]
            let family = (details["family"] as? String) ?? ""
            let paramSize = (details["parameter_size"] as? String) ?? ""
            let quant = (details["quantization_level"] as? String) ?? ""
            let ctx = (details["context_length"] as? NSNumber)?.intValue ?? 0
            let caps = (m["capabilities"] as? [String]) ?? []
            return InstalledModel(
                name: name,
                sizeBytes: size,
                modifiedAt: mod,
                digest: digest,
                family: family,
                parameterSize: paramSize,
                quantization: quant,
                contextLength: ctx,
                capabilities: caps
            )
        }
    }

    static func fetchRunningModels(baseURL: String) async throws -> [RunningModel] {
        let url = try makeURL(baseURL, path: "/api/ps")
        var req = URLRequest(url: url)
        req.timeoutInterval = 4
        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let modelsArr = root["models"] as? [[String: Any]]
        else {
            return []
        }

        return modelsArr.compactMap { m in
            guard let name = m["name"] as? String else { return nil }
            let size = (m["size"] as? NSNumber)?.int64Value ?? 0
            let vram = (m["size_vram"] as? NSNumber)?.int64Value ?? 0
            let exp = (m["expires_at"] as? String) ?? ""
            let ctx = (m["context_length"] as? NSNumber)?.intValue ?? 0
            return RunningModel(
                name: name,
                sizeBytes: size,
                sizeVRAMBytes: vram,
                expiresAt: exp,
                contextLength: ctx
            )
        }
    }

    static func showModelDetails(baseURL: String, modelName: String) async throws -> ModelDetailInfo {
        let url = try makeURL(baseURL, path: "/api/show")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["name": modelName])

        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OllamaAPIError.decodingError("无法解析 /api/show 返回")
        }
        let details = (root["details"] as? [String: Any]) ?? [:]
        return ModelDetailInfo(
            name: modelName,
            parameters: (root["parameters"] as? String) ?? "",
            template: (root["template"] as? String) ?? "",
            modelfile: (root["modelfile"] as? String) ?? "",
            license: (root["license"] as? String) ?? "",
            family: (details["family"] as? String) ?? "",
            parameterSize: (details["parameter_size"] as? String) ?? "",
            quantization: (details["quantization_level"] as? String) ?? ""
        )
    }

    /// Preload model into memory (keepAlive e.g. "10m") or unload immediately (keepAlive = 0).
    static func setModelResidency(baseURL: String, modelName: String, load: Bool, keepAlive: String = "10m") async throws {
        let url = try makeURL(baseURL, path: "/api/generate")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "model": modelName,
            "prompt": "",
            "stream": false,
            "keep_alive": load ? keepAlive : 0
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)
    }

    static func deleteModel(baseURL: String, modelName: String) async throws {
        let url = try makeURL(baseURL, path: "/api/delete")
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["name": modelName])
        let (data, resp) = try await URLSession.shared.data(for: req)
        try verifyHTTP(resp, data: data)
    }

    /// Streams `/api/pull` download progress line-by-line.
    static func pullModel(
        baseURL: String,
        modelName: String,
        onProgress: @escaping @Sendable (String, Int64, Int64) -> Void
    ) async throws {
        let url = try makeURL(baseURL, path: "/api/pull")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 3600
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["name": modelName, "stream": true])

        let (bytes, resp) = try await URLSession.shared.bytes(for: req)
        try verifyHTTP(resp, data: Data())

        for try await line in bytes.lines {
            if Task.isCancelled { break }
            guard let lineData = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any]
            else { continue }

            if let err = obj["error"] as? String {
                throw OllamaAPIError.httpError(500, err)
            }
            let status = (obj["status"] as? String) ?? "下载中..."
            let completed = (obj["completed"] as? NSNumber)?.int64Value ?? 0
            let total = (obj["total"] as? NSNumber)?.int64Value ?? 0
            onProgress(status, completed, total)
        }
    }

    /// Runs a real short prompt benchmark and returns TTFT + tokens/sec.
    static func benchmarkModel(baseURL: String, modelName: String) async throws -> BenchmarkResult {
        let url = try makeURL(baseURL, path: "/api/chat")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "model": modelName,
            "stream": false,
            "options": ["temperature": 0.2, "num_predict": 64],
            "messages": [
                ["role": "user", "content": "请用一句话简洁介绍一下你自己（不超过35字）。"]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let t0 = Date()
        let (data, resp) = try await URLSession.shared.data(for: req)
        let wallSec = Date().timeIntervalSince(t0)
        try verifyHTTP(resp, data: data)

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OllamaAPIError.decodingError("测试响应不是合法 JSON")
        }

        let evalCount = (root["eval_count"] as? NSNumber)?.intValue ?? 0
        let evalDurNs = (root["eval_duration"] as? NSNumber)?.doubleValue ?? 0
        let promptDurNs = (root["prompt_eval_duration"] as? NSNumber)?.doubleValue ?? 0
        let loadDurNs = (root["load_duration"] as? NSNumber)?.doubleValue ?? 0

        let tps = evalDurNs > 0 ? (Double(evalCount) / (evalDurNs / 1_000_000_000.0)) : 0
        let ttft = (promptDurNs + loadDurNs) > 0 ? ((promptDurNs + loadDurNs) / 1_000_000_000.0) : wallSec

        var reply = ""
        if let msg = root["message"] as? [String: Any], let content = msg["content"] as? String {
            reply = content.replacingOccurrences(
                of: #"<think>[\s\S]*?</think>"#,
                with: "",
                options: .regularExpression
            ).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"

        return BenchmarkResult(
            modelName: modelName,
            ttftSeconds: ttft,
            totalSeconds: wallSec,
            evalCount: evalCount,
            tokensPerSecond: tps,
            sampleReply: reply,
            testedAt: df.string(from: Date())
        )
    }

    static func checkOpenAICompatEndpoint(baseURL: String) async -> (online: Bool, modelCount: Int, latencyMs: Int?) {
        let clean = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let urlStr = clean.hasSuffix("/models") ? clean : "\(clean)/models"
        guard let url = URL(string: urlStr) else { return (false, 0, nil) }

        var req = URLRequest(url: url)
        req.timeoutInterval = 3
        let t0 = Date()
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let ms = Int(Date().timeIntervalSince(t0) * 1000)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return (false, 0, nil)
            }
            var count = 0
            if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = root["data"] as? [[String: Any]]
            {
                count = arr.count
            }
            return (true, count, ms)
        } catch {
            return (false, 0, nil)
        }
    }

    // MARK: - Helpers

    private static func makeURL(_ baseURL: String, path: String) throws -> URL {
        let clean = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(clean)\(path)") else {
            throw OllamaAPIError.invalidURL("\(clean)\(path)")
        }
        return url
    }

    private static func verifyHTTP(_ resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else {
            throw OllamaAPIError.decodingError("无有效 HTTP 响应")
        }
        if !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw OllamaAPIError.httpError(http.statusCode, body)
        }
    }
}

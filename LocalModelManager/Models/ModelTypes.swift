import Foundation

enum NavSection: String, CaseIterable, Identifiable {
    case dashboard = "运行监控"
    case models = "模型库管理"
    case guides = "接入教程"
    case logs = "日志与诊断"
    case settings = "配置与多引擎"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .models: return "cube.box.fill"
        case .guides: return "book.pages.fill"
        case .logs: return "terminal.fill"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct InstalledModel: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let sizeBytes: Int64
    let modifiedAt: String
    let digest: String
    let family: String
    let parameterSize: String
    let quantization: String
    let contextLength: Int
    let capabilities: [String]

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var shortModifiedDate: String {
        if modifiedAt.count >= 16 {
            return String(modifiedAt.prefix(16)).replacingOccurrences(of: "T", with: " ")
        }
        return modifiedAt
    }

    var isVision: Bool {
        capabilities.contains("vision") || name.lowercased().contains("vl") || name.lowercased().contains("vision")
    }

    var isThinking: Bool {
        capabilities.contains("thinking") || name.lowercased().contains("r1")
    }

    var supportsTools: Bool {
        capabilities.contains("tools")
    }
}

struct RunningModel: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let sizeBytes: Int64
    let sizeVRAMBytes: Int64
    let expiresAt: String
    let contextLength: Int

    var formattedVRAM: String {
        ByteCountFormatter.string(fromByteCount: sizeVRAMBytes, countStyle: .file)
    }

    var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var remainingTimeText: String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let parsed = iso.date(from: expiresAt) ?? ISO8601DateFormatter().date(from: expiresAt)
        guard let date = parsed else { return "常驻" }
        let sec = Int(date.timeIntervalSinceNow)
        if sec <= 0 { return "即将卸载" }
        if sec > 3600 * 24 { return "常驻内存" }
        let m = sec / 60
        let s = sec % 60
        return m > 0 ? "\(m)分\(s)秒后卸载" : "\(s)秒后卸载"
    }
}

struct ModelDetailInfo: Sendable {
    let name: String
    let parameters: String
    let template: String
    let modelfile: String
    let license: String
    let family: String
    let parameterSize: String
    let quantization: String
}

struct BenchmarkResult: Sendable {
    let modelName: String
    let ttftSeconds: Double
    let totalSeconds: Double
    let evalCount: Int
    let tokensPerSecond: Double
    let sampleReply: String
    let testedAt: String
}

struct PullProgressState: Sendable {
    var modelName: String = ""
    var status: String = ""
    var completedBytes: Int64 = 0
    var totalBytes: Int64 = 0
    var isPulling: Bool = false

    var fraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(completedBytes) / Double(totalBytes)))
    }

    var progressText: String {
        if totalBytes > 0 {
            let c = ByteCountFormatter.string(fromByteCount: completedBytes, countStyle: .file)
            let t = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            return "\(c) / \(t) (\(Int(fraction * 100))%)"
        }
        return status
    }
}

struct SystemMemorySnapshot: Sendable {
    var totalBytes: UInt64 = 0
    var usedBytes: UInt64 = 0
    var activeBytes: UInt64 = 0
    var wiredBytes: UInt64 = 0
    var compressedBytes: UInt64 = 0
    var freeBytes: UInt64 = 0
    var diskFreeBytes: Int64 = 0
    var diskTotalBytes: Int64 = 0

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, Double(usedBytes) / Double(totalBytes))
    }

    var totalGBText: String {
        String(format: "%.0f GB", Double(totalBytes) / 1_073_741_824.0)
    }

    var usedGBText: String {
        String(format: "%.1f GB", Double(usedBytes) / 1_073_741_824.0)
    }

    var freeGBText: String {
        String(format: "%.1f GB", Double(max(0, totalBytes > usedBytes ? totalBytes - usedBytes : 0)) / 1_073_741_824.0)
    }

    var diskFreeGBText: String {
        ByteCountFormatter.string(fromByteCount: diskFreeBytes, countStyle: .file)
    }
}

enum LogLevel: String, CaseIterable, Identifiable, Sendable {
    case all = "全部"
    case info = "INFO"
    case warn = "WARN"
    case error = "ERROR"

    var id: String { rawValue }
}

struct LogEntry: Identifiable, Hashable, Sendable {
    let id: UUID
    let lineNumber: Int
    let level: LogLevel
    let rawText: String

    init(lineNumber: Int, rawText: String) {
        self.id = UUID()
        self.lineNumber = lineNumber
        self.rawText = rawText
        let upper = rawText.uppercased()
        if upper.contains("LEVEL=ERROR") || upper.contains("ERROR") || upper.contains("FATAL") || upper.contains("PANIC") {
            self.level = .error
        } else if upper.contains("LEVEL=WARN") || upper.contains("WARN") {
            self.level = .warn
        } else {
            self.level = .info
        }
    }
}

struct DiagnosticItem: Identifiable, Sendable {
    let id = UUID()
    let title: String
    let passed: Bool
    let detail: String
    let suggestion: String?
}

struct OllamaServiceConfig: Codable, Equatable, Sendable {
    var binaryPath: String = "/Applications/Ollama.app/Contents/Resources/ollama"
    var bindAllInterfaces: Bool = false
    var port: Int = 11434
    var keepAlive: String = "10m"
    var flashAttention: Bool = true
    var customModelsDir: String = ""
    var autoStartOnLogin: Bool = true

    var hostBindValue: String {
        let host = bindAllInterfaces ? "0.0.0.0" : "127.0.0.1"
        return "\(host):\(port)"
    }

    var localAPIURL: String {
        "http://127.0.0.1:\(port)"
    }

    var openAIBaseURL: String {
        "http://127.0.0.1:\(port)/v1"
    }
}

struct CustomEndpoint: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var engineType: String
    var baseURL: String
    var isOnline: Bool = false
    var modelCount: Int = 0
    var latencyMs: Int? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, engineType, baseURL
    }

    init(id: UUID = UUID(), name: String, engineType: String, baseURL: String) {
        self.id = id
        self.name = name
        self.engineType = engineType
        self.baseURL = baseURL
    }
}

struct RecommendedModelItem: Identifiable, Hashable {
    var id: String { tag }
    let tag: String
    let title: String
    let sizeHint: String
    let bestFor: String
    let badge: String
}

enum CuratedModels {
    static let list: [RecommendedModelItem] = [
        RecommendedModelItem(
            tag: "qwen3-vl:8b-instruct",
            title: "Qwen3-VL 8B Instruct（视觉主力）",
            sizeHint: "~6.2 GB",
            bestFor: "Photo Manager 图库打标、智能找图、macai 图文对话首选",
            badge: "视觉主力"
        ),
        RecommendedModelItem(
            tag: "qwen3-vl:4b-instruct",
            title: "Qwen3-VL 4B Instruct（极速视觉）",
            sizeHint: "~3.3 GB",
            bestFor: "海量移动硬盘照片极速打标，速度约 8B 的 2 倍",
            badge: "视觉极速"
        ),
        RecommendedModelItem(
            tag: "qwen3:8b",
            title: "Qwen3 8B（日常文本与代码）",
            sizeHint: "~5.2 GB",
            bestFor: "日常中文问答、写作润色、脚本编写，24GB 内存流畅运行",
            badge: "综合文本"
        ),
        RecommendedModelItem(
            tag: "qwen3:14b",
            title: "Qwen3 14B（高质量中文推理）",
            sizeHint: "~9.3 GB",
            bestFor: "复杂方案分析、深度总结（24GB 统一内存甜点上限）",
            badge: "深度推理"
        ),
        RecommendedModelItem(
            tag: "qwen2.5-coder:7b",
            title: "Qwen2.5-Coder 7B（本地代码助手）",
            sizeHint: "~4.7 GB",
            bestFor: "离线写 Python/Swift 代码、重构与 Debug",
            badge: "编程专用"
        ),
        RecommendedModelItem(
            tag: "bge-m3",
            title: "BGE-M3（多语言语义向量）",
            sizeHint: "~1.2 GB",
            bestFor: "本地知识库 RAG、中文语义检索嵌入",
            badge: "向量模型"
        )
    ]
}

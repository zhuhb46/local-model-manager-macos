import AppKit
import Foundation
import SwiftUI

@MainActor
@Observable
final class ModelManagerViewModel {
    private static let configKey = "LocalModelManager.OllamaConfig.v1"
    private static let customEndpointsKey = "LocalModelManager.CustomEndpoints.v1"

    // Navigation
    var selectedSection: NavSection = .dashboard

    // Service & Runtime Status
    var config = OllamaServiceConfig()
    var isOllamaOnline: Bool = false
    var ollamaVersion: String = ""
    var isServiceBusy: Bool = false
    var launchAgentInstalled: Bool = false
    var lanIP: String? = nil

    // Models & System Metrics
    var installedModels: [InstalledModel] = []
    var runningModels: [RunningModel] = []
    var memory = SystemMemorySnapshot()
    var benchmarks: [String: BenchmarkResult] = [:]
    var busyModelNames: Set<String> = []
    var inspectingDetail: ModelDetailInfo? = nil

    // Pull State
    var pullInputName: String = ""
    var pullState = PullProgressState()
    private var pullTask: Task<Void, Never>?

    // Logs & Diagnostics
    var logEntries: [LogEntry] = []
    var logLevelFilter: LogLevel = .all
    var logSearchText: String = ""
    var logAutoScroll: Bool = true
    var diagnostics: [DiagnosticItem] = []
    var isRunningDiagnostics: Bool = false

    // Custom Multi-Engine Endpoints (LM Studio, MLX, llama.cpp, etc.)
    var customEndpoints: [CustomEndpoint] = []

    // Feedback
    var statusBanner: String? = nil
    var errorMessage: String? = nil

    // Selected model for Guide code snippets
    var guideSelectedModel: String = "qwen3-vl:8b-instruct"

    private var pollTask: Task<Void, Never>?
    private var logTailTask: Task<Void, Never>?
    private var lastLogOffset: UInt64 = 0
    private var totalLogLineCount: Int = 0

    var totalInstalledBytes: Int64 {
        installedModels.reduce(0) { $0 + $1.sizeBytes }
    }

    var totalRunningVRAMBytes: Int64 {
        runningModels.reduce(0) { $0 + $1.sizeVRAMBytes }
    }

    var filteredLogs: [LogEntry] {
        let q = logSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return logEntries.filter { entry in
            if logLevelFilter != .all && entry.level != logLevelFilter {
                return false
            }
            if !q.isEmpty && !entry.rawText.lowercased().contains(q) {
                return false
            }
            return true
        }
    }

    init() {
        loadSavedConfig()
        loadSavedEndpoints()
        if let found = OllamaProcessManager.discoverOllamaBinary(preferred: config.binaryPath) {
            config.binaryPath = found
        }
        launchAgentInstalled = OllamaProcessManager.isLaunchAgentInstalled
        startPollingLoops()
    }

    // MARK: - Persistence

    private func loadSavedConfig() {
        if let data = UserDefaults.standard.data(forKey: Self.configKey),
           let decoded = try? JSONDecoder().decode(OllamaServiceConfig.self, from: data)
        {
            config = decoded
        }
    }

    func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.configKey)
        }
    }

    private func loadSavedEndpoints() {
        if let data = UserDefaults.standard.data(forKey: Self.customEndpointsKey),
           let decoded = try? JSONDecoder().decode([CustomEndpoint].self, from: data)
        {
            customEndpoints = decoded
        } else {
            customEndpoints = [
                CustomEndpoint(name: "LM Studio (预留)", engineType: "OpenAI 兼容", baseURL: "http://127.0.0.1:1234/v1"),
                CustomEndpoint(name: "llama.cpp / MLX Server (预留)", engineType: "OpenAI 兼容", baseURL: "http://127.0.0.1:8080/v1")
            ]
        }
    }

    private func saveEndpoints() {
        if let data = try? JSONEncoder().encode(customEndpoints) {
            UserDefaults.standard.set(data, forKey: Self.customEndpointsKey)
        }
    }

    // MARK: - Live Polling & Log Tailing

    private func startPollingLoops() {
        pollTask?.cancel()
        pollTask = Task {
            while !Task.isCancelled {
                await refreshStatus()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }

        logTailTask?.cancel()
        logTailTask = Task {
            loadInitialLogTail()
            while !Task.isCancelled {
                readNewLogLines()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    func refreshStatus() async {
        let baseURL = config.localAPIURL
        let diskPath = config.customModelsDir.isEmpty ? NSHomeDirectory() : config.customModelsDir
        memory = SystemMetricsService.snapshot(diskPath: diskPath)
        lanIP = SystemMetricsService.localLANIPAddress()
        launchAgentInstalled = OllamaProcessManager.isLaunchAgentInstalled

        do {
            async let ver = OllamaClient.fetchVersion(baseURL: baseURL)
            async let tags = OllamaClient.fetchInstalledModels(baseURL: baseURL)
            async let ps = OllamaClient.fetchRunningModels(baseURL: baseURL)
            let (v, installed, running) = try await (ver, tags, ps)
            isOllamaOnline = true
            ollamaVersion = v
            installedModels = installed
            runningModels = running
            if !installed.isEmpty && !installed.contains(where: { $0.name == guideSelectedModel }) {
                guideSelectedModel = installed.first!.name
            }
        } catch {
            isOllamaOnline = false
            runningModels = []
        }
    }

    func refreshCustomEndpoints() async {
        for idx in customEndpoints.indices {
            let url = customEndpoints[idx].baseURL
            let res = await OllamaClient.checkOpenAICompatEndpoint(baseURL: url)
            if idx < customEndpoints.count {
                customEndpoints[idx].isOnline = res.online
                customEndpoints[idx].modelCount = res.modelCount
                customEndpoints[idx].latencyMs = res.latencyMs
            }
        }
    }

    // MARK: - Service Lifecycle Controls

    func startOllamaService() async {
        isServiceBusy = true
        errorMessage = nil
        saveConfig()
        do {
            try await Task.detached(priority: .userInitiated) { [config] in
                try OllamaProcessManager.startService(config: config)
            }.value

            // Poll briefly until ready
            for _ in 0..<12 {
                try? await Task.sleep(nanoseconds: 350_000_000)
                await refreshStatus()
                if isOllamaOnline { break }
            }
            launchAgentInstalled = OllamaProcessManager.isLaunchAgentInstalled
            if isOllamaOnline {
                showBanner("Ollama 服务已启动（\(config.localAPIURL) · 版本 \(ollamaVersion)）")
            } else {
                showBanner("已发送启动指令，正在初始化中，可在「日志与诊断」查看实时输出")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isServiceBusy = false
    }

    func stopOllamaService() async {
        isServiceBusy = true
        errorMessage = nil
        await Task.detached(priority: .userInitiated) {
            OllamaProcessManager.stopService()
        }.value
        try? await Task.sleep(nanoseconds: 500_000_000)
        await refreshStatus()
        showBanner("Ollama 服务已停止，显存已释放")
        isServiceBusy = false
    }

    func restartOllamaService() async {
        isServiceBusy = true
        errorMessage = nil
        saveConfig()
        do {
            try await Task.detached(priority: .userInitiated) { [config] in
                try OllamaProcessManager.restartService(config: config)
            }.value
            for _ in 0..<12 {
                try? await Task.sleep(nanoseconds: 350_000_000)
                await refreshStatus()
                if isOllamaOnline { break }
            }
            showBanner("Ollama 服务已按新配置重启")
        } catch {
            errorMessage = error.localizedDescription
        }
        isServiceBusy = false
    }

    func applyAutoStartChange(_ enabled: Bool) {
        config.autoStartOnLogin = enabled
        saveConfig()
        do {
            try OllamaProcessManager.syncAutoStartSetting(
                config: config,
                serviceCurrentlyRunning: isOllamaOnline
            )
            launchAgentInstalled = OllamaProcessManager.isLaunchAgentInstalled
            showBanner(enabled ? "已开启开机自启（LaunchAgent 已注册，重启电脑后自动运行 Ollama）" : "已关闭开机自启")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Model Operations (Preload / Unload / Pull / Benchmark / Delete)

    func preloadModel(_ modelName: String) async {
        busyModelNames.insert(modelName)
        do {
            try await OllamaClient.setModelResidency(
                baseURL: config.localAPIURL,
                modelName: modelName,
                load: true,
                keepAlive: config.keepAlive
            )
            await refreshStatus()
            showBanner("已将 \(modelName) 预热加载到内存，保活 \(config.keepAlive)")
        } catch {
            errorMessage = "预热加载失败：\(error.localizedDescription)"
        }
        busyModelNames.remove(modelName)
    }

    func unloadModel(_ modelName: String) async {
        busyModelNames.insert(modelName)
        do {
            try await OllamaClient.setModelResidency(
                baseURL: config.localAPIURL,
                modelName: modelName,
                load: false
            )
            await refreshStatus()
            showBanner("已卸载 \(modelName) 并释放统一内存")
        } catch {
            errorMessage = "卸载失败：\(error.localizedDescription)"
        }
        busyModelNames.remove(modelName)
    }

    func unloadAllRunningModels() async {
        let names = runningModels.map(\.name)
        for name in names {
            await unloadModel(name)
        }
    }

    func startPullModel(_ rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !pullState.isPulling else { return }
        guard isOllamaOnline else {
            errorMessage = "请先启动本地 Ollama 服务再拉取模型"
            return
        }

        pullState = PullProgressState(modelName: name, status: "连接模型仓库...", isPulling: true)
        let baseURL = config.localAPIURL

        pullTask = Task {
            do {
                try await OllamaClient.pullModel(baseURL: baseURL, modelName: name) { status, completed, total in
                    Task { @MainActor in
                        self.pullState.status = status
                        self.pullState.completedBytes = completed
                        self.pullState.totalBytes = total
                    }
                }
                pullState.isPulling = false
                if !Task.isCancelled {
                    pullInputName = ""
                    await refreshStatus()
                    showBanner("模型 \(name) 拉取完成，已加入本地模型库")
                }
            } catch {
                pullState.isPulling = false
                if !Task.isCancelled {
                    errorMessage = "拉取 \(name) 失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func cancelPull() {
        pullTask?.cancel()
        pullTask = nil
        pullState.isPulling = false
        pullState.status = "已取消"
    }

    func deleteModel(_ modelName: String) async {
        busyModelNames.insert(modelName)
        do {
            try await OllamaClient.deleteModel(baseURL: config.localAPIURL, modelName: modelName)
            benchmarks.removeValue(forKey: modelName)
            await refreshStatus()
            showBanner("已删除本地模型：\(modelName)")
        } catch {
            errorMessage = "删除失败：\(error.localizedDescription)"
        }
        busyModelNames.remove(modelName)
    }

    func benchmarkModel(_ modelName: String) async {
        busyModelNames.insert(modelName)
        do {
            let res = try await OllamaClient.benchmarkModel(baseURL: config.localAPIURL, modelName: modelName)
            benchmarks[modelName] = res
            await refreshStatus()
            showBanner(String(format: "%@ 测速完成：%.1f tokens/s（首字 %.2fs）", modelName, res.tokensPerSecond, res.ttftSeconds))
        } catch {
            errorMessage = "测速失败：\(error.localizedDescription)"
        }
        busyModelNames.remove(modelName)
    }

    func inspectModel(_ modelName: String) async {
        do {
            inspectingDetail = try await OllamaClient.showModelDetails(baseURL: config.localAPIURL, modelName: modelName)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Live Log Tailer & Diagnostics

    private func loadInitialLogTail() {
        let url = OllamaProcessManager.logFileURL
        guard FileManager.default.fileExists(atPath: url.path),
              let handle = try? FileHandle(forReadingFrom: url)
        else { return }
        defer { try? handle.close() }

        let fileSize = (try? handle.seekToEnd()) ?? 0
        let readStart = fileSize > 120_000 ? fileSize - 120_000 : 0
        try? handle.seek(toOffset: readStart)
        let data = handle.readDataToEndOfFile()
        lastLogOffset = fileSize
        if let text = String(data: data, encoding: .utf8) {
            appendLogChunk(text)
        }
    }

    private func readNewLogLines() {
        let url = OllamaProcessManager.logFileURL
        guard FileManager.default.fileExists(atPath: url.path),
              let handle = try? FileHandle(forReadingFrom: url)
        else { return }
        defer { try? handle.close() }

        let fileSize = (try? handle.seekToEnd()) ?? 0
        if fileSize < lastLogOffset {
            // Log was cleared or rotated
            lastLogOffset = 0
            logEntries.removeAll()
            totalLogLineCount = 0
        }
        guard fileSize > lastLogOffset else { return }
        try? handle.seek(toOffset: lastLogOffset)
        let data = handle.readDataToEndOfFile()
        lastLogOffset = fileSize
        if let text = String(data: data, encoding: .utf8) {
            appendLogChunk(text)
        }
    }

    private func appendLogChunk(_ text: String) {
        let lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return }
        for line in lines {
            totalLogLineCount += 1
            logEntries.append(LogEntry(lineNumber: totalLogLineCount, rawText: line))
        }
        if logEntries.count > 2000 {
            logEntries.removeFirst(logEntries.count - 2000)
        }
    }

    func clearLogs() {
        OllamaProcessManager.clearLogFile()
        logEntries.removeAll()
        lastLogOffset = 0
        totalLogLineCount = 0
        showBanner("已清空运行日志")
    }

    func exportLogs() {
        let panel = NSSavePanel()
        panel.title = "导出 Ollama 运行日志"
        panel.nameFieldStringValue = "ollama_runtime.log"
        if panel.runModal() == .OK, let url = panel.url {
            let content = logEntries.map(\.rawText).joined(separator: "\n") + "\n"
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                showBanner("日志已导出：\(url.lastPathComponent)")
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func runDiagnostics() async {
        isRunningDiagnostics = true
        var items: [DiagnosticItem] = []

        // 1. Binary check
        let binFound = OllamaProcessManager.discoverOllamaBinary(preferred: config.binaryPath)
        items.append(
            DiagnosticItem(
                title: "Ollama 可执行程序",
                passed: binFound != nil,
                detail: binFound ?? "未找到可执行文件（当前配置：\(config.binaryPath)）",
                suggestion: binFound == nil ? "前往「配置与多引擎」重新选择 ollama 可执行文件路径" : nil
            )
        )

        // 2. LaunchAgent check
        let laInstalled = OllamaProcessManager.isLaunchAgentInstalled
        items.append(
            DiagnosticItem(
                title: "开机自启 LaunchAgent",
                passed: laInstalled,
                detail: laInstalled ? OllamaProcessManager.launchAgentPlistURL.path : "尚未注册 LaunchAgent",
                suggestion: laInstalled ? nil : "在运行监控或配置页开启「开机自动启动 Ollama」即可解决重启电脑后断连问题"
            )
        )

        // 3. Port listener check
        let port = config.port
        let listener = await Task.detached { OllamaProcessManager.checkPortListener(port: port) }.value
        items.append(
            DiagnosticItem(
                title: "端口 \(port) 监听检测",
                passed: listener != nil,
                detail: listener ?? "端口 \(port) 当前无进程监听",
                suggestion: listener == nil ? "点击右上角「启动服务」拉起本地 Ollama" : nil
            )
        )

        // 4. Native /api/tags health
        do {
            let models = try await OllamaClient.fetchInstalledModels(baseURL: config.localAPIURL)
            items.append(
                DiagnosticItem(
                    title: "原生接口 /api/tags（Photo Manager 依赖）",
                    passed: true,
                    detail: "响应正常，已发现 \(models.count) 个本地模型",
                    suggestion: models.isEmpty ? "前往「模型库管理」拉取 qwen3-vl:8b-instruct" : nil
                )
            )
        } catch {
            items.append(
                DiagnosticItem(
                    title: "原生接口 /api/tags（Photo Manager 依赖）",
                    passed: false,
                    detail: error.localizedDescription,
                    suggestion: "确认 Ollama 服务已启动，且端口为 \(port)"
                )
            )
        }

        // 5. OpenAI-compat /v1/models health (for macai & OpenAI SDKs)
        let oai = await OllamaClient.checkOpenAICompatEndpoint(baseURL: config.openAIBaseURL)
        items.append(
            DiagnosticItem(
                title: "OpenAI 兼容接口 /v1/models（macai 依赖）",
                passed: oai.online,
                detail: oai.online ? "响应正常（延迟 \(oai.latencyMs ?? 0)ms，模型数 \(oai.modelCount)）" : "无法连接 \(config.openAIBaseURL)/models",
                suggestion: oai.online ? nil : "启动 Ollama 服务后该接口会自动生效"
            )
        )

        // 6. Disk free space check
        let freeGB = Double(memory.diskFreeBytes) / 1_073_741_824.0
        items.append(
            DiagnosticItem(
                title: "模型磁盘剩余空间",
                passed: freeGB >= 15.0,
                detail: "剩余 \(memory.diskFreeGBText)",
                suggestion: freeGB < 15.0 ? "剩余空间偏低，建议清理闲置模型或在配置页将模型目录迁至外置硬盘" : nil
            )
        )

        diagnostics = items
        isRunningDiagnostics = false
    }

    // MARK: - Settings & Custom Endpoints Helpers

    func promptChooseOllamaBinary() {
        let panel = NSOpenPanel()
        panel.title = "选择 ollama 可执行文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            config.binaryPath = url.path
            saveConfig()
            showBanner("已更新 Ollama 路径：\(url.path)")
        }
    }

    func promptChooseModelsDirectory() {
        let panel = NSOpenPanel()
        panel.title = "选择自定义模型存储目录（可选外置硬盘）"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            config.customModelsDir = url.path
            saveConfig()
            showBanner("已设置模型存储目录（重启服务后生效）")
        }
    }

    func addCustomEndpoint(name: String, engineType: String, baseURL: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let u = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, !u.isEmpty else { return }
        customEndpoints.append(CustomEndpoint(name: n, engineType: engineType, baseURL: u))
        saveEndpoints()
        Task { await refreshCustomEndpoints() }
    }

    func removeCustomEndpoint(_ ep: CustomEndpoint) {
        customEndpoints.removeAll { $0.id == ep.id }
        saveEndpoints()
    }

    // MARK: - Partner App Launch & Clipboard Helpers

    func openPartnerApp(at path: String, name: String) {
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else {
            showBanner("未在 \(path) 找到 \(name)")
        }
    }

    func copyToClipboard(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showBanner("已复制\(label)到剪贴板")
    }

    func showBanner(_ text: String) {
        statusBanner = text
    }
}

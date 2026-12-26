import Foundation

enum OllamaProcessManager {
    static let launchAgentLabel = "local.modelmanager.ollama"

    static var launchAgentPlistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    static var logDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/LocalModelManager", isDirectory: true)
    }

    static var logFileURL: URL {
        logDirectoryURL.appendingPathComponent("ollama.log")
    }

    static var candidateBinaryPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "/Applications/Ollama.app/Contents/Resources/ollama",
            "/opt/homebrew/bin/ollama",
            "/usr/local/bin/ollama",
            "\(home)/Applications/Ollama.app/Contents/Resources/ollama",
            "\(home)/.gemini/users/user1/Applications/Ollama.app/Contents/Resources/ollama"
        ]
    }

    static func discoverOllamaBinary(preferred: String) -> String? {
        let fm = FileManager.default
        if !preferred.isEmpty && fm.isExecutableFile(atPath: preferred) {
            return preferred
        }
        for path in candidateBinaryPaths where fm.isExecutableFile(atPath: path) {
            return path
        }
        let whichRes = runShell("/usr/bin/which", args: ["ollama"])
        let trimmed = whichRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
        if whichRes.code == 0 && !trimmed.isEmpty && fm.isExecutableFile(atPath: trimmed) {
            return trimmed
        }
        return nil
    }

    static var isLaunchAgentInstalled: Bool {
        FileManager.default.fileExists(atPath: launchAgentPlistURL.path)
    }

    /// Writes `~/Library/LaunchAgents/local.modelmanager.ollama.plist` with user config & unified log path.
    static func writeLaunchAgentPlist(config: OllamaServiceConfig) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: launchAgentPlistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.createDirectory(at: logDirectoryURL, withIntermediateDirectories: true)
        if !fm.fileExists(atPath: logFileURL.path) {
            fm.createFile(atPath: logFileURL.path, contents: nil)
        }

        var env: [String: String] = [
            "OLLAMA_HOST": config.hostBindValue,
            "OLLAMA_KEEP_ALIVE": config.keepAlive.isEmpty ? "10m" : config.keepAlive,
            "OLLAMA_FLASH_ATTENTION": config.flashAttention ? "1" : "0",
            "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        ]
        if !config.customModelsDir.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            env["OLLAMA_MODELS"] = config.customModelsDir.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let plist: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": [config.binaryPath, "serve"],
            "EnvironmentVariables": env,
            "RunAtLoad": config.autoStartOnLogin,
            "KeepAlive": false,
            "StandardOutPath": logFileURL.path,
            "StandardErrorPath": logFileURL.path,
            "ProcessType": "Background"
        ]

        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: launchAgentPlistURL, options: .atomic)
    }

    static func removeLaunchAgentPlist() {
        let uid = getuid()
        _ = runShell("/bin/launchctl", args: ["bootout", "gui/\(uid)/\(launchAgentLabel)"])
        try? FileManager.default.removeItem(at: launchAgentPlistURL)
    }

    /// Starts Ollama via launchd user domain (so it cleanly shares one process + log file and survives app quit).
    static func startService(config: OllamaServiceConfig) throws {
        guard let bin = discoverOllamaBinary(preferred: config.binaryPath) else {
            throw NSError(
                domain: "LocalModelManager",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "未找到可执行的 ollama 程序，请在「配置与多引擎」中指定路径"]
            )
        }
        var effective = config
        effective.binaryPath = bin
        try writeLaunchAgentPlist(config: effective)

        let uid = getuid()
        // Bootout any stale job first
        _ = runShell("/bin/launchctl", args: ["bootout", "gui/\(uid)/\(launchAgentLabel)"])
        // Bootstrap into current user GUI session
        let bootRes = runShell("/bin/launchctl", args: ["bootstrap", "gui/\(uid)", launchAgentPlistURL.path])
        if bootRes.code != 0 {
            // Fallback: already bootstrapped, kickstart directly
            _ = runShell("/bin/launchctl", args: ["kickstart", "-k", "gui/\(uid)/\(launchAgentLabel)"])
        } else {
            // If RunAtLoad == false, explicitly kickstart so manual Start works immediately
            if !effective.autoStartOnLogin {
                _ = runShell("/bin/launchctl", args: ["kickstart", "-k", "gui/\(uid)/\(launchAgentLabel)"])
            }
        }
    }

    /// Stops managed LaunchAgent AND any stray manually started `ollama serve` process.
    static func stopService() {
        let uid = getuid()
        _ = runShell("/bin/launchctl", args: ["bootout", "gui/\(uid)/\(launchAgentLabel)"])
        _ = runShell("/usr/bin/pkill", args: ["-f", "ollama serve"])
    }

    static func restartService(config: OllamaServiceConfig) throws {
        stopService()
        Thread.sleep(forTimeInterval: 0.6)
        try startService(config: config)
    }

    /// Updates LaunchAgent RunAtLoad flag without necessarily killing a running Ollama instance.
    static func syncAutoStartSetting(config: OllamaServiceConfig, serviceCurrentlyRunning: Bool) throws {
        guard discoverOllamaBinary(preferred: config.binaryPath) != nil else { return }
        if config.autoStartOnLogin {
            try writeLaunchAgentPlist(config: config)
        } else if isLaunchAgentInstalled {
            if serviceCurrentlyRunning {
                try writeLaunchAgentPlist(config: config)
            } else {
                removeLaunchAgentPlist()
            }
        }
    }

    static func checkPortListener(port: Int) -> String? {
        let res = runShell("/usr/sbin/lsof", args: ["-nP", "-iTCP:\(port)", "-sTCP:LISTEN"])
        let lines = res.output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        if lines.count >= 2 {
            return lines.dropFirst().joined(separator: "\n")
        }
        return nil
    }

    static func clearLogFile() {
        try? Data().write(to: logFileURL, options: .atomic)
    }

    @discardableResult
    static func runShell(_ launchPath: String, args: [String]) -> (code: Int32, output: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            return (proc.terminationStatus, text)
        } catch {
            return (-1, error.localizedDescription)
        }
    }
}

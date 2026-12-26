import SwiftUI

struct SettingsEndpointsView: View {
    @Bindable var vm: ModelManagerViewModel

    @State private var newEpName = ""
    @State private var newEpType = "OpenAI 兼容"
    @State private var newEpURL = "http://127.0.0.1:8080/v1"

    private let keepAliveChoices: [(label: String, value: String)] = [
        ("5 分钟（省内存）", "5m"),
        ("10 分钟（推荐）", "10m"),
        ("30 分钟", "30m"),
        ("1 小时", "60m"),
        ("永久常驻（不自动卸载）", "-1")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // MARK: - Ollama Runtime Config
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Ollama 运行参数与 LaunchAgent 配置", systemImage: "gearshape.2.fill")
                            .font(.headline)

                        // Binary path
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Ollama 可执行文件路径")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("ollama 二进制路径", text: $vm.config.binaryPath)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.caption.monospaced())
                                Button("选择文件...") {
                                    vm.promptChooseOllamaBinary()
                                }
                                .controlSize(.small)
                            }
                        }

                        // Auto-start & LAN & Flash Attention
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("开机自动启动 Ollama（通过 ~/Library/LaunchAgents/local.modelmanager.ollama.plist）", isOn: Binding(
                                get: { vm.config.autoStartOnLogin },
                                set: { vm.applyAutoStartChange($0) }
                            ))
                            .toggleStyle(.checkbox)

                            Toggle("允许局域网设备访问（OLLAMA_HOST=0.0.0.0，供同 Wi-Fi 手机/iPad 连接）", isOn: $vm.config.bindAllInterfaces)
                                .toggleStyle(.checkbox)

                            Toggle("开启 Flash Attention 加速（OLLAMA_FLASH_ATTENTION=1，Apple Silicon 推荐）", isOn: $vm.config.flashAttention)
                                .toggleStyle(.checkbox)
                        }

                        // Port & Keep Alive
                        HStack(spacing: 20) {
                            HStack(spacing: 8) {
                                Text("监听端口")
                                    .font(.callout)
                                TextField("11434", value: $vm.config.port, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 85)
                            }

                            Picker("空闲保活时间 (OLLAMA_KEEP_ALIVE)", selection: $vm.config.keepAlive) {
                                ForEach(keepAliveChoices, id: \.value) { opt in
                                    Text(opt.label).tag(opt.value)
                                }
                            }
                            .frame(width: 340)

                            Spacer()
                        }

                        // Custom Models Directory
                        VStack(alignment: .leading, spacing: 4) {
                            Text("自定义模型存储目录 OLLAMA_MODELS（留空使用默认 ~/.ollama/models，也可指向外置高速硬盘）")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("留空 = 默认目录 ~/.ollama/models", text: $vm.config.customModelsDir)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.caption.monospaced())
                                Button("选择目录...") {
                                    vm.promptChooseModelsDirectory()
                                }
                                .controlSize(.small)
                                if !vm.config.customModelsDir.isEmpty {
                                    Button("恢复默认") {
                                        vm.config.customModelsDir = ""
                                        vm.saveConfig()
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }

                        Divider()

                        HStack(spacing: 10) {
                            Button("仅保存配置") {
                                vm.saveConfig()
                                vm.showBanner("配置已保存（部分环境变量需重启服务后生效）")
                            }

                            Button {
                                Task { await vm.restartOllamaService() }
                            } label: {
                                Label("保存并重启 Ollama 服务", systemImage: "arrow.clockwise.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(vm.isServiceBusy)

                            Spacer()

                            Text("LaunchAgent: \(vm.launchAgentInstalled ? "已注册" : "未注册")")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(8)
                }

                // MARK: - Multi-Engine OpenAI-Compatible Endpoints
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("扩展多引擎端点监测（LM Studio / MLX / llama.cpp / vLLM）", systemImage: "server.rack")
                                .font(.headline)
                            Spacer()
                            Button {
                                Task { await vm.refreshCustomEndpoints() }
                            } label: {
                                Label("全部探测", systemImage: "antenna.radiowaves.left.and.right")
                            }
                            .controlSize(.small)
                        }

                        Text("这里用于统一监控你以后可能部署的其他本地或局域网 OpenAI 兼容推理服务（无需与 Ollama 绑定，彻底解耦）。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(vm.customEndpoints) { ep in
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(ep.isOnline ? Color.green : Color.secondary.opacity(0.4))
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(ep.name) · \(ep.engineType)")
                                        .font(.callout.weight(.medium))
                                    Text(ep.baseURL)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(ep.isOnline ? "在线 (\(ep.modelCount) 模型 · \(ep.latencyMs ?? 0)ms)" : "未在线")
                                    .font(.caption)
                                    .foregroundStyle(ep.isOnline ? .green : .secondary)
                                Button(role: .destructive) {
                                    vm.removeCustomEndpoint(ep)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .controlSize(.small)
                            }
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
                        }

                        Divider()

                        HStack(spacing: 8) {
                            TextField("名称（如 MLX Server）", text: $newEpName)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 170)
                            TextField("Base URL（如 http://127.0.0.1:8080/v1）", text: $newEpURL)
                                .textFieldStyle(.roundedBorder)
                            Button("添加端点") {
                                vm.addCustomEndpoint(name: newEpName, engineType: newEpType, baseURL: newEpURL)
                                newEpName = ""
                            }
                            .disabled(newEpName.trimmingCharacters(in: .whitespaces).isEmpty || newEpURL.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .padding(8)
                }
            }
            .padding(18)
        }
    }
}

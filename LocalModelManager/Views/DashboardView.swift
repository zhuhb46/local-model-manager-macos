import SwiftUI

struct DashboardView: View {
    @Bindable var vm: ModelManagerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // MARK: - Hero Service Control Card
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill((vm.isOllamaOnline ? Color.green : Color.red).opacity(0.16))
                                    .frame(width: 48, height: 48)
                                Image(systemName: vm.isOllamaOnline ? "bolt.horizontal.circle.fill" : "power.circle.fill")
                                    .font(.system(size: 26))
                                    .foregroundStyle(vm.isOllamaOnline ? .green : .red)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text("本地 Ollama 模型引擎")
                                        .font(.title3.weight(.bold))
                                    statusPill(
                                        text: vm.isOllamaOnline ? "运行中 · v\(vm.ollamaVersion)" : "未运行",
                                        color: vm.isOllamaOnline ? .green : .red
                                    )
                                    if vm.launchAgentInstalled && vm.config.autoStartOnLogin {
                                        statusPill(text: "开机自启已就绪", color: .blue)
                                    }
                                }
                                HStack(spacing: 12) {
                                    Text("本机地址：\(vm.config.localAPIURL)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                    if vm.config.bindAllInterfaces, let ip = vm.lanIP {
                                        Text("局域网：http://\(ip):\(vm.config.port)")
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.purple)
                                    }
                                    Text("保活：\(vm.config.keepAlive)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            // Primary Service Controls
                            HStack(spacing: 8) {
                                if vm.isServiceBusy {
                                    ProgressView().controlSize(.small)
                                } else if vm.isOllamaOnline {
                                    Button {
                                        Task { await vm.restartOllamaService() }
                                    } label: {
                                        Label("重启", systemImage: "arrow.clockwise")
                                    }
                                    Button(role: .destructive) {
                                        Task { await vm.stopOllamaService() }
                                    } label: {
                                        Label("停止服务", systemImage: "stop.fill")
                                    }
                                    .buttonStyle(.bordered)
                                } else {
                                    Button {
                                        Task { await vm.startOllamaService() }
                                    } label: {
                                        Label("启动 Ollama 服务", systemImage: "play.fill")
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }

                        Divider()

                        HStack(spacing: 16) {
                            Toggle("开机自动启动 Ollama（重启电脑后 Photo Manager / macai 开箱即连）", isOn: Binding(
                                get: { vm.config.autoStartOnLogin },
                                set: { vm.applyAutoStartChange($0) }
                            ))
                            .toggleStyle(.switch)
                            .controlSize(.small)

                            Spacer()

                            Button {
                                vm.openPartnerApp(at: "/Applications/PhotoManager.app", name: "Photo Manager")
                            } label: {
                                Label("打开 Photo Manager", systemImage: "photo.on.rectangle.angled")
                            }
                            .controlSize(.small)

                            Button {
                                vm.openPartnerApp(at: "/Applications/macai.app", name: "macai")
                            } label: {
                                Label("打开 macai", systemImage: "bubble.left.and.bubble.right")
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(6)
                }

                // MARK: - Live System & Memory Metrics
                HStack(spacing: 12) {
                    metricCard(
                        title: "Apple 统一内存占用",
                        value: "\(vm.memory.usedGBText) / \(vm.memory.totalGBText)",
                        subtitle: "可用约 \(vm.memory.freeGBText)",
                        icon: "memorychip.fill",
                        color: vm.memory.usedFraction > 0.85 ? .red : (vm.memory.usedFraction > 0.7 ? .orange : .blue),
                        progress: vm.memory.usedFraction
                    )
                    metricCard(
                        title: "显存活跃模型 (VRAM)",
                        value: "\(vm.runningModels.count) 个",
                        subtitle: vm.runningModels.isEmpty ? "当前未占显存" : "占用 \(ByteCountFormatter.string(fromByteCount: vm.totalRunningVRAMBytes, countStyle: .file))",
                        icon: "cpu.fill",
                        color: vm.runningModels.isEmpty ? .secondary : .green,
                        progress: nil
                    )
                    metricCard(
                        title: "本地已装模型",
                        value: "\(vm.installedModels.count) 个",
                        subtitle: "磁盘共 \(ByteCountFormatter.string(fromByteCount: vm.totalInstalledBytes, countStyle: .file))",
                        icon: "cube.box.fill",
                        color: .indigo,
                        progress: nil
                    )
                    metricCard(
                        title: "磁盘剩余空间",
                        value: vm.memory.diskFreeGBText,
                        subtitle: vm.config.customModelsDir.isEmpty ? "内置 SSD" : "自定义目录",
                        icon: "internaldrive.fill",
                        color: .teal,
                        progress: nil
                    )
                }

                // MARK: - Active Models in Unified Memory (/api/ps)
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("当前常驻内存 / 显存的模型（/api/ps）", systemImage: "flame.fill")
                                .font(.headline)
                            Spacer()
                            if !vm.runningModels.isEmpty {
                                Button(role: .destructive) {
                                    Task { await vm.unloadAllRunningModels() }
                                } label: {
                                    Label("一键全部卸载释放内存", systemImage: "eject.fill")
                                }
                                .controlSize(.small)
                            }
                        }

                        if vm.runningModels.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "zzz")
                                    .foregroundStyle(.secondary)
                                Text(vm.isOllamaOnline
                                     ? "当前没有模型常驻内存（处于零显存待机状态；任意应用发请求或点击下方「预热」会自动加载）。"
                                     : "Ollama 服务未启动，点击上方「启动 Ollama 服务」即可恢复。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 6)
                        } else {
                            ForEach(vm.runningModels) { rm in
                                HStack(spacing: 12) {
                                    Circle().fill(Color.green).frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(rm.name)
                                            .font(.callout.monospaced().weight(.semibold))
                                        Text("VRAM 占用 \(rm.formattedVRAM) · 上下文 \(rm.contextLength) · \(rm.remainingTimeText)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("立即卸载") {
                                        Task { await vm.unloadModel(rm.name) }
                                    }
                                    .controlSize(.small)
                                    .disabled(vm.busyModelNames.contains(rm.name))
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
                            }
                        }

                        // Quick Preload strip for installed models not currently loaded
                        let unloaded = vm.installedModels.filter { m in
                            !vm.runningModels.contains(where: { $0.name == m.name })
                        }
                        if vm.isOllamaOnline && !unloaded.isEmpty {
                            Divider()
                            HStack(spacing: 8) {
                                Text("快速预热到内存：")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(unloaded) { m in
                                            Button {
                                                Task { await vm.preloadModel(m.name) }
                                            } label: {
                                                HStack(spacing: 4) {
                                                    if vm.busyModelNames.contains(m.name) {
                                                        ProgressView().controlSize(.mini)
                                                    } else {
                                                        Image(systemName: "bolt.fill")
                                                    }
                                                    Text(m.name)
                                                }
                                                .font(.caption)
                                            }
                                            .controlSize(.small)
                                            .buttonStyle(.bordered)
                                            .disabled(vm.busyModelNames.contains(m.name))
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(6)
                }

                // MARK: - Other External / Custom OpenAI Endpoints
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("扩展本地推理端点监测（解耦多引擎）", systemImage: "network")
                                .font(.headline)
                            Spacer()
                            Button {
                                Task { await vm.refreshCustomEndpoints() }
                            } label: {
                                Label("探测状态", systemImage: "antenna.radiowaves.left.and.right")
                            }
                            .controlSize(.small)
                        }

                        HStack(spacing: 12) {
                            ForEach(vm.customEndpoints) { ep in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(ep.isOnline ? Color.green : Color.secondary.opacity(0.4))
                                        .frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ep.name)
                                            .font(.caption.weight(.semibold))
                                        Text(ep.isOnline ? "在线 · \(ep.modelCount) 模型 · \(ep.latencyMs ?? 0)ms" : ep.baseURL)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
                            }
                        }
                    }
                    .padding(6)
                }
            }
            .padding(18)
        }
        .onAppear {
            Task {
                await vm.refreshStatus()
                await vm.refreshCustomEndpoints()
            }
        }
    }

    private func statusPill(text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }

    private func metricCard(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        color: Color,
        progress: Double?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(value)
                .font(.title3.monospacedDigit().weight(.bold))
                .lineLimit(1)
            if let progress {
                ProgressView(value: progress)
                    .tint(color)
            }
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.15), lineWidth: 1))
        )
    }
}

import AppKit
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var vm: ModelManagerViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Circle()
                    .fill(vm.isOllamaOnline ? Color.green : Color.red)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Local Model Manager")
                        .font(.subheadline.weight(.bold))
                    Text(vm.isOllamaOnline ? "Ollama v\(vm.ollamaVersion) · 端口 \(vm.config.port)" : "Ollama 服务未运行")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if vm.isServiceBusy {
                    ProgressView().controlSize(.small)
                } else if vm.isOllamaOnline {
                    Button("停止") {
                        Task { await vm.stopOllamaService() }
                    }
                    .controlSize(.small)
                } else {
                    Button("启动") {
                        Task { await vm.startOllamaService() }
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                }
            }

            Divider()

            // Unified memory quick bar
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("统一内存")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(vm.memory.usedGBText) / \(vm.memory.totalGBText)")
                        .font(.caption2.monospacedDigit())
                }
                ProgressView(value: vm.memory.usedFraction)
                    .tint(vm.memory.usedFraction > 0.85 ? .red : .blue)
            }

            // Active VRAM models
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("显存活跃模型 (\(vm.runningModels.count))")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    if !vm.runningModels.isEmpty {
                        Button("全部卸载") {
                            Task { await vm.unloadAllRunningModels() }
                        }
                        .font(.caption2)
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                    }
                }

                if vm.runningModels.isEmpty {
                    Text("当前无常驻模型（零显存待机）")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.runningModels) { rm in
                        HStack {
                            Text(rm.name)
                                .font(.caption.monospaced())
                                .lineLimit(1)
                            Spacer()
                            Text(rm.formattedVRAM)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Button {
                                Task { await vm.unloadModel(rm.name) }
                            } label: {
                                Image(systemName: "eject.circle")
                            }
                            .buttonStyle(.plain)
                            .help("卸载释放内存")
                        }
                    }
                }
            }

            Divider()

            // Quick Actions
            VStack(spacing: 6) {
                Button {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main-console")
                } label: {
                    Label("打开模型管理主控制台", systemImage: "macwindow")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .controlSize(.small)

                HStack(spacing: 6) {
                    Button {
                        vm.openPartnerApp(at: "/Applications/PhotoManager.app", name: "Photo Manager")
                    } label: {
                        Label("Photo Manager", systemImage: "photo")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    Button {
                        vm.openPartnerApp(at: "/Applications/macai.app", name: "macai")
                    } label: {
                        Label("macai", systemImage: "bubble.left")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                }

                Divider()

                HStack {
                    Toggle("开机自启 Ollama", isOn: Binding(
                        get: { vm.config.autoStartOnLogin },
                        set: { vm.applyAutoStartChange($0) }
                    ))
                    .toggleStyle(.checkbox)
                    .font(.caption2)

                    Spacer()

                    Button("退出管理器") {
                        NSApp.terminate(nil)
                    }
                    .font(.caption2)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(width: 300)
    }
}

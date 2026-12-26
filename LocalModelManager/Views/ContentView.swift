import SwiftUI

struct ContentView: View {
    @Bindable var vm: ModelManagerViewModel

    var body: some View {
        NavigationSplitView {
            List(selection: $vm.selectedSection) {
                Section("本地模型控制台") {
                    ForEach(NavSection.allCases) { section in
                        Label(section.rawValue, systemImage: section.icon)
                            .tag(section)
                    }
                }

                Section("实时概览") {
                    HStack {
                        Circle()
                            .fill(vm.isOllamaOnline ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        Text(vm.isOllamaOnline ? "Ollama 在线" : "Ollama 离线")
                            .font(.caption)
                        Spacer()
                        Text(":\(vm.config.port)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("已装模型")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(vm.installedModels.count) 个")
                            .font(.caption.monospacedDigit())
                    }
                    HStack {
                        Text("显存常驻")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(vm.runningModels.count) 个")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(vm.runningModels.isEmpty ? Color.secondary : Color.green)
                    }
                    HStack {
                        Text("开机自启")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(vm.config.autoStartOnLogin ? "已开启" : "已关闭")
                            .font(.caption)
                            .foregroundStyle(vm.config.autoStartOnLogin ? Color.blue : Color.secondary)
                    }
                }
            }
            .listStyle(.sidebar)
            .frame(minWidth: 205, idealWidth: 225)
        } detail: {
            VStack(spacing: 0) {
                if let banner = vm.statusBanner {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(banner)
                            .font(.caption)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            vm.statusBanner = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.12))
                    Divider()
                }

                switch vm.selectedSection {
                case .dashboard:
                    DashboardView(vm: vm)
                case .models:
                    ModelsLibraryView(vm: vm)
                case .guides:
                    GuidesView(vm: vm)
                case .logs:
                    LogsAndDiagnosticsView(vm: vm)
                case .settings:
                    SettingsEndpointsView(vm: vm)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await vm.refreshStatus() }
                } label: {
                    Label("刷新状态", systemImage: "arrow.clockwise")
                }

                if vm.isOllamaOnline {
                    Button {
                        Task { await vm.stopOllamaService() }
                    } label: {
                        Label("停止 Ollama", systemImage: "stop.circle")
                    }
                    .disabled(vm.isServiceBusy)
                } else {
                    Button {
                        Task { await vm.startOllamaService() }
                    } label: {
                        Label("启动 Ollama", systemImage: "play.circle.fill")
                    }
                    .disabled(vm.isServiceBusy)
                }
            }
        }
        .alert("提示", isPresented: Binding(
            get: { vm.errorMessage != nil },
            set: { if !$0 { vm.errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) { vm.errorMessage = nil }
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .frame(minWidth: 980, minHeight: 660)
    }
}

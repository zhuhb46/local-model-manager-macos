import SwiftUI

@main
struct LocalModelManagerApp: App {
    @State private var vm = ModelManagerViewModel()

    var body: some Scene {
        WindowGroup("Local Model Manager", id: "main-console") {
            ContentView(vm: vm)
        }
        .defaultSize(width: 1120, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("刷新服务与模型状态") {
                    Task { await vm.refreshStatus() }
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            CommandMenu("引擎控制") {
                Button("启动 Ollama 服务") {
                    Task { await vm.startOllamaService() }
                }
                .disabled(vm.isOllamaOnline || vm.isServiceBusy)

                Button("重启 Ollama 服务") {
                    Task { await vm.restartOllamaService() }
                }
                .disabled(vm.isServiceBusy)

                Button("停止 Ollama 服务") {
                    Task { await vm.stopOllamaService() }
                }
                .disabled(!vm.isOllamaOnline || vm.isServiceBusy)

                Divider()

                Button("运行监控") { vm.selectedSection = .dashboard }
                    .keyboardShortcut("1", modifiers: .command)
                Button("模型库管理") { vm.selectedSection = .models }
                    .keyboardShortcut("2", modifiers: .command)
                Button("接入教程") { vm.selectedSection = .guides }
                    .keyboardShortcut("3", modifiers: .command)
                Button("日志与诊断") { vm.selectedSection = .logs }
                    .keyboardShortcut("4", modifiers: .command)
                Button("配置与多引擎") { vm.selectedSection = .settings }
                    .keyboardShortcut("5", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarPopoverView(vm: vm)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: vm.isOllamaOnline ? "cpu.fill" : "cpu")
                if vm.isOllamaOnline && !vm.runningModels.isEmpty {
                    Text("\(vm.runningModels.count)")
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

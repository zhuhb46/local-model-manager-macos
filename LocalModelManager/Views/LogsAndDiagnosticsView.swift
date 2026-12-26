import SwiftUI

struct LogsAndDiagnosticsView: View {
    @Bindable var vm: ModelManagerViewModel

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Top Health Diagnostics Section
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("服务健康一键体检", systemImage: "stethoscope")
                        .font(.headline)
                    Spacer()
                    Button {
                        Task { await vm.runDiagnostics() }
                    } label: {
                        if vm.isRunningDiagnostics {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("运行全面自检", systemImage: "checkmark.shield.fill")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(vm.isRunningDiagnostics)
                }

                if vm.diagnostics.isEmpty {
                    Text("点击「运行全面自检」将检查 Ollama 可执行文件、LaunchAgent 开机自启、端口监听、/api/tags（Photo Manager）、/v1/models（macai）以及磁盘剩余空间。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 8)], spacing: 8) {
                        ForEach(vm.diagnostics) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: item.passed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                    .foregroundStyle(item.passed ? .green : .red)
                                    .padding(.top, 1)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.caption.weight(.semibold))
                                    Text(item.detail)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    if let sug = item.suggestion {
                                        Text("建议：\(sug)")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke((item.passed ? Color.green : Color.red).opacity(0.28), lineWidth: 1)
                                    )
                            )
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            // MARK: - Live Log Toolbar
            HStack(spacing: 10) {
                Label("Ollama 实时运行日志", systemImage: "terminal.fill")
                    .font(.subheadline.weight(.semibold))

                Picker("级别", selection: $vm.logLevelFilter) {
                    ForEach(LogLevel.allCases) { lvl in
                        Text(lvl.rawValue).tag(lvl)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
                .controlSize(.small)

                TextField("过滤日志关键词...", text: $vm.logSearchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 190)
                    .controlSize(.small)

                Toggle("自动滚底", isOn: $vm.logAutoScroll)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Spacer()

                Text("\(vm.filteredLogs.count) 行")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button {
                    vm.exportLogs()
                } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                }
                .controlSize(.small)

                Button(role: .destructive) {
                    vm.clearLogs()
                } label: {
                    Label("清空", systemImage: "trash")
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.65))

            Divider()

            // MARK: - Streaming Log Console
            if vm.filteredLogs.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 34))
                        .foregroundStyle(.secondary)
                    Text(vm.logEntries.isEmpty ? "暂无日志输出" : "当前过滤条件下没有匹配的日志")
                        .font(.headline)
                    Text("日志文件位置：\(OllamaProcessManager.logFileURL.path)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(vm.filteredLogs) { entry in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(String(format: "%4d", entry.lineNumber))
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary.opacity(0.65))
                                        .frame(width: 34, alignment: .trailing)

                                    Text(entry.rawText)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(colorForLevel(entry.level))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .id(entry.id)
                            }
                        }
                        .padding(10)
                    }
                    .background(Color(nsColor: .textBackgroundColor))
                    .onChange(of: vm.filteredLogs.last?.id) { _, newId in
                        if vm.logAutoScroll, let newId {
                            proxy.scrollTo(newId, anchor: .bottom)
                        }
                    }
                }
            }
        }
        .onAppear {
            if vm.diagnostics.isEmpty {
                Task { await vm.runDiagnostics() }
            }
        }
    }

    private func colorForLevel(_ level: LogLevel) -> Color {
        switch level {
        case .error: return .red
        case .warn: return .orange
        default: return .primary
        }
    }
}

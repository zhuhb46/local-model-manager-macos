import SwiftUI

struct ModelsLibraryView: View {
    @Bindable var vm: ModelManagerViewModel
    @State private var confirmDeleteModel: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // MARK: - Pull New Model Card
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("拉取新模型（Ollama Library）", systemImage: "arrow.down.circle.fill")
                            .font(.headline)

                        HStack(spacing: 10) {
                            TextField("输入模型名称，例如 qwen3-vl:4b-instruct、qwen3:8b、bge-m3...", text: $vm.pullInputName)
                                .textFieldStyle(.roundedBorder)
                                .disabled(vm.pullState.isPulling)
                                .onSubmit {
                                    vm.startPullModel(vm.pullInputName)
                                }

                            if vm.pullState.isPulling {
                                Button(role: .destructive) {
                                    vm.cancelPull()
                                } label: {
                                    Label("取消拉取", systemImage: "xmark.circle.fill")
                                }
                                .buttonStyle(.borderedProminent)
                            } else {
                                Button {
                                    vm.startPullModel(vm.pullInputName)
                                } label: {
                                    Label("开始拉取", systemImage: "square.and.arrow.down")
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(!vm.isOllamaOnline || vm.pullInputName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }

                        if vm.pullState.isPulling {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text("正在拉取：\(vm.pullState.modelName)")
                                        .font(.caption.weight(.semibold))
                                    Spacer()
                                    Text(vm.pullState.progressText)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                if vm.pullState.totalBytes > 0 {
                                    ProgressView(value: vm.pullState.fraction)
                                } else {
                                    ProgressView().controlSize(.small)
                                }
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.08)))
                        }
                    }
                    .padding(6)
                }

                // MARK: - Installed Local Models
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("本机已安装模型（\(vm.installedModels.count) 个 · 共 \(ByteCountFormatter.string(fromByteCount: vm.totalInstalledBytes, countStyle: .file))）", systemImage: "cube.box.fill")
                                .font(.headline)
                            Spacer()
                            Button {
                                Task { await vm.refreshStatus() }
                            } label: {
                                Label("刷新", systemImage: "arrow.clockwise")
                            }
                            .controlSize(.small)
                        }

                        if !vm.isOllamaOnline {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                Text("Ollama 服务未启动，请先在「运行监控」或菜单栏中启动服务以查看和管理本地模型。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 8)
                        } else if vm.installedModels.isEmpty {
                            Text("当前暂无本地模型，可以从下方精选推荐中一键拉取。")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 8)
                        } else {
                            ForEach(vm.installedModels) { model in
                                let isLoaded = vm.runningModels.contains(where: { $0.name == model.name })
                                let isBusy = vm.busyModelNames.contains(model.name)
                                let bench = vm.benchmarks[model.name]

                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(alignment: .center, spacing: 10) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 6) {
                                                Text(model.name)
                                                    .font(.headline.monospaced())
                                                    .textSelection(.enabled)
                                                if isLoaded {
                                                    tagBadge("已加载显存", .green)
                                                }
                                                if model.isVision {
                                                    tagBadge("Vision 图文", .blue)
                                                }
                                                if model.isThinking {
                                                    tagBadge("Thinking", .purple)
                                                }
                                                if model.supportsTools {
                                                    tagBadge("Tools", .teal)
                                                }
                                            }
                                            HStack(spacing: 12) {
                                                Text("大小：\(model.formattedSize)")
                                                if !model.parameterSize.isEmpty {
                                                    Text("参数：\(model.parameterSize)")
                                                }
                                                if !model.quantization.isEmpty {
                                                    Text("量化：\(model.quantization)")
                                                }
                                                if model.contextLength > 0 {
                                                    Text("上下文：\(model.contextLength)")
                                                }
                                                Text("更新：\(model.shortModifiedDate)")
                                            }
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        HStack(spacing: 6) {
                                            if isBusy {
                                                ProgressView().controlSize(.small)
                                            } else {
                                                if isLoaded {
                                                    Button("卸载") {
                                                        Task { await vm.unloadModel(model.name) }
                                                    }
                                                    .controlSize(.small)
                                                } else {
                                                    Button("预热") {
                                                        Task { await vm.preloadModel(model.name) }
                                                    }
                                                    .controlSize(.small)
                                                }

                                                Button {
                                                    Task { await vm.benchmarkModel(model.name) }
                                                } label: {
                                                    Label("测速", systemImage: "speedometer")
                                                }
                                                .controlSize(.small)

                                                Button {
                                                    Task { await vm.inspectModel(model.name) }
                                                } label: {
                                                    Label("详情", systemImage: "info.circle")
                                                }
                                                .controlSize(.small)

                                                Button(role: .destructive) {
                                                    confirmDeleteModel = model.name
                                                } label: {
                                                    Image(systemName: "trash")
                                                }
                                                .controlSize(.small)
                                                .help("从本机删除该模型释放磁盘空间")
                                            }
                                        }
                                    }

                                    if let bench {
                                        HStack(spacing: 12) {
                                            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                                            Text(String(format: "实测 %.1f tokens/s · 首字 %.2fs · 生成 %d tokens (%@)", bench.tokensPerSecond, bench.ttftSeconds, bench.evalCount, bench.testedAt))
                                                .font(.caption.monospacedDigit().weight(.medium))
                                            Text("「\(bench.sampleReply)」")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                            Spacer()
                                        }
                                        .padding(7)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.green.opacity(0.09)))
                                    }
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color(nsColor: .controlBackgroundColor))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(isLoaded ? Color.green.opacity(0.45) : Color.secondary.opacity(0.16), lineWidth: 1)
                                        )
                                )
                            }
                        }
                    }
                    .padding(6)
                }

                // MARK: - Curated Apple Silicon 24GB Recommended Models
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("精选推荐（适配 Apple Silicon 24GB 统一内存）", systemImage: "star.fill")
                            .font(.headline)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
                            ForEach(CuratedModels.list) { item in
                                let installed = vm.installedModels.contains(where: { $0.name == item.tag })
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(item.title)
                                            .font(.callout.weight(.semibold))
                                            .lineLimit(1)
                                        Spacer()
                                        tagBadge(item.badge, .accentColor)
                                    }
                                    Text("\(item.tag) · \(item.sizeHint)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                    Text(item.bestFor)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                    HStack {
                                        Spacer()
                                        if installed {
                                            Label("已安装", systemImage: "checkmark.circle.fill")
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(.green)
                                        } else {
                                            Button("一键拉取") {
                                                vm.startPullModel(item.tag)
                                            }
                                            .controlSize(.small)
                                            .buttonStyle(.bordered)
                                            .disabled(!vm.isOllamaOnline || vm.pullState.isPulling)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                            }
                        }
                    }
                    .padding(6)
                }
            }
            .padding(18)
        }
        .confirmationDialog(
            "确认删除本地模型？",
            isPresented: Binding(
                get: { confirmDeleteModel != nil },
                set: { if !$0 { confirmDeleteModel = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let name = confirmDeleteModel {
                Button("删除 \(name)", role: .destructive) {
                    Task { await vm.deleteModel(name) }
                    confirmDeleteModel = nil
                }
            }
            Button("取消", role: .cancel) { confirmDeleteModel = nil }
        } message: {
            Text("删除后将释放磁盘空间，后续如需使用可重新拉取。")
        }
        .sheet(item: Binding(
            get: { vm.inspectingDetail.map { DetailSheetWrapper(info: $0) } },
            set: { if $0 == nil { vm.inspectingDetail = nil } }
        )) { wrapper in
            ModelDetailSheet(info: wrapper.info) {
                vm.inspectingDetail = nil
            }
        }
    }

    private func tagBadge(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }
}

private struct DetailSheetWrapper: Identifiable {
    var id: String { info.name }
    let info: ModelDetailInfo
}

private struct ModelDetailSheet: View {
    let info: ModelDetailInfo
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("模型详情：\(info.name)")
                    .font(.title3.monospaced().weight(.bold))
                Spacer()
                Button("关闭") { onClose() }
            }
            HStack(spacing: 14) {
                Text("家族：\(info.family)")
                Text("参数：\(info.parameterSize)")
                Text("量化：\(info.quantization)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !info.parameters.isEmpty {
                        codeBlock("Parameters", info.parameters)
                    }
                    if !info.modelfile.isEmpty {
                        codeBlock("Modelfile", info.modelfile)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 640, height: 480)
    }

    private func codeBlock(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(text)
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
        }
    }
}

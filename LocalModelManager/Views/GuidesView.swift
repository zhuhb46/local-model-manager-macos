import SwiftUI

struct GuidesView: View {
    @Bindable var vm: ModelManagerViewModel

    private var modelName: String {
        vm.guideSelectedModel.isEmpty ? "qwen3-vl:8b-instruct" : vm.guideSelectedModel
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header & Model Selector
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("应用接入教程与本地模型使用手册")
                            .font(.title3.weight(.bold))
                        Text("各业务 App 均通过本地标准 HTTP 接口与模型解耦通信，选择目标模型后自动生成对应配置与代码。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Text("示例模型：")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("示例模型", selection: $vm.guideSelectedModel) {
                            if vm.installedModels.isEmpty {
                                Text("qwen3-vl:8b-instruct").tag("qwen3-vl:8b-instruct")
                            } else {
                                ForEach(vm.installedModels) { m in
                                    Text(m.name).tag(m.name)
                                }
                            }
                        }
                        .labelsHidden()
                        .frame(width: 210)
                    }
                }

                // 1. Photo Manager Integration
                guideCard(
                    title: "1. 接入 Photo Manager（本地照片打标与智能找图）",
                    icon: "photo.on.rectangle.angled",
                    color: .blue,
                    steps: [
                        "确保本管理器中 Ollama 服务处于「运行中」状态（推荐开启开机自启，重启电脑后无需手动管）。",
                        "打开 Photo Manager → 切到「扫描打标」或「智能找图」页，地址保持默认即可自动识别模型。",
                        "强烈推荐使用非强制思考版视觉模型 qwen3-vl:8b-instruct 或 qwen3-vl:4b-instruct。"
                    ],
                    copyLabel: "Photo Manager 接口地址",
                    snippet: vm.config.localAPIURL
                )

                // 2. macai Integration
                guideCard(
                    title: "2. 接入 macai（日常图文交互客户端）",
                    icon: "bubble.left.and.bubble.right.fill",
                    color: .purple,
                    steps: [
                        "打开 macai → Settings (Cmd+,) → API Services → 添加服务。",
                        "API Type 选择「Generic Completions API」（关键：只有此类型支持向 Qwen-VL 上传图片）。",
                        "API URL 填下方地址，API Key 随便填如 ollama，Model 填 \(modelName)，勾选 Image Uploads，Context 建议设为 10~15 messages。"
                    ],
                    copyLabel: "macai OpenAI 兼容接口地址",
                    snippet: "\(vm.config.localAPIURL)/v1/chat/completions"
                )

                // 3. Python / OpenAI SDK Integration
                guideCard(
                    title: "3. Python / OpenAI SDK / 自定义脚本调用",
                    icon: "chevron.left.forwardslash.chevron.right",
                    color: .teal,
                    steps: [
                        "本地 Ollama 原生兼容 OpenAI SDK，无需更换代码库，只需把 base_url 指向本地端口即可离线调用。"
                    ],
                    copyLabel: "Python 调用示例",
                    snippet: """
                    from openai import OpenAI

                    client = OpenAI(base_url="\(vm.config.openAIBaseURL)", api_key="ollama")
                    resp = client.chat.completions.create(
                        model="\(modelName)",
                        messages=[{"role": "user", "content": "你好，用一句话介绍本地部署的优势"}]
                    )
                    print(resp.choices[0].message.content)
                    """
                )

                // 4. Terminal curl test
                guideCard(
                    title: "4. 终端快速连通测试（curl）",
                    icon: "terminal.fill",
                    color: .orange,
                    steps: [
                        "任意时候可在终端运行以下命令验证本地模型接口是否畅通："
                    ],
                    copyLabel: "curl 测试命令",
                    snippet: """
                    curl -s \(vm.config.localAPIURL)/api/chat -d '{
                      "model": "\(modelName)",
                      "stream": false,
                      "messages": [{"role": "user", "content": "你好"}]
                    }'
                    """
                )

                // 5. LAN access for iPhone / iPad
                guideCard(
                    title: "5. 局域网手机 / iPad 访问本机模型",
                    icon: "iphone.radiowaves.left.and.right",
                    color: .indigo,
                    steps: [
                        "前往左侧「配置与多引擎」→ 开启「允许局域网设备访问 (0.0.0.0)」并点击「保存并重启服务」。",
                        "在同 Wi-Fi 下的 iPhone/iPad 客户端（如 Enchanted）中填入下方局域网地址即可调用你 Mac 上的模型。"
                    ],
                    copyLabel: "局域网服务地址",
                    snippet: "http://\(vm.lanIP ?? "你的Mac局域网IP"):\(vm.config.port)"
                )

                // 6. Best practices for Apple Silicon 24GB
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Apple Silicon 24GB 统一内存实操避坑指南", systemImage: "lightbulb.fill")
                            .font(.headline)
                            .foregroundStyle(.orange)

                        tipRow("① 视觉批量任务请用 instruct 版", "避免使用强制输出 <think> 的思考版视觉模型（如旧版 qwen3-vl:8b），否则容易拖慢速度甚至导致 JSON 截断。日常打标和搜图首选 qwen3-vl:8b-instruct。")
                        tipRow("② 24GB 内存甜点区间", "系统 Metal 可用显存约 17.8 GB：4B~8B Q4 模型占用 3~6.5 GB 最流畅；14B Q4 占用约 9~11 GB 可单跑；不建议同时把两个 8B+ 模型常驻显存。")
                        tipRow("③ 用完大任务随时释放显存", "默认空闲 \(vm.config.keepAlive) 后会自动卸载；如果你刚跑完批量修图想腾出内存剪视频或跑其他软件，直接点右上角菜单栏里的「卸载释放内存」即可秒回收。")
                        tipRow("④ 模型文件占用过大怎么办", "单个 8B 模型约 5~6 GB。可以在「配置与多引擎」中把 OLLAMA_MODELS 改到外置高速 SSD，重启服务即可。")
                    }
                    .padding(6)
                }
            }
            .padding(18)
        }
    }

    private func guideCard(
        title: String,
        icon: String,
        color: Color,
        steps: [String],
        copyLabel: String,
        snippet: String
    ) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(title, systemImage: icon)
                        .font(.headline)
                        .foregroundStyle(color)
                    Spacer()
                    Button {
                        vm.copyToClipboard(snippet, label: copyLabel)
                    } label: {
                        Label("一键复制", systemImage: "doc.on.doc")
                    }
                    .controlSize(.small)
                }

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(steps, id: \.self) { step in
                        Text("• \(step)")
                            .font(.callout)
                            .foregroundStyle(.primary.opacity(0.9))
                    }
                }

                Text(snippet)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
            }
            .padding(6)
        }
    }

    private func tipRow(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.callout.weight(.semibold))
            Text(body)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

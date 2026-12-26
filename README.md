<div align="center">
  <img src="Assets/AppIcon_preview.png" width="128" height="128" alt="Local Model Manager Icon" />
  <h1>Local Model Manager</h1>
  <p>macOS 原生本地大模型运行时控制中心（纯 Swift / SwiftUI · 菜单栏常驻 · LaunchAgent 开机自启）</p>
</div>

将本地模型运行时（Ollama 等）与上层 AI 应用（如 `Photo Manager`、`macai`、自定义脚本）彻底解耦，提供一站式启停、监控、拉取、测速、教程与日志诊断。

## 核心功能

1. **顶部菜单栏常驻 + 独立主控制台**：
   - 一眼查看服务在线状态、Apple 统一内存占用、显存活跃模型，一键启停服务或释放显存。
2. **开机自启托管（LaunchAgent）**：
   - 通过 `~/Library/LaunchAgents/local.modelmanager.ollama.plist` 托管 `ollama serve`，重启电脑后自动后台运行，支持在 App 内随时开关。
3. **运行监控仪表盘（`Cmd + 1`）**：
   - 实时监测系统统一内存、磁盘剩余空间及 `/api/ps` 活跃显存模型，支持一键预热加载与一键卸载释放内存。
4. **本地模型库管理（`Cmd + 2`）**：
   - 查看模型大小、参数量、量化等级、上下文及能力徽章（`Vision` / `Thinking` / `Tools`）；
   - 支持流式拉取新模型（含 Apple Silicon 24GB 精选推荐）、一键测速（`tokens/s` 与首字延迟）、查看 `Modelfile` 详情与删除模型。
5. **应用接入教程与避坑手册（`Cmd + 3`）**：
   - 内置 `Photo Manager`、`macai`、Python OpenAI SDK、`curl` 与局域网设备访问的一键复制模板（自动联动当前所选模型）。
6. **实时日志与健康体检（`Cmd + 4`）**：
   - 实时流式追踪 `~/Library/Logs/LocalModelManager/ollama.log`，支持按 `INFO / WARN / ERROR` 过滤、搜索与导出；
   - 一键全面自检二进制路径、LaunchAgent、端口监听、`/api/tags`、`/v1/models` 及磁盘空间。
7. **配置与多引擎预留（`Cmd + 5`）**：
   - 可视化配置二进制路径、局域网访问（`0.0.0.0`）、保活时长（`OLLAMA_KEEP_ALIVE`）、Flash Attention、自定义模型存储目录（支持外置 SSD），并支持添加其他 OpenAI 兼容推理服务（LM Studio / MLX / llama.cpp）统一监测。

## 运行要求
* macOS 14.0+（推荐 Apple Silicon）
* Xcode 15+
* 本地已安装 Ollama

## 编译运行
双击打开 `LocalModelManager.xcodeproj` 按 `Cmd + R` 运行，或命令行编译 Release 版本：

```bash
xcodebuild -project "LocalModelManager.xcodeproj" \
  -scheme LocalModelManager \
  -configuration Release \
  -derivedDataPath .build/DerivedData \
  build
```

## License
[MIT](LICENSE)

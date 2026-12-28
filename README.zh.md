# TaskBaton 任务接力棒

[English](README.md) · **简体中文** · [版本下载](https://github.com/jason-namehard/TaskBaton/releases) · [GitHub Action](docs/GITHUB_ACTION.md) · [试用反馈](https://github.com/jason-namehard/TaskBaton/issues/new?template=trial_feedback.yml)

[![CI](https://github.com/jason-namehard/TaskBaton/actions/workflows/ci.yml/badge.svg)](https://github.com/jason-namehard/TaskBaton/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jason-namehard/TaskBaton?include_prereleases&label=latest)](https://github.com/jason-namehard/TaskBaton/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT.svg)](LICENSE)

**把工作交给下一个编程 Agent，随时看清谁在处理、交回了什么。** TaskBaton 在本机记录请求、每次尝试绑定的会话和回执。你决定用哪些 Agent、按什么顺序交接、谁来验收。

假设写作者把发布说明交给审查方。结果文件已经出现，审查还在进行，下一步该开始吗？TaskBaton 会等到审查方提交完成回执再推进。同一回执重复提交只完成一次，上一轮尝试的回执也无法结束这次任务。

[![文件写入后审查仍在进行，重复发送同一回执只记一次完成](docs/media/preview-zh.gif)](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-zh.mp4)

[在 B 站看 33 秒演示](https://www.bilibili.com/video/BV1Cj1fzvEnQ/) · [下载中文视频](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-zh.mp4) · [查看静态截图](docs/images/ui-tasks-zh.png) · [复现实测](scripts/try-handoff.ps1)

## 无需模型账号，先试一次

| 想做什么 | 从这里开始 |
| --- | --- |
| 打开 Windows 桌面 | [下载自包含 x64 便携预览版](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-v0.6.1-preview.1-portable-win-x64.zip)。完整解压到新的可写目录，双击 `TryDemo.cmd`。 |
| 在 Windows 或 Linux 使用 CLI 和 stdio MCP | [下载 CLI + MCP 包](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-v0.6.1-preview.1-cli-mcp.zip)，安装 [.NET 10 运行库](https://dotnet.microsoft.com/download/dotnet/10.0)，解压后运行 `dotnet taskbaton.dll --help`。 |
| 使用稳定版 Windows 安装器 | [0.6.0 安装器及说明](https://github.com/jason-namehard/TaskBaton/releases/tag/v0.6.0)。预览版单独下载。 |
| 在 PR 里核对交接文件 | [接入只读 GitHub Action](docs/GITHUB_ACTION.md)，也可以先看[完整样本](protocol/examples/minimal)。 |

**亲眼看一次回执改变状态。** 在解压后的 ZIP 根目录用 PowerShell 7 运行 `pwsh ./try-handoff.ps1 -Step`。如果你已安装 .NET 10 SDK，也可以直接从源码运行。

```powershell
git clone https://github.com/jason-namehard/TaskBaton.git
cd TaskBaton
pwsh ./scripts/try-handoff.ps1 -Step
```

| 操作 | CLI 实际检查的结果 |
| --- | --- |
| 写作者发出审查请求 | `awaiting_manual`，等待接手 |
| 审查方开始处理 | `running` |
| 写入结果文件 | 仍为 `running` |
| 审查方提交完成回执 | `succeeded` |
| 重复提交同一回执 | 账本里只有一条完成记录 |

[示例脚本](scripts/try-handoff.ps1) 用两个本地测试角色调用真实 CLI，每一步都查询 SQLite 账本。结束后会显示 `artifacts/handoffs/` 下的新站点路径。去掉 `-Step` 就会自动跑完。桌面演示另用独立目录和预设样本。两者均不调用模型，也不能证明真实宿主已接通。

**便携版数据**。正式使用时双击 `TaskBaton.exe`，请保留标记文件和整个目录。账本默认位于 `data/`，演示单独放在 `demos/`。显式指定的 `--home`、`TASKBATON_HOME`、旧的 `RELAY_HOME` 按此顺序优先于默认位置。搬家前先备份，搬家后检查绝对路径。用过的目录可能含私人数据，请勿直接分享。预览版未签名。[便携版说明](docs/PORTABLE.md) · [下载校验值](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/SHA256SUMS)

## 接入自己的 Agent

1. **登记双方。** 给每个 Agent 起个名字。手动交接可以直接选已有文件，按看板提示复制到对应会话。自动交接需要检查调用方式并验证所需能力。
2. **选路线。** 可直接交给接收方，也可由发送方先做，再交接一棒。固定路线例如“开发 → 测试 → 修改”一共两棒。若最后一次修改后没再测试，看板会明确标注。
3. **定验收上限。** 目标判定和开发与审查都可以指定验收方并填写标准。即使发送方兼任验收方，验收也单独使用会话。最后一次验收仍要求修改时任务暂停，需主动追加次数才会继续。上限填 0 表示不限。
4. **跟进任务。** 可按标题、Agent、任务 ID 或会话 ID 搜索。看板展示当前处理方、回复和需要你决定的下一步。默认先读正文，勾选后能查看含元数据的原文。手动标记完成会单独记录为用户决定。

<details>
<summary>查看任务看板、Agent 管理、连接图和设置</summary>

![隔离站实测画面，发布说明已审查，另外两个任务分别在处理和等待接手](docs/images/ui-tasks-zh.png)

![登记 Agent 和检查桥接能力](docs/images/ui-agents-zh.png)

连接图只读。方向表示接收方有登记的调用方式。能否自动发送取决于已验证的能力和任务自身的自动投递设置。

![三个手动 Agent 的只读连接图](docs/images/ui-connections-zh.png)

可调整主题、语言、通知、保留期和时限。桌面支持英语、简体中文、繁体中文、日语、韩语和西班牙语。

![外观及通知设置](docs/images/ui-settings-zh.png)
</details>

### 投递、隐私与费用

- **手动交接**适用于能读提示词并返回所需文件的 Agent。**自动交接**可使用已配置的 ACP、宿主 CLI 或正在运行的 DSH 桌面接口。导入预设后仍需验证。探针会真实调用宿主，可能产生费用。验证需要 Agent 写出标记并由你确认会话可见，或该方案曾完成真实投递并收到 Agent 回执。
- **投递结果不明**时先检查目标会话，确认确实未收到再允许重发。续接只使用精确绑定的会话，找不到时请重新选择。Zcode 的索引收录不代表侧栏已显示，可用 `taskbaton cli-recipe doctor --agent <id>` 和 `taskbaton session query --agent <id> --refresh` 免费复查。
- **本机存储**无需 TaskBaton 云账号。接入的宿主仍按各自权限、数据处理规则和模型计费方式运行。可选交接规则会在写入前展示，确认后再部署。
- **桌面支持 Windows x64。** 程序运行时会监控回执，包括隐藏到托盘时。所有进程退出后没有后台服务，重开程序或运行 `taskbaton recover` 才能处理积压工作。取消会停止跟踪和后续投递，不会终止已在运行的 Agent。

## 在仓库中核对回执

MIT 许可的 [handoff/1 草案](protocol/HANDOFF.md) 用一个 Markdown 工作单搭配一个 JSON 回执，包含 [schema](protocol/schemas)、[一致性样本](protocol/conformance) 和[校验器](src/TaskBaton.Protocol)。在仓库根目录用 .NET 10 SDK 验证样本。

```sh
dotnet run --project src/TaskBaton.Cli -- handoff verify --file protocol/examples/minimal/HANDOFF.md --receipt protocol/examples/minimal/receipt.json
```

在 GitHub Actions 的 checkout 步骤后加入以下内容，将路径换成自己的交接文件。

```yaml
- uses: jason-namehard/TaskBaton@v0.6.1-preview.1
  with:
    handoff: review/HANDOFF.md
    receipt: review/receipt.json
```

校验通过仅说明文件符合协议并相互匹配。一份如实报告失败的回执也可以通过。[对比同一任务的五份回执（掘金）](https://juejin.cn/post/7723987073485766656) · [在本地复现](docs/GITHUB_ACTION.md#compare-five-receipts-for-one-task) · [本机账本与 CLI 契约](docs/PROTOCOL.md)

**stdio MCP** 每个已登记 Agent 对应一个服务实例。CLI + MCP 包使用 `dotnet mcp/taskbaton-mcp.dll --home <中转站目录> --agent <id>`。Windows 自包含便携版也提供 `mcp\taskbaton-mcp.exe`。调用者身份在启动时固定，工具支持派发、接收、开始、完成、失败、查询状态和读取提示词。原 Agent Relay 的 `relay_task_*` 与 `relay_prompt_show` 名称保持兼容。

## 构建和贡献

```powershell
dotnet restore --locked-mode
dotnet test --configuration Release --no-restore
```

Windows 另运行 `pwsh ./scripts/test-desktop.ps1` 检查 WPF 控件交互。[贡献指南](CONTRIBUTING.md) 介绍打包和隔离测试。[CI](.github/workflows/ci.yml) 在 Windows、Linux 验证 CLI 与协议。模拟宿主不能替代真实接入验证，欢迎提供宿主版本及会话可见性的实际反馈。

[分享试用情况](https://github.com/jason-namehard/TaskBaton/issues/new?template=trial_feedback.yml) 或[报告问题](https://github.com/jason-namehard/TaskBaton/issues/new?template=bug_report.yml)时，请去掉私人路径、对话和凭据。项目确实帮到你时，欢迎点 Star 让更多维护者发现它。

[上手指南](docs/GETTING_STARTED.md) · [会话管理](docs/SESSIONS.md) · [适配器](docs/ADAPTERS.md) · [架构](docs/ARCHITECTURE.md) · [更新记录](CHANGELOG.md) · [预览版说明](docs/releases/v0.6.1-preview.1.md)

TaskBaton 原名 Agent Relay，源码采用 [MIT](LICENSE) 许可，二进制包包含适用[独立条款](DISTRIBUTION_TERMS.md)的组件，详见[第三方声明](THIRD_PARTY_NOTICES.md)。

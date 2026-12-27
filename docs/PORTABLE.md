# TaskBaton · Windows x64 portable

[简体中文](#简体中文) · [GitHub](https://github.com/jason-namehard/TaskBaton) · [Report a problem](https://github.com/jason-namehard/TaskBaton/issues/new/choose)

Extract the entire ZIP into a **new, writable folder**. Keep `taskbaton.portable` next to `TaskBaton.exe`. The desktop app, command line, MCP server and notification helper include their .NET runtimes.

## Try a handoff

1. Double-click **TryDemo.cmd**. Open the completed sample in **Tasks** and compare the request, result and receipt. Each demo uses a separate ledger under `demos\` and preset outcomes. It requires no account or model.
2. To see a receipt change the task state, open PowerShell 7 in this folder and run `pwsh ./try-handoff.ps1`. This runs the bundled CLI against two local fixtures. Writing the result leaves the task running. Submitting the receipt completes it once, even when replayed. The script prints the path to its isolated ledger.
3. For your own work, open **TaskBaton.exe**, register two agents and create a manual handoff. Automatic delivery requires a verified bridge. Install external agents and adapters separately. Their own account rules and charges apply to real calls and probes.

Run `.\cli\taskbaton.exe --help` for commands. Existing scripts can use `cli\tb.exe` or `cli\relay.exe`. For stdio MCP, set the host command to the **absolute path** of `mcp\taskbaton-mcp.exe` (alias `mcp\relay-mcp.exe`) and pass `--agent` followed by a registered, validated agent ID.

## Keep your data

Normal launches use the adjacent `data\` folder. An explicit `--home`, then `TASKBATON_HOME`, then `RELAY_HOME` take precedence. Check those overrides if an unexpected ledger opens. Keep used folders private.

Before moving or upgrading, finish active work, exit from the tray, stop CLI/MCP clients and back up your data. Move the whole folder together, or extract an upgrade into a fresh folder and copy your backed-up `data\` into it before first use. Check any absolute paths to work files, agents and MCP commands after moving. Remove installed handoff rules in Settings before discarding the old station.

## 简体中文

将整个 ZIP 解压到**新建且可写的目录**，保留 `TaskBaton.exe` 旁的 `taskbaton.portable`。桌面程序、命令行、MCP 服务和通知程序均自带 .NET 运行库。

1. 双击 **TryDemo.cmd**，在「任务」中打开已完成的样例，对照请求、结果和回执。每次演示都会在 `demos\` 下生成独立账本，使用预设结果，无需账号，不调用模型。
2. 在解压目录打开 PowerShell 7，运行 `pwsh ./try-handoff.ps1`。内置 CLI 会让两个本地测试角色走完一次交接。写出结果文件时任务仍在运行，提交回执后才完成，重复提交也只记一次。脚本最后会显示独立账本的位置。
3. 正式使用时双击 **TaskBaton.exe**，先登记两个 Agent，再创建手动交接。自动投递需要经过验证的桥接。外部 Agent 和适配器需另行安装，真实调用和探针可能产生费用。

运行 `.\cli\taskbaton.exe --help` 查看命令，旧脚本也可调用 `cli\tb.exe` 或 `cli\relay.exe`。使用 stdio MCP 时，宿主启动命令填写 `mcp\taskbaton-mcp.exe` 的**绝对路径**，兼容入口为 `mcp\relay-mcp.exe`。参数依次填写 `--agent` 和已登记并验证的 Agent ID。

正常启动默认使用同目录的 `data\`。显式参数 `--home`、环境变量 `TASKBATON_HOME`、`RELAY_HOME` 按此顺序优先。若打开了其他账本，请检查这些设置。使用后的目录可能含私人数据，请勿直接分享。

搬家或升级前，先完成在途任务，从托盘退出，关闭 CLI 和 MCP 客户端并备份数据。搬家时整体移动目录。升级时解压至新目录，首次启动前将备份的 `data\` 复制进去。移动后请核对工作文件、Agent 和 MCP 命令中的绝对路径。弃用旧中转站前，请先在设置中移除已部署的交接规则。

---

**License / 许可** · MIT (`LICENSE`) · `DISTRIBUTION_TERMS.md` · `THIRD_PARTY_NOTICES.md` · `licenses/`

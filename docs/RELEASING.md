# 预览版发布流程

版本由 `Directory.Build.props` 的 `Version` 定义。CLI 的 `--version`、MCP serverInfo、GUI 和分发包使用同一版本；`relay_version=1` 是 JSON 协议版本，不随产品版本更名。

1. 修改版本、CHANGELOG、上手指南中的版本链接，准备 `docs/releases/v<Version>.md`。
2. 从开发分支开 PR，或将候选提交推送到 `release/<Version>` 分支。两种方式都先跑 Windows/Linux CI。验证通过后才合入 main，再核对主线 CI。Windows 额外运行真实 WPF 控件交互；两端均执行核心回归、锁定恢复、许可检查和包检查。
3. 本地可用 `pwsh ./scripts/package.ps1 -Flavor Windows` 或 `Portable` 生成同结构 ZIP。脚本使用新的 staging 目录，拒绝覆盖同名包；移除旧的构建输出前核对实际路径，或指定新 `-OutputDirectory`。
4. 为通过验证的提交创建带说明的版本标签并推送。标签必须与源版本一致，禁止移动已发布标签。
5. 标签 CI 成功后，Release job 汇总三种 ZIP 和 `SHA256SUMS`。GitHub CLI 根据标签中的 `-preview.` 选择预览发布或正式发布，预览版不替换最新稳定版。只有 Release job 有 `contents: write`，普通 PR/测试为只读。
6. 确认公开 Release 的标签、提交与三个 ZIP 名称一致，再按 `SHA256SUMS` 校验。若存在 `docs/releases/<tag>/*.mp4`，工作流会同时发布该版本的演示视频并计算摘要。用户下载的是 ZIP 应用附件；GitHub 自动生成的 Source code 是源码。

示例命令（替换版本和目标提交）：

```powershell
git tag -a v0.1.0-preview.1 <verified-commit> -m 'TaskBaton 0.1.0-preview.1'
git push origin v0.1.0-preview.1
```

构建产物不包含认证、宿主原始配置、数据库或迁移备份。Windows 包保留 .NET 与通知组件分发条款；Portable 包不夹带旧 GUI 输出。

若标签工作流失败，先处理具体失败，未公开的构建不算发布成功。已有公开 Release 和同名资产不自动覆盖；后续修复使用新的预览版本。

工作流复用 GitHub 官方 [upload/download artifact](https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts) 与 [GitHub CLI release create](https://cli.github.com/manual/gh_release_create)。

## Windows 自包含便携版

运行 `pwsh ./scripts/build-portable.ps1 -Zip`，再运行 `pwsh ./scripts/test-portable.ps1`。产物位于 `artifacts/portable/`。已有目录可能含正式账本，因此同名目录或同名 ZIP 会导致构建停止。重建时用全新的 `-OutputDirectory`，并把生成的 ZIP 路径作为 `-ArchivePath` 传给验收脚本。只对可信构建运行验收。

`-portable-win-x64.zip` 在包根提供 `TaskBaton.exe`、空的 `data/` 和自包含 CLI/MCP。原布局 `-windows-x64.zip` 以及跨平台 `-cli-mcp.zip` 仍由 `package.ps1` 生成。这两个包的 CLI/MCP 依赖系统 .NET 10 运行库。

## Windows 安装版

在 Windows x64 上先安装 [Inno Setup](https://jrsoftware.org/isinfo.php)，然后用 `pwsh ./scripts/build-installer.ps1 -InnoCompiler <ISCC.exe 路径> -OutputDirectory <输出目录>` 构建 `TaskBaton-v<Version>-windows-x64-setup.exe`。安装版将 CLI、MCP、GUI 和通知运行库一并打包；脚本验证运行时构建的依赖与锁定的项目依赖一致，并检查安装内容不包含账本或认证文件。

安装器按当前用户安装；卸载默认保留数据，并可选择移除当前站点登记的规则、清除账本与偏好。工作区文件保留；其他站点规则需分别处理。没有代码签名时，Windows 可能提示未知发布者。

标签工作流生成三个 ZIP；如果发布包含 Windows 安装版，还需将经验证的安装器添加到同一 Release。正式版本不标为预览版。

param(
    [string]$Dotnet = 'dotnet',
    [string]$OutputDirectory,
    [switch]$Zip
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
[xml]$props = Get-Content (Join-Path $projectRoot 'Directory.Build.props')
$version = [string]$props.Project.PropertyGroup.Version
$name = "TaskBaton-v$version-portable-win-x64"
$out = if ($OutputDirectory) { [IO.Path]::GetFullPath($OutputDirectory) } else { Join-Path $projectRoot "artifacts/portable/$name" }
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Recurse -Force }
New-Item -ItemType Directory -Path $out -Force | Out-Null

function Publish-Project([string]$project, [string]$destination) {
    & $Dotnet publish (Join-Path $projectRoot $project) -c Release -p:PublishSingleFile=false -o $destination
    if ($LASTEXITCODE -ne 0) { throw "Publish failed: $project" }
}

function Publish-SelfContained([string]$project, [string]$destination) {
    # CLI/MCP do not declare a runtime identifier, so restore them into an isolated artifacts
    # directory; this keeps the repository's framework-dependent lock files unchanged.
    $build = Join-Path $projectRoot ('artifacts/portable-build/' + [guid]::NewGuid().ToString('N'))
    & $Dotnet publish (Join-Path $projectRoot $project) -c Release -r win-x64 --self-contained `
        --artifacts-path $build -o $destination `
        "-p:NuGetLockFilePath=$build/isolated-unused.lock.json" `
        -p:RestorePackagesWithLockFile=false -p:RestoreLockedMode=false
    if ($LASTEXITCODE -ne 0) { throw "Self-contained publish failed: $project" }
}

# The desktop app sits at the package root; CLI and MCP live in subfolders so their apphost names
# do not collide with TaskBaton.exe on case-insensitive Windows.
Publish-Project 'src/TaskBaton.Desktop/TaskBaton.Desktop.csproj' $out
Publish-SelfContained 'src/TaskBaton.Cli/TaskBaton.Cli.csproj' (Join-Path $out 'cli')
Publish-SelfContained 'src/TaskBaton.Mcp/TaskBaton.Mcp.csproj' (Join-Path $out 'mcp')
Publish-Project 'src/TaskBaton.Notify/TaskBaton.Notify.csproj' (Join-Path $out 'desktop')

# Rename the desktop apphost; .NET apphosts keep the managed DLL name embedded, so this is safe.
Move-Item -LiteralPath (Join-Path $out 'TaskBaton.Desktop.exe') -Destination (Join-Path $out 'TaskBaton.exe')
foreach ($alias in @('relay', 'tb')) {
    Copy-Item -LiteralPath (Join-Path $out 'cli/taskbaton.exe') -Destination (Join-Path $out ('cli/' + $alias + '.exe'))
}
Copy-Item -LiteralPath (Join-Path $out 'mcp/taskbaton-mcp.exe') -Destination (Join-Path $out 'mcp/relay-mcp.exe')

Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSE'), (Join-Path $projectRoot 'THIRD_PARTY_NOTICES.md'), (Join-Path $projectRoot 'DISTRIBUTION_TERMS.md') -Destination $out
Copy-Item -LiteralPath (Join-Path $projectRoot 'licenses') -Destination $out -Recurse -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/PACKAGE_USAGE.md') -Destination (Join-Path $out 'README.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/GETTING_STARTED.md') -Destination (Join-Path $out 'GETTING_STARTED.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/CONFIGURATION_ASSISTANT.md') -Destination (Join-Path $out 'CONFIGURATION_ASSISTANT.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/SESSIONS.md') -Destination (Join-Path $out 'SESSIONS.md')

New-Item -ItemType File -Path (Join-Path $out 'taskbaton.portable') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $out 'data') -Force | Out-Null

$readme = @"
TaskBaton $version 便携版

启动：双击 TaskBaton.exe
数据：本目录 data\（首次启动自动创建账本）
CLI：cli\taskbaton.exe（兼容 cli\relay.exe、cli\tb.exe）
MCP：mcp\taskbaton-mcp.exe（兼容 mcp\relay-mcp.exe）
演示：TaskBaton.exe --demo（虚构数据，不调用真实 Agent）

这是免安装测试包，不会读写已安装版的 %LOCALAPPDATA%\TaskBaton。
整个目录可以复制到别的电脑使用；Node/ACP 适配器仍需另行安装。
"@
[IO.File]::WriteAllText((Join-Path $out '便携版说明.txt'), $readme, (New-Object Text.UTF8Encoding($true)))

# Optional Authenticode signing (2026-11-21, ZCode): no-ops unless TASKBATON_SIGN_PFX is set.
& (Join-Path $PSScriptRoot 'sign-output.ps1') -OutputDirectory $out
Write-Output $out
if ($Zip) {
    $zipPath = $out + '.zip'
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
    Compress-Archive -LiteralPath $out -DestinationPath $zipPath -CompressionLevel Optimal
    Write-Output $zipPath
}

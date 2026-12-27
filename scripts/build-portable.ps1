param(
    [string]$Dotnet = 'dotnet',
    [string]$OutputDirectory,
    [string]$BuildDirectory,
    [switch]$Zip
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'The Windows x64 portable package must be built on Windows.' }
$projectRoot = Split-Path -Parent $PSScriptRoot
[xml]$props = Get-Content -LiteralPath (Join-Path $projectRoot 'Directory.Build.props') -Raw
$version = [string]$props.Project.PropertyGroup.Version
if ($version -notmatch '^\d+\.\d+\.\d+(-preview\.\d+)?$') { throw 'Expected a release or preview version.' }
if ($env:GITHUB_REF_TYPE -eq 'tag' -and $env:GITHUB_REF_NAME -ne "v$version") { throw 'Release tag does not match the source version.' }
$name = "TaskBaton-v$version-portable-win-x64"
$out = if ($OutputDirectory) {
    [IO.Path]::TrimEndingDirectorySeparator($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory))
} else { Join-Path $projectRoot "artifacts/portable/$name" }
$zipPath = "$out.zip"
# A previous output may now be a live installation with the user's only ledger in data/.
if (Test-Path -LiteralPath $out) { throw "Portable output already exists. Choose a new -OutputDirectory to preserve its data: $out" }
if ($Zip -and (Test-Path -LiteralPath $zipPath)) { throw "Portable archive already exists. Choose a new -OutputDirectory: $zipPath" }
$build = if ($BuildDirectory) {
    $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BuildDirectory)
} else { Join-Path $projectRoot ('artifacts/portable-build/' + [guid]::NewGuid().ToString('N')) }
if (Test-Path -LiteralPath $build) { throw "Build directory already exists: $build" }
New-Item -ItemType Directory -Path $build | Out-Null
New-Item -ItemType Directory -Path $out | Out-Null

function Get-PackageIdentities([string]$artifacts, [string]$project) {
    $assets = Get-Content -LiteralPath (Join-Path $artifacts "obj/$project/project.assets.json") -Raw | ConvertFrom-Json
    $assets.libraries.PSObject.Properties | Where-Object { $_.Value.type -eq 'package' } |
        ForEach-Object { "$($_.Name) $($_.Value.sha512)" }
}

function Publish-PortableProject([string]$project, [string]$destination, [switch]$AddRuntime) {
    $path = Join-Path $projectRoot "src/$project/$project.csproj"
    & $Dotnet restore $path --locked-mode --artifacts-path $build
    if ($LASTEXITCODE -ne 0) { throw "Locked restore failed: $project" }
    # Keep local debug symbols and absolute build paths out of the distributed binaries.
    $publish = @('publish', $path, '-c', 'Release', '-o', $destination, '-p:DebugType=None', '-p:DebugSymbols=false')
    if ($AddRuntime) {
        # CLI and MCP have framework-dependent locks. As in the installer build, isolate the
        # win-x64 restore and check its packages against the locked restore before distribution.
        $runtime = Join-Path $build 'runtime'
        & $Dotnet @publish -r win-x64 --self-contained --artifacts-path $runtime `
            "-p:NuGetLockFilePath=$runtime/isolated-unused.lock.json" -p:RestorePackagesWithLockFile=false -p:RestoreLockedMode=false
        if ($LASTEXITCODE -ne 0) { throw "Self-contained publish failed: $project" }
        $difference = Compare-Object -CaseSensitive (Get-PackageIdentities $build $project) (Get-PackageIdentities $runtime $project)
        if ($difference) { throw "Self-contained packages differ from locked restore for $project. Differences: $($difference.InputObject -join ', ')" }
    } else {
        & $Dotnet @publish --no-restore --artifacts-path $build -p:PublishSingleFile=false
        if ($LASTEXITCODE -ne 0) { throw "Publish failed: $project" }
    }
}

# The desktop app sits at the package root; CLI and MCP live in subfolders so their apphost names
# do not collide with TaskBaton.exe on case-insensitive Windows.
Publish-PortableProject 'TaskBaton.Desktop' $out
Publish-PortableProject 'TaskBaton.Cli' (Join-Path $out 'cli') -AddRuntime
Publish-PortableProject 'TaskBaton.Mcp' (Join-Path $out 'mcp') -AddRuntime
Publish-PortableProject 'TaskBaton.Notify' (Join-Path $out 'desktop')

# Rename the desktop apphost; .NET apphosts keep the managed DLL name embedded, so this is safe.
Move-Item -LiteralPath (Join-Path $out 'TaskBaton.Desktop.exe') -Destination (Join-Path $out 'TaskBaton.exe')
foreach ($alias in @('relay', 'tb')) {
    Copy-Item -LiteralPath (Join-Path $out 'cli/taskbaton.exe') -Destination (Join-Path $out ('cli/' + $alias + '.exe'))
}
Copy-Item -LiteralPath (Join-Path $out 'mcp/taskbaton-mcp.exe') -Destination (Join-Path $out 'mcp/relay-mcp.exe')

Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSE'), (Join-Path $projectRoot 'THIRD_PARTY_NOTICES.md'), (Join-Path $projectRoot 'DISTRIBUTION_TERMS.md') -Destination $out
Copy-Item -LiteralPath (Join-Path $projectRoot 'licenses') -Destination $out -Recurse
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/PORTABLE.md') -Destination (Join-Path $out 'README.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/GETTING_STARTED.md') -Destination (Join-Path $out 'GETTING_STARTED.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/CONFIGURATION_ASSISTANT.md') -Destination (Join-Path $out 'CONFIGURATION_ASSISTANT.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/SESSIONS.md') -Destination (Join-Path $out 'SESSIONS.md')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'try-handoff.ps1') -Destination $out

# Use the licenses from the runtime packs actually restored for the Windows projects.
$assets = Get-Content -Raw -LiteralPath (Join-Path $build 'obj/TaskBaton.Desktop/project.assets.json') | ConvertFrom-Json
foreach ($pack in @('Microsoft.NETCore.App.Runtime.win-x64', 'Microsoft.WindowsDesktop.App.Runtime.win-x64')) {
    $dependency = $assets.project.frameworks.PSObject.Properties.Value.downloadDependencies | Where-Object name -eq $pack
    if (-not $dependency) { throw "Missing runtime pack in desktop restore: $pack" }
    $packVersion = $dependency.version.Trim('[',']').Split(',')[0].Trim()
    $package = $assets.packageFolders.PSObject.Properties.Name |
        ForEach-Object { Join-Path $_ "$pack/$packVersion" } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $package) { throw "Restored runtime pack not found: $pack/$packVersion" }
    $files = Get-ChildItem -LiteralPath $package -File | Where-Object Name -Match '^(LICENSE(\.TXT)?|THIRD-PARTY-NOTICES\.TXT)$'
    if (-not ($files.Name -match '^LICENSE') -or ($pack -like 'Microsoft.NETCore.*' -and 'THIRD-PARTY-NOTICES.TXT' -notin $files.Name)) {
        throw "Missing runtime license or notices: $pack/$packVersion"
    }
    $target = New-Item -ItemType Directory -Path (Join-Path $out "licenses/dotnet-runtime/$pack/$packVersion")
    Copy-Item -LiteralPath $files.FullName -Destination $target.FullName
}

New-Item -ItemType File -Path (Join-Path $out 'taskbaton.portable') | Out-Null
New-Item -ItemType Directory -Path (Join-Path $out 'data') | Out-Null
[IO.File]::WriteAllLines((Join-Path $out 'TryDemo.cmd'), @('@echo off', 'start "" "%~dp0TaskBaton.exe" --demo'), [Text.Encoding]::ASCII)

$readme = @"
TaskBaton $version 便携版

启动：双击 TaskBaton.exe
数据：本目录 data\（首次启动自动创建账本）
CLI：cli\taskbaton.exe（兼容 cli\relay.exe、cli\tb.exe）
MCP：mcp\taskbaton-mcp.exe（兼容 mcp\relay-mcp.exe）
演示：双击 TryDemo.cmd（虚构数据，不调用真实 Agent）

显式指定 --home 或设置 TASKBATON_HOME、RELAY_HOME 会覆盖默认数据位置。
搬家和升级前请退出程序并备份数据。详见 README.md。外部 Agent 及适配器需另行安装。
"@
[IO.File]::WriteAllText((Join-Path $out '便携版说明.txt'), $readme, (New-Object Text.UTF8Encoding($true)))

& (Join-Path $PSScriptRoot 'sign-output.ps1') -OutputDirectory $out
$private = Get-ChildItem -LiteralPath $out -Recurse -File -Force | Where-Object {
    $_.Name -match '^(auth\.json|credentials\.json|config\.toml|desktop\.preferences\.json|.+\.location\.json|.+\.(db|sqlite)(-wal|-shm|-journal)?|.+\.pfx|original\.bin|backup\.bin|proposed\.bin)$'
}
if ($private) { throw "Private data in portable payload: $($private.FullName -join ', ')" }
if (Get-ChildItem -LiteralPath (Join-Path $out 'data') -Force) { throw 'Portable data directory must be empty.' }
Write-Output $out
if ($Zip) {
    [IO.Compression.ZipFile]::CreateFromDirectory($out, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $true)
    Write-Output $zipPath
}

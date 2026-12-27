# Test the artifact as a user receives it. Only run this against a trusted local build.
param([string]$ArchivePath, [string]$WorkDirectory)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'The portable smoke test runs Windows x64 executables.' }
$projectRoot = Split-Path -Parent $PSScriptRoot
[xml]$props = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'Directory.Build.props')
$version = [string]$props.Project.PropertyGroup.Version
if (-not $ArchivePath) { $ArchivePath = Join-Path $projectRoot "artifacts/portable/TaskBaton-v$version-portable-win-x64.zip" }
if (-not $WorkDirectory) { $WorkDirectory = Join-Path $projectRoot ('artifacts/portable-check/' + [guid]::NewGuid().ToString('N')) }
$archive = (Get-Item -LiteralPath $ArchivePath).FullName
$work = (New-Item -ItemType Directory -Path $WorkDirectory).FullName

# A repeat build must stop before invoking dotnet or touching either pre-existing output.
function Assert-PortableCollision([string]$path, [string]$sentinel, [string]$reason) {
    [IO.File]::WriteAllText($sentinel, 'preserve')
    try {
        & (Join-Path $PSScriptRoot 'build-portable.ps1') -OutputDirectory $path -Zip -Dotnet (Join-Path $work 'must-not-run.exe')
    } catch {
        if (-not $_.Exception.Message.StartsWith($reason)) { throw }
        if ([IO.File]::ReadAllText($sentinel) -ne 'preserve') { throw "Build changed existing output: $sentinel" }
        return
    }
    throw "Build accepted an existing output: $sentinel"
}
$used = Join-Path $work 'existing'
New-Item -ItemType Directory -Path (Join-Path $used 'data') | Out-Null
Assert-PortableCollision $used (Join-Path $used 'data/taskbaton.db') 'Portable output already exists'
$published = Join-Path $work 'published'
Assert-PortableCollision $published "$published.zip" 'Portable archive already exists'
if (Test-Path -LiteralPath $published) { throw 'Existing ZIP should block creation of any new output.' }

$expanded = Join-Path $work 'expanded'
[IO.Compression.ZipFile]::ExtractToDirectory($archive, $expanded)
$roots = @(Get-ChildItem -LiteralPath $expanded -Force)
if ($roots.Count -ne 1 -or -not $roots[0].PSIsContainer) { throw 'Expected one top-level directory in the ZIP.' }
$payload = $roots[0].FullName
$locks = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'src/TaskBaton.Notify/packages.lock.json') | ConvertFrom-Json
$appSdk = $locks.dependencies.PSObject.Properties.Value.'Microsoft.WindowsAppSDK.Runtime'.resolved
foreach ($file in @('taskbaton.portable','TaskBaton.exe','TaskBaton.Desktop.dll','coreclr.dll','PresentationFramework.dll',
    'desktop/TaskBaton.Notify.exe','desktop/coreclr.dll','cli/taskbaton.exe','cli/coreclr.dll','cli/relay.exe','cli/tb.exe',
    'mcp/taskbaton-mcp.exe','mcp/coreclr.dll','mcp/relay-mcp.exe','TryDemo.cmd','try-handoff.ps1','README.md',
    'LICENSE','THIRD_PARTY_NOTICES.md','DISTRIBUTION_TERMS.md','licenses/MCP-SDK-Apache-2.0.txt',
    "licenses/nuget/microsoft.windowsappsdk.runtime/$appSdk/license.txt","licenses/nuget/microsoft.windowsappsdk.runtime/$appSdk/NOTICE.txt")) {
    if (-not (Test-Path -LiteralPath (Join-Path $payload $file) -PathType Leaf)) { throw "Missing portable file: $file" }
}
if ((Get-Content -LiteralPath (Join-Path $payload 'TryDemo.cmd') -Raw) -notlike '*"%~dp0TaskBaton.exe" --demo*') {
    throw 'TryDemo.cmd must point to the portable desktop app.'
}
# A development machine with .NET installed can also launch a framework-dependent binary.
# Check included frameworks and their exact runtime notices in each published component.
$windowsApps = @('TaskBaton.Desktop','desktop/TaskBaton.Notify')
foreach ($app in ($windowsApps + @('cli/taskbaton','mcp/taskbaton-mcp'))) {
    $config = Get-Content -Raw -LiteralPath (Join-Path $payload "$app.runtimeconfig.json") | ConvertFrom-Json
    $included = $config.runtimeOptions.includedFrameworks
    if ('Microsoft.NETCore.App' -notin $included.name -or ($app -in $windowsApps -and 'Microsoft.WindowsDesktop.App' -notin $included.name)) {
        throw "Required self-contained framework missing: $app"
    }
    foreach ($framework in $included) {
        $pack = "$($framework.name).Runtime.win-x64/$($framework.version)"
        $files = Get-ChildItem -LiteralPath (Join-Path $payload "licenses/dotnet-runtime/$pack") -File | Where-Object Length -gt 0
        if (-not ($files.Name -match '^LICENSE') -or ($framework.name -eq 'Microsoft.NETCore.App' -and 'THIRD-PARTY-NOTICES.TXT' -notin $files.Name)) {
            throw "Missing runtime license or notices in archive: $pack"
        }
    }
}
if (Get-ChildItem -LiteralPath (Join-Path $payload 'data') -Force) { throw 'Expected an empty portable data directory.' }
Write-Output 'Verified non-overwrite guards, portable layout, runtime licenses and empty data.'

function Invoke-PortableCli([string]$entry) {
    $stdout = & (Join-Path $payload "cli/$entry.exe") @args
    if ($LASTEXITCODE -ne 0) { throw "$entry $args failed ($LASTEXITCODE): $stdout" }
    $response = $stdout | ConvertFrom-Json
    if ($response.ok -ne $true) { throw "$entry $args returned an error: $stdout" }
    return $response.data
}

function Read-PortableMcpResult([Diagnostics.Process]$process, [int]$id) {
    $line = $process.StandardOutput.ReadLineAsync()
    if (-not $line.Wait(15000)) { throw "MCP response $id timed out." }
    $response = $line.Result | ConvertFrom-Json
    if ($response.id -ne $id -or $null -eq $response.result) { throw "MCP request $id failed: $($line.Result)" }
    return $response.result
}

function Test-PortableMcp([string]$entry) {
    $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $payload "mcp/$entry.exe"), '--agent portable-test')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.StandardInputEncoding = $start.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.StandardInput.WriteLine('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"portable-test","version":"1"}}}')
        $server = (Read-PortableMcpResult $process 1).serverInfo
        if ($server.name -ne 'taskbaton' -or $server.version -ne $version) { throw "Unexpected $entry identity: $server" }
        $process.StandardInput.WriteLine('{"jsonrpc":"2.0","method":"notifications/initialized"}')
        $process.StandardInput.WriteLine('{"jsonrpc":"2.0","id":2,"method":"tools/list"}')
        $tools = (Read-PortableMcpResult $process 2).tools.name
        if ('relay_task_dispatch' -notin $tools -or 'relay_task_complete' -notin $tools) { throw "Missing task tools in $entry." }
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(15000)) { throw "$entry did not exit after stdin closed." }
        if ($process.ExitCode -ne 0) { throw "$entry failed with exit code $($process.ExitCode)." }
    } finally {
        if (-not $process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
}

# Exercise default portable resolution without inheriting an operator's station overrides.
$previousHome = $env:TASKBATON_HOME
$previousLegacyHome = $env:RELAY_HOME
try {
    $env:TASKBATON_HOME = $null
    $env:RELAY_HOME = $null
    $reported = & (Join-Path $payload 'cli/taskbaton.exe') --version
    if ($LASTEXITCODE -ne 0 -or $reported.Split('+')[0] -ne $version) { throw "Unexpected CLI version: $reported" }
    $station = (Invoke-PortableCli taskbaton init).home
    if ($station -ne (Join-Path $payload 'data') -or -not (Test-Path -LiteralPath (Join-Path $station 'taskbaton.db'))) {
        throw "Portable CLI did not initialize the local data folder: $station"
    }
    $fixture = Join-Path $work 'fixture.toml'
    [IO.File]::WriteAllText($fixture, 'fixture=true')
    $null = Invoke-PortableCli relay agent register --id portable-test --host fixture --config-path $fixture
    $null = Invoke-PortableCli tb agent validate --id portable-test

    # Move the extracted copy while its location file still points at the previous absolute path.
    [IO.File]::WriteAllText((Join-Path $station 'taskbaton.location.json'), (@{home=$station} | ConvertTo-Json))
    Rename-Item -LiteralPath $payload -NewName 'TaskBaton moved 移动'
    $payload = Join-Path $expanded 'TaskBaton moved 移动'
    $agent = Invoke-PortableCli taskbaton agent list
    if ($agent.agent_id -ne 'portable-test' -or $agent.validation_status -ne 'path_verified' -or (Test-Path -LiteralPath $station)) {
        throw 'The moved package did not reuse the portable ledger.'
    }
    Test-PortableMcp taskbaton-mcp
    Test-PortableMcp relay-mcp
    & (Join-Path $payload 'try-handoff.ps1') -Directory (Join-Path $work 'handoff')
    Write-Output "Portable $version passed CLI, alias, relocation, MCP and handoff checks."
} finally {
    $env:TASKBATON_HOME = $previousHome
    $env:RELAY_HOME = $previousLegacyHome
}

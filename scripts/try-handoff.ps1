#requires -Version 7.0
<#
Run a real CLI handoff between two local fixtures. No account or model needed.
Use -Step to inspect the ledger between events, or -Directory to choose a new folder.
#>
[CmdletBinding()]
param([string]$Directory, [switch]$Step)

$ErrorActionPreference = 'Stop'
# The CLI deliberately returns 4 when an operator must pass the request on.
$PSNativeCommandUseErrorActionPreference = $false
$portable = Join-Path $PSScriptRoot 'cli/taskbaton.exe'
$dll = Join-Path $PSScriptRoot 'taskbaton.dll'
if (Test-Path -LiteralPath $portable) {
    $program = $portable
    $prefix = @()
} else {
    $program = 'dotnet'
    if (-not (Test-Path -LiteralPath $dll)) {
        $project = Join-Path $PSScriptRoot '../src/TaskBaton.Cli'
        $dll = Join-Path $project 'bin/Release/net10.0/taskbaton.dll'
        & dotnet build "$project/TaskBaton.Cli.csproj" -c Release -p:RestoreLockedMode=true --verbosity quiet
        if ($LASTEXITCODE -ne 0) { throw 'Could not build the CLI. Check that the .NET 10 SDK is installed.' }
    }
    $prefix = @($dll)
}

if (-not $Directory) {
    $Directory = Join-Path $PWD ('artifacts/handoffs/' + [guid]::NewGuid().ToString('N'))
}
$root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Directory)
# Never populate or remove an existing directory, including a real station.
New-Item -ItemType Directory -Path $root | Out-Null
$station = Join-Path $root 'station'

function Invoke-TaskBatonCli([string[]]$Arguments, [int]$ExpectedExit = 0) {
    $output = & $program @prefix --home $station @Arguments
    $code = $LASTEXITCODE
    if ($code -ne $ExpectedExit) { throw "Unexpected exit $code from $Arguments`n$output" }
    $response = $output | ConvertFrom-Json
    if ($response.ok -ne $true) { throw "CLI operation failed: $output" }
    return $response
}

function Show-Checkpoint([string]$Message, [string]$Expected) {
    $status = Invoke-TaskBatonCli @('task', 'status', '--task', $task.task_id)
    if ($status.state -ne $Expected) { throw "Expected $Expected after '$Message', got $($status.state)" }
    Write-Host ('{0,-39} {1}' -f $Message, $status.state)
    if ($Step) { [void](Read-Host 'Press Enter to continue') }
}

Write-Host 'TaskBaton   |   Writer -> Reviewer   |   Local fixtures, no model calls'
$null = Invoke-TaskBatonCli @('init')
foreach ($agent in 'writer','reviewer') {
    $config = Join-Path $root "$agent.json"
    Set-Content -LiteralPath $config -Value '{}' -Encoding utf8
    $null = Invoke-TaskBatonCli @('agent', 'register', '--id', $agent, '--config-path', $config)
    $null = Invoke-TaskBatonCli @('agent', 'validate', '--id', $agent)
}
$request = Join-Path $root 'request.md'
Set-Content -LiteralPath $request -Value '# Check the release notes
Confirm the quick start includes a test command.' -Encoding utf8
$dispatch = Invoke-TaskBatonCli @('task','dispatch','--from','writer','--to','reviewer',
    '--request',$request,'--mode','manual','--idempotency-key','release-check') 4
$task = $dispatch.data.task
$identity = @('--task',$task.task_id,'--attempt',$task.attempt_id,'--sender','reviewer')
Show-Checkpoint '1. Writer requests a review' 'awaiting_manual'
$null = Invoke-TaskBatonCli (@('task','start') + $identity + @('--idempotency-key','started'))
Show-Checkpoint '2. Reviewer starts work' 'running'
Set-Content -LiteralPath $task.result_path -Value 'Quick start includes dotnet test. Ready to publish.' -Encoding utf8
Show-Checkpoint '3. Result file appears' 'running'
$receipt = @('task','complete') + $identity + @('--idempotency-key','review-done',
    '--status','succeeded','--result',$task.result_path)
$null = Invoke-TaskBatonCli $receipt
Show-Checkpoint '4. Reviewer submits a receipt' 'succeeded'
$null = Invoke-TaskBatonCli $receipt
$audit = Invoke-TaskBatonCli @('audit','list','--task',$task.task_id)
$count = @($audit.data | Where-Object event -eq 'task.completed').Count
if ($count -ne 1) { throw "Expected one completion after replay, found $count" }
Write-Host '5. Same receipt sent twice             1 completion'
Write-Host "Inspect the local station at $station"

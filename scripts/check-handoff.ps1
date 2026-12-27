#requires -Version 7.0
# The composite action builds its own pinned checkout, never the caller's project.
param([Parameter(Mandatory)][string]$Handoff, [string]$Receipt)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$arguments = @('handoff','verify','--json','--file',[IO.Path]::GetFullPath($Handoff, $PWD.Path))
if ($Receipt) { $arguments += @('--receipt',[IO.Path]::GetFullPath($Receipt, $PWD.Path)) }
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    dotnet build src/TaskBaton.Cli/TaskBaton.Cli.csproj -c Release -p:RestoreLockedMode=true --verbosity quiet
    if ($LASTEXITCODE -ne 0) { throw 'Could not build the TaskBaton CLI.' }
    $json = & dotnet src/TaskBaton.Cli/bin/Release/net10.0/taskbaton.dll @arguments
    $code = $LASTEXITCODE
    $result = $json | ConvertFrom-Json
    # The JSON response contains the complete work order. Keep it and any supplied text out of logs.
    foreach ($item in $result.diagnostics) {
        $diagnostic = $item.code -creplace '[^A-Za-z0-9_.-]', '_'
        $field = $item.field -creplace '[^A-Za-z0-9_.-]', '_'
        Write-Host "TaskBaton | $diagnostic | $field"
    }
    if ($code -eq 0 -and $result.ok -eq $true) {
        Write-Host $(if ($Receipt) { 'Valid handoff and matching receipt.' } else { 'Valid handoff. No receipt requested.' })
    } elseif ($code -eq 0) {
        throw 'The verifier returned an inconsistent response.'
    } else {
        Write-Host "Handoff check failed (exit $code). Run handoff verify locally for full diagnostics."
    }
    exit $code
} finally {
    Pop-Location
}

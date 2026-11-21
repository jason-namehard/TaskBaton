# Optional Authenticode signing for published output. Added 2026-11-21 (ZCode) as
# anti-SmartScreen/AV-false-positive hardening: unsigned exes from an unknown publisher
# are frequently blocked on machines that have never seen them before.
#
# Opt-in environment variables:
#   TASKBATON_SIGN_PFX            path to the .pfx certificate (required to opt in)
#   TASKBATON_SIGN_PFX_PASSWORD   pfx password, only for protected certificates
#   TASKBATON_SIGN_TIMESTAMP      RFC 3161 timestamp server (default: digicert)
# Without TASKBATON_SIGN_PFX the script reports and exits 0 so local builds stay unaffected.
param([Parameter(Mandatory = $true)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$target = [IO.Path]::GetFullPath($OutputDirectory)
if (-not (Test-Path -LiteralPath $target)) { throw "Output directory not found: $target" }
if (-not $env:TASKBATON_SIGN_PFX) {
    Write-Output 'Signing skipped: TASKBATON_SIGN_PFX is not set; output stays unsigned.'
    exit 0
}
if (-not (Test-Path -LiteralPath $env:TASKBATON_SIGN_PFX)) { throw "Signing certificate not found: $($env:TASKBATON_SIGN_PFX)" }
$signtool = (Get-Command 'signtool.exe' -ErrorAction SilentlyContinue).Source
if (-not $signtool) {
    $sdk = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin' -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'x64\signtool.exe' } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
    if ($sdk) { $signtool = $sdk }
}
if (-not $signtool) { throw 'signtool.exe not found; install the Windows SDK or add it to PATH' }
$timestamp = if ($env:TASKBATON_SIGN_TIMESTAMP) { $env:TASKBATON_SIGN_TIMESTAMP } else { 'http://timestamp.digicert.com' }
$exes = @(Get-ChildItem -LiteralPath $target -Recurse -Filter *.exe)
foreach ($exe in $exes) {
    $signArgs = @('sign', '/fd', 'SHA256', '/td', 'SHA256', '/tr', $timestamp, '/f', $env:TASKBATON_SIGN_PFX)
    if ($env:TASKBATON_SIGN_PFX_PASSWORD) { $signArgs += @('/p', $env:TASKBATON_SIGN_PFX_PASSWORD) }
    $signArgs += $exe.FullName
    & $signtool @signArgs
    if ($LASTEXITCODE -ne 0) { throw "signtool failed for $($exe.FullName)" }
}
Write-Output ("Signed {0} executable(s) under {1}" -f $exes.Count, $target)

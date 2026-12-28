# Check an agent handoff in a pull request

A reviewer can return a perfectly valid JSON receipt for **yesterday's attempt**. TaskBaton checks the receipt against the current work order before you rely on it. The check runs on the GitHub runner, with no model account, relay database or desktop app.

## Run it in a repository

Copy [the example folder](../protocol/examples/minimal) into your checkout as `review/`. Commit only synthetic or deliberately public content. Add this workflow as `.github/workflows/handoff.yml`.

```yaml
name: Check handoff
on: [pull_request]
permissions:
  contents: read
jobs:
  handoff:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: jason-namehard/TaskBaton@v0.6.1-preview.1
        with:
          handoff: review/HANDOFF.md
          receipt: review/receipt.json
```

The action installs the .NET 10 SDK and builds the verifier from the referenced TaskBaton revision with locked dependencies. It uses PowerShell 7 on Windows or Linux. Pin the action to a reviewed commit for reproducible builds. The workflow needs network access to restore dependencies. It never runs commands listed in the handoff or receipt.

Leave out `receipt` to check a work order before assigning it. Providing a path makes the receipt mandatory. The action reports a diagnostic code and field without printing the work order, model output or full diagnostic message. It sets the step output `exit-code` and fails on any nonzero verifier exit.

| Code | Meaning | Example |
| --- | --- | --- |
| 0 | Valid document or matching pair | The example as shipped |
| 2 | Input or format error | The receipt path is missing on disk |
| 3 | Schema or semantic error | Missing required Markdown section |
| 5 | Identity or state conflict | The receipt names another attempt |

A valid `working` or `failed` receipt can pass. The check verifies the [handoff/1 contract](../protocol/HANDOFF.md). It cannot establish that the work succeeded, that a sender is authentic, or that the tests described in a receipt ran. Keep your own build and review checks.

## Compare five receipts for one task

Suppose a reviewer times out, you retry, and the first reply arrives late. Both attempts share a task ID. Which reply belongs to the current work order?

| Report | Exit | Explanation |
| --- | --- | --- |
| Original `done` sample | 0 | The receipt matches the work order. |
| `done` with a different, valid attempt ID | 5 | `receipt.id_mismatch` identifies `attempt_id`. |
| `working` for the current attempt | 0 | Progress is a valid report. The reviewer still has work to do. |
| `failed` with an error code and message | 0 | The failure is reported correctly. The task still failed. |
| `failed` without an error object | 3 | The report omits required failure details. |

### Reproduce a stale receipt locally

From a TaskBaton checkout with .NET 10 and PowerShell 7, run the same script the action calls.

```powershell
$example = './protocol/examples/minimal'
./scripts/check-handoff.ps1 -Handoff "$example/HANDOFF.md" -Receipt "$example/receipt.json"
# Expected exit 0

$old = Get-Content "$example/receipt.json" -Raw | ConvertFrom-Json
$old.attempt_id = [guid]::NewGuid().ToString()
New-Item -ItemType Directory artifacts -Force | Out-Null
$old | ConvertTo-Json -Depth 10 | Set-Content ./artifacts/old-receipt.json
./scripts/check-handoff.ps1 -Handoff "$example/HANDOFF.md" -Receipt ./artifacts/old-receipt.json
$LASTEXITCODE  # 5, receipt.id_mismatch on attempt_id
```

### Report progress and failure

Keep the same work order. Start again from the original receipt so the attempt ID matches. Each run creates a new folder under `artifacts/`.

```powershell
$example = './protocol/examples/minimal'
$folder = New-Item -ItemType Directory -Path "./artifacts/reports-$([guid]::NewGuid())"
$report = Get-Content "$example/receipt.json" -Raw | ConvertFrom-Json -AsHashtable
foreach ($field in 'outcome', 'needs_reply', 'result', 'verification') {
    $report.Remove($field)
}
foreach ($case in 'working', 'failed', 'missing-error') {
    $report.status = if ($case -eq 'working') { 'working' } else { 'failed' }
    if ($case -eq 'failed') {
        $report.error = @{ code = 'build_failed'; message = 'The test build failed.' }
    } else {
        $report.Remove('error')
    }
    $path = Join-Path $folder.FullName "$case.json"
    $report | ConvertTo-Json -Depth 10 | Set-Content $path
    ./scripts/check-handoff.ps1 -Handoff "$example/HANDOFF.md" -Receipt $path
    "$case exited with $LASTEXITCODE"  # 0, 0, 3
}
```

The final example deliberately fails validation. Keep these experiments local. In CI, passing a receipt check alone is insufficient to authorize a merge.

For detailed diagnostics on files you control, use the CLI locally.

```sh
dotnet run --project src/TaskBaton.Cli -- handoff verify --file protocol/examples/minimal/HANDOFF.md --receipt protocol/examples/minimal/receipt.json
```

The working example is also exercised in [TaskBaton CI](../.github/workflows/ci.yml). The action is a consumer of the portable draft. The desktop's local task ledger and its manual transfer receipts have a [separate contract](PROTOCOL.md).

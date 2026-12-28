# TaskBaton

**English** · [简体中文](README.zh.md) · [Downloads](https://github.com/jason-namehard/TaskBaton/releases) · [GitHub Action](docs/GITHUB_ACTION.md) · [Give feedback](https://github.com/jason-namehard/TaskBaton/issues/new?template=trial_feedback.yml)

[![CI](https://github.com/jason-namehard/TaskBaton/actions/workflows/ci.yml/badge.svg)](https://github.com/jason-namehard/TaskBaton/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jason-namehard/TaskBaton?include_prereleases&label=latest)](https://github.com/jason-namehard/TaskBaton/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT.svg)](LICENSE)

**Hand work from one coding agent to another and see what came back.** TaskBaton keeps a local record of the request, the exact conversations involved and the receipt for each attempt. You choose the agents and who gets the final say.

Suppose a writer hands release notes to a reviewer. A result file appears while the reviewer is still working. Should the next agent start? TaskBaton waits for the reviewer’s completion receipt. Replaying that receipt records a single completion. An old attempt cannot complete the new one.

[![A local review stays running after a file is written. Replaying its completion receipt counts once.](docs/media/preview-en.gif)](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-en.mp4)

[Watch 33 seconds with captions](https://youtu.be/YdLOGrwssQg) · [Download the MP4](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-en.mp4) · [Static screenshot](docs/images/ui-tasks.png) · [Run the example](scripts/try-handoff.ps1)

## Try it without a model account

| Goal | Start here |
| --- | --- |
| Open the Windows desktop | [Download the self-contained x64 preview ZIP](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-v0.6.1-preview.1-portable-win-x64.zip). Extract into a new writable folder and double-click `TryDemo.cmd`. |
| Run the CLI or stdio MCP server on Windows or Linux | [Download the CLI + MCP ZIP](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/TaskBaton-v0.6.1-preview.1-cli-mcp.zip). Install the [.NET 10 runtime](https://dotnet.microsoft.com/download/dotnet/10.0), extract, then run `dotnet taskbaton.dll --help`. |
| Keep using the stable Windows installer | [0.6.0 installer and release notes](https://github.com/jason-namehard/TaskBaton/releases/tag/v0.6.0). The preview is a separate download. |
| Validate a handoff in a pull request | [Use the read-only GitHub Action](docs/GITHUB_ACTION.md) or try the [sample files](protocol/examples/minimal). |

**Watch the receipt change the state.** From the extracted ZIP, run `pwsh ./try-handoff.ps1 -Step` in PowerShell 7. From a source checkout, use the .NET 10 SDK and run the following.

```powershell
git clone https://github.com/jason-namehard/TaskBaton.git
cd TaskBaton
pwsh ./scripts/try-handoff.ps1 -Step
```

```text
1. Writer requests a review             awaiting_manual
2. Reviewer starts work                 running
3. Result file appears                  running
4. Reviewer submits a receipt           succeeded
5. Same receipt sent twice              1 completion
```

The [walkthrough](scripts/try-handoff.ps1) invokes the real CLI using two local test roles. It checks the SQLite ledger at each step and prints the new station path under `artifacts/handoffs/`. Omit `-Step` for an unattended run. The desktop demo uses preset examples in a separate directory. Neither exercise calls a model or verifies a live agent.

**Portable data.** Run `TaskBaton.exe` for your own tasks. Keep the marker file and the whole folder together. Your ledger defaults to `data/`, with separate samples in `demos/`. Explicit `--home`, `TASKBATON_HOME` and legacy `RELAY_HOME` override the default in that order. Back up before moving, check absolute paths afterwards and never share a used data folder. The preview is unsigned. [Portable guide](docs/PORTABLE.md) · [Checksums](https://github.com/jason-namehard/TaskBaton/releases/download/v0.6.1-preview.1/SHA256SUMS)

## Use it with your agents

1. **Register the two agents.** Give each a name. For a manual handoff you can use an existing file and copy prompts between hosts. For automatic delivery, inspect a calling recipe and verify the required capability.
2. **Pick the route.** Send directly, have the sender work first, or choose a fixed cycle such as develop → test → revise. The last example has two handoffs. A revision without another test is labelled accordingly.
3. **Set a review budget.** In goal check or development and review, select a reviewer and write the criteria. The reviewer gets a dedicated conversation even when they are also the sender. If the last allowed review requests changes, the task pauses. Add reviews explicitly to continue. Zero means unlimited.
4. **Follow the task.** Search by title, agent, task ID or conversation ID. The board shows who is working, what came back and which step needs attention. Open the original with metadata when troubleshooting. A manual decision to mark a task complete is recorded separately.

<details>
<summary>Task board, agents, connection map and settings</summary>

![Release notes review, a second task in progress and a third awaiting delivery. Local test agents.](docs/images/ui-tasks.png)

![Agent registration and bridge actions](docs/images/ui-agents.png)

The connection map is read-only. A direction means the receiving agent has a recorded calling method. Verification and the task's automatic delivery setting decide whether TaskBaton can send unattended.

![Read-only graph showing three manual agents](docs/images/ui-connections.png)

Pick a theme, language, notification settings, retention period and timeouts. The desktop supports English, Simplified and Traditional Chinese, Japanese, Korean and Spanish.

![TaskBaton settings](docs/images/ui-settings.png)
</details>

### Delivery and privacy

- **Manual** works with agents that can read the prompt and return the requested files. **Automatic** uses configured ACP or CLI bridges, or a running DSH desktop. A preset alone grants no capability. A probe makes a real call and may cost money. The agent must write its marker and you must confirm visibility, or the method must have already delivered a real handoff with a receipt.
- **Unknown delivery** pauses resending. Check the target conversation before allowing a retry. Resumption uses the exact binding. A missing session requires a new choice. In Zcode, an indexed conversation can still be absent from the sidebar. Run `taskbaton cli-recipe doctor --agent <id>` and `taskbaton session query --agent <id> --refresh` to recheck without a paid probe.
- **Local storage** means there is no TaskBaton cloud account. Connected agents still use their own permissions, providers and billing. Prompts and files sent to a host are subject to that host's data practices. Only deploy the optional instruction rule after reviewing it.
- **Runtime** is Windows x64 for the desktop. Monitoring continues while it runs, including in the tray. Once all processes exit there is no background service. Reopen or run `taskbaton recover` to process pending work. Cancellation stops tracking and further delivery, but cannot stop work already running in a host.

## Integrate with a repository

The MIT-licensed [handoff/1 draft](protocol/HANDOFF.md) pairs a Markdown work order with a JSON receipt. It includes [schemas](protocol/schemas), [conformance cases](protocol/conformance) and a [verifier](src/TaskBaton.Protocol). Verify the sample from the repository root with the .NET 10 SDK.

```sh
dotnet run --project src/TaskBaton.Cli -- handoff verify --file protocol/examples/minimal/HANDOFF.md --receipt protocol/examples/minimal/receipt.json
```

Or add this step after checkout in GitHub Actions, pointing it at files in your repository.

```yaml
- uses: jason-namehard/TaskBaton@v0.6.1-preview.1
  with:
    handoff: review/HANDOFF.md
    receipt: review/receipt.json
```

A passing check means the documents match the contract. A valid failure report can pass too. [Compare five receipts for one task](docs/GITHUB_ACTION.md#compare-five-receipts-for-one-task) · [Local ledger and CLI contract](docs/PROTOCOL.md)

For **stdio MCP**, start one server per registered agent. From the CLI + MCP ZIP use `dotnet mcp/taskbaton-mcp.dll --home <station> --agent <id>`. The portable Windows build also has `mcp\taskbaton-mcp.exe`. The server fixes the caller at startup and exposes dispatch, acknowledge, start, complete, fail, status and prompt tools. The `relay_task_*` and `relay_prompt_show` names remain compatible with Agent Relay.

## Build and contribute

```powershell
dotnet restore --locked-mode
dotnet test --configuration Release --no-restore
```

On Windows, `pwsh ./scripts/test-desktop.ps1` runs the separate WPF interaction suite. [Contributing](CONTRIBUTING.md) covers packaging and test isolation. [CI](.github/workflows/ci.yml) checks the CLI and protocol on Windows and Linux. Simulated hosts do not establish live compatibility. Reports about real host versions and session visibility are useful.

[Share what you tried](https://github.com/jason-namehard/TaskBaton/issues/new?template=trial_feedback.yml) or [report a bug](https://github.com/jason-namehard/TaskBaton/issues/new?template=bug_report.yml). Please remove private paths, conversations and credentials. If this helped your workflow, a star helps other maintainers find it.

[Getting started](docs/GETTING_STARTED.md) · [Sessions](docs/SESSIONS.md) · [Adapters](docs/ADAPTERS.md) · [Architecture](docs/ARCHITECTURE.md) · [Changelog](CHANGELOG.md) · [Release notes](docs/releases/v0.6.1-preview.1.md)

TaskBaton was previously called Agent Relay. Source code is [MIT](LICENSE). Binary distributions include components with [separate terms](DISTRIBUTION_TERMS.md) and [third-party notices](THIRD_PARTY_NOTICES.md).

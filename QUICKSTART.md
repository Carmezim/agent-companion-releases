# Agent Companion beta quick start

Agent Companion shows local Codex, Claude, Pi and Antigravity CLI sessions in one terminal panel.
It reads native harness data and makes no model requests. You do not need
agent-workflow, custom agent instructions, Python or a compiler.

## Upgrade from 0.4.0 or later

Run in your normal terminal:

```sh
agents --update
agents --version
```

For panels older than 0.9.0, close and reopen once to load the new version.
In 0.9.0 and later, `:reload` loads an installed update in the same pane.
You can also run `:update` inside the panel to install and reload in one step.
Your agents keep running; tracking settings and view preferences stay in place.

- Pi users: run `/reload` inside **each open Pi session** after updating.
- If tracking already works, keep your hook setup. If you never enabled it,
  or a harness is missing, follow the matching setup below.
- After updating, run `agents serve --stop`, then reload the panel with
  `:reload` or reopen it. This starts the updated monitor. Leaving an older
  monitor running can keep the panel on local checks and agent queries on the
  older readers.
- If you keep a monitor running without a panel, run `agents serve --background`
  after stopping the old one, from the same Rex shell you use for Companion.
  A monitor started with plain `agents serve` still stops with Ctrl+C in its
  own terminal.

The bottom-right panel version identifies the code it is running.
`agents --version` identifies the installed code; an already-open panel can
still be running the previous version.

## First installation

Requires an Apple Silicon Mac with macOS 13 or later. Install your harnesses
separately. Download and run the public installer:

```sh
curl -fsSL https://github.com/Carmezim/agent-companion-releases/releases/latest/download/install.sh -o /tmp/agent-companion-install.sh
bash /tmp/agent-companion-install.sh
```

If your shell cannot find `agents`, add `~/.local/bin` to your PATH.

## Enable tracking for your harnesses

For Codex and Claude:

```sh
terminal-workspace setup-hooks --apply
```

Restart and resume those sessions when convenient so they load the hooks.
Ordinary launches are supported; you do not need to start agents through
Companion. Claude's observer preserves an existing status line and stays silent
when there is no custom renderer.

For Pi:

```sh
terminal-workspace setup-pi --apply
```

Run `/reload` inside each open Pi session, or restart Pi. Pi supplies names,
model, reasoning, activity and failures. Pi 1.7+ also reports extension UI prompts
needing input; respond in Pi. Question content, panel answers and child agents
remain unavailable. Setup **without `--apply` only previews changes**.

For Antigravity CLI (`agy`):

```sh
terminal-workspace setup-antigravity --apply
```

Restart `agy` to load the observer. It supplies native session names, IDs, models,
activity, questions and tool-confirmation waits. Respond inside Antigravity.
Existing status-line output and disabled settings are preserved. See
[Antigravity support](https://github.com/Carmezim/agent-companion-releases#antigravity-cli)
for setup, removal and observation limits.

Native names take precedence. Unnamed sessions use their native ID when
available; Pi's `/name` command gives a session a name.

## Open the panel

```sh
agents --panel
```

For a floating view:

```sh
agents --floating
```

In Rex, the overlay follows tabs within its session. Click it to use its keys.
`F` docks the panel; pressing `F` again floats it. Docked or minimized panels
stay in their tab. Ghostty opens a separate floating window.

For Rex navigation, enable **Settings → Rex Server → Remote Control** in the
local Rex app. This lets Companion ask the app to display the selected terminal.
The panel reports refused requests and destinations it cannot verify.

- Arrows or `j/k` select a session; Enter opens a supported terminal.
- Tab switches Sessions and Details. Enter expands the item under the cursor.
- `1`–`4` filter All, Needs you, Working and To review. `:show-all` clears filters.
- `/` searches; `r` refreshes; `?` opens help.
- In Details, drag and release to copy, or use `v` / `V`, movement keys, then `y`.
- Click the footer message or run `:messages` to read and copy recent errors.
  Use `y` to copy the message history, or select a range first. Esc returns.
- `:q` closes only the panel. Your agents keep running.

Panel and floating modes need no tmux. The optional `agents --workspace` mode
requires tmux 3.6+ and keeps a list beside agent terminals.

### Review Flow wake requests

With Agent Companion 0.15.0 or later, start [the Flow watcher](https://github.com/Carmezim/agent-companion-releases#use-flow-to-follow-pull-requests). After its first successful pass, run `flow wakes send --panel` in a second terminal and review the saved pairings it shows. Ask the agent working on the PR to request wakes from its session. Flow can pair an uncontested request when it verifies that session is the only match for the open PR. For a decision, select the requesting session and use the actions under **Needs your input** in Details. **Review replacement** shows both destinations before you confirm a change. You can also answer in the sender terminal.

### Restore Companion after a Rex restart

This needs a Rex version that implements the program-resume protocol. Older
servers ignore the report and still support normal panel use. Companion reports
how to reopen its own panel. Rex requires a custom trust rule before it will use
that report; Companion does not change your Rex settings.
Add these rules to your Rex configuration if you want automatic restoration,
replacing the example with your installed TUI's absolute path:

```lua
local companion = "/Users/YOUR_USER/.local/share/agent-companion-current/bin/agent-companion-tui"
rex.set("resume.trust.companion-panel", { command = { companion } })
rex.set("resume.trust.companion-overlay", {
  command = { companion, "--restore-rex-overlay" },
})
```

The stable installation path follows updates. Development builds report their
own executable path instead. Workspace views and panels using a different HOME,
registry or harness-source override do not advertise restoration. `:q` and typed
Ctrl-C clear the report. Closing Rex preserves it; Rex makes the final restore
decision. See [Rex's resume rules](https://www.superlogical.com/rex/docs/customize/resume-rules)
for directory restrictions and troubleshooting.

## Follow pull requests with Flow

Companion includes Flow. Run `flow setup` to choose a repository, then `flow pr watch` to start the watcher. If the standalone installer already started a background watcher, use that one. In another terminal, run `flow pr list` and look for your PR.

To wake the agent working on that PR, start `flow wakes send` in the second terminal. Ask the agent to request its PR and approve the destination in the sender terminal. [Set up and verify your first wake](README.md#wake-an-agent-for-one-pull-request) · [Install Flow without Companion](README.md#install-flow-on-its-own)

On Flow 0.16.0 or later, run `flow update` for updates. Then restart the watcher and sender to load the new version.

On Flow 0.17.0 or later, add `--queue-entry` to the sender command if you want wakes when a paired PR enters the merge queue.

## Shared session monitoring

The **session monitor**, also called the collector, is a separate local Zig
process. It checks sessions once and shares observations with compatible panels
and agent queries. It does not run models or answer questions.

Opening a panel starts or reuses it automatically. It exits after one minute
without readers. No setup command is needed for this. Workspace mode keeps its
own checks.

To keep the monitor running for tools even after panels close:

```sh
agents serve --background
agents serve --status
```

You can close that terminal. Repeating the start command keeps the existing
monitor and makes an automatic monitor persistent when the configuration matches.
It does not start at login or restart after a reboot.

```sh
agents serve --stop
```

Stopping it leaves agents running; panels resume their own checks. Plain
`agents serve` remains available in the foreground, stopped with Ctrl+C.
An open panel does not restart a stopped monitor. Reopening the panel tries
startup again. If startup fails, the panel keeps checking sessions directly.
The monitor and panels must use the same home, `PATH`, harness settings and
registry. Start a persistent monitor from the same shell you use for the panel;
an agent's command environment may have a different `PATH`.
The panel header shows **SHARED MONITOR** or **LOCAL CHECKS**. If it shows
**LOCAL · SETTINGS DIFFER**, `:messages` explains the mismatch. A running
`agents serve --status` alone does not establish that a panel can share its data.
If you override `TERMINAL_WORKSPACE_STATE`, use the same value for both.

Agent-facing reads are optional too:

```sh
agents sessions --json
agents wait attention --timeout 1m --json
agents socket
```

These read observations; they do not send answers or control agents.
`agents sessions --help` explains the agent workflow with a diagram, the JSON
fields, exit codes, and how to avoid repeated alerts for already-seen requests.
Sandboxed agents may need permission for the exact path printed by
`agents socket`. Companion does not change harness sandbox permissions.
You do not need that permission setup just to use the panel.

## Optional: PR checks and Claude answers

In the panel, `:prs on` enables PR checks through your existing GitHub CLI login.
`:prs refresh 15s` sets the interval; `r` also refreshes PRs.
`:pr URL` links one explicitly; `:prs off` disables checks.
Merged PRs stop automatic rechecking.

For future Claude questions to appear as answerable panel dialogs:

```sh
terminal-workspace setup-hooks --claude-questions panel --apply
```

Restart or resume Claude with a panel open. The panel collects choices or written
answers one question at a time, then shows the full batch before submission.
Existing dialogs and permission approvals stay in
Claude. To restore native answering:

```sh
terminal-workspace setup-hooks --claude-questions native --apply
```

Codex panel answers need a registered session, a verified native connection and
an active supported question. The panel explains when you must answer in Codex
instead. Once the originating turn has ended, open Codex to send a follow-up.
Pi questions use Pi. Dismissing attention never answers a question or grants permission.

## If something is missing

Press `r`, then `:show-all` to clear filters. Check the setup above and reload
or resume the affected harness. A terminal title can label a row without proving
which native conversation it controls; some rows cannot offer answers or PR association.

Send a screenshot and these outputs with your terminal app/version, harness
version, and what you expected to see:

```sh
agents --version
agents --doctor
agents serve --status
agents --diagnostics > agent-companion-report.json
```

The report contains timings, error codes, process IDs and counts. It excludes
session names, paths, prompts and answers. A stopped optional monitor does not
prevent the panel from working.

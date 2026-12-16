# Agent companion for Apple Silicon

For someone installing the public binary release without the source repository.

Keep local Codex, Claude, Pi and Antigravity CLI sessions visible in a terminal panel. The companion
is compiled Zig code; it makes no model requests and never switches providers.

## Install

Requires Apple Silicon and macOS 13 or later. Ghostty floating windows and
navigation require Ghostty with AppleScript support. Rex floating mode and
navigation require a local Rex API 12 server and its `rex` CLI on PATH.
Opening a Rex terminal also requires one connected local Rex app with
**Settings → Rex Server → Remote Control** enabled.
Install each agent separately using its own account and setup instructions.

Download and run the installer:

```sh
curl -fL https://github.com/Carmezim/agent-companion-releases/releases/latest/download/install.sh -o /tmp/agent-companion-install.sh
bash /tmp/agent-companion-install.sh
```

No compiler, Python, GitHub account or source repository access is required.
The installer checks the archive checksum and the runtime receipt. The
binaries are not Apple notarized.

If `agents` is not found, add its directory to your shell configuration:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

## Install Flow on its own

Flow watches your GitHub pull requests and can wake the local agent working on a PR when something needs attention. You can use it on an Apple Silicon Mac running macOS 13 or later, with or without Agent Companion.

### Set up Flow as an agent

Paste this into the agent session working on your PR. Include the PR URL if the agent doesn’t already know it.

```text
Set up Flow for my pull request by following this guide:
https://github.com/Carmezim/agent-companion-releases/blob/main/skills/flow/SKILL.md
Install Flow if needed, show me the PR it is tracking, and pair this session for wake notices. Tell me what to run in my terminal and what to approve if Flow asks. When the first notice arrives, run its supplied verification command in this session. If it succeeds, tell me the notice ID, the PR, the head commit and what changed.
```

To reuse the skill in future sessions, save [the Flow skill](https://raw.githubusercontent.com/Carmezim/agent-companion-releases/main/skills/flow/SKILL.md) as `~/.agents/skills/flow/SKILL.md` for Codex or `~/.claude/skills/flow/SKILL.md` for Claude Code. Create the directory first, then start a new session.

### Install from your terminal

If you use Agent Companion, Flow is included. Run `flow --version`. For wakes you need 0.13.0 or later. Run `agents --update` to update an older copy. If another program owns the name `flow`, use the path the Companion installer printed.

For a standalone install, check `gh auth status` first. The signed-in account needs read access to the repository. If needed, [install GitHub CLI](https://cli.github.com/) and run `gh auth login`. Then paste this block into bash or zsh:

```sh
repo=Carmezim/agent-companion-releases
url="https://raw.githubusercontent.com/$repo/main/install-flow.sh"
(set -o pipefail; curl -fsSL "$url" | /bin/bash)
```

The installer verifies the download and opens setup. If it offers to update your zsh path, the change takes effect in new login shells. To use Flow in the current shell, run `export PATH="$HOME/.local/bin:$PATH"`, then `flow --version`.

## Use Flow to follow pull requests

1. In setup, paste a repository URL. Press Enter after the last repository. Accept the suggested PR author and 15-second refresh interval, or choose **2** to change them. Enter **y** to save. You can reopen setup with `flow setup`.
2. Start one watcher. Accept the installer’s offer to start it in the background, or run `flow pr watch` in a terminal and leave it open.
3. In another terminal, run `flow pr list`. Your open PR should appear after the watcher’s first successful pass. If it’s missing, check the configured repository and author with `flow setup`. To track a different set while keeping your existing PR history, use a separate config and state directory as described in the [Flow skill](https://github.com/Carmezim/agent-companion-releases/blob/main/skills/flow/SKILL.md#install-and-configure).

If the installer started a background watcher, use `screen -r flow-pr` to see it. Press Ctrl+A, then D to leave it running, or Ctrl+C to stop it. Start it again after your next macOS login.

### Wake an agent for one pull request

Keep the watcher running. It reads GitHub. A second process, the sender, delivers notices to the agent you pair with each PR.

1. **In a second terminal**, run `flow wakes send --panel` if you use Agent Companion 0.15.0 or later. Run `flow wakes send` for terminal-only decisions. Start the sender after the watcher’s first successful pass. If it lists saved pairings, review every PR and session before entering **y**. If one is wrong, press Enter to exit. Run `flow wakes show`, accept the list for preview, enter `revoke OWNER/REPO#NUMBER` for the unwanted pairing, then `quit`. Restart the sender.
2. **In the agent session**, ask the agent to request the PR it is working on. For example, `flow wakes request 'octocat/hello-world#42'`. Claude Code needs a reachable session inbox. Codex needs a shared app server that knows the session. For Pi, run `flow setup pi` in your terminal, then `/reload` and `/flow-wakes` in Pi. Antigravity has no wake receiver.
3. **Review any pending request.** In panel mode, Flow can pair an uncontested request when it verifies the requesting session is the only match for the open PR. For a decision, select the session, then find the request under **Needs your input** in Details. Use the actions shown on the request. **Review replacement** shows both destinations before you confirm. If that session has left the list, expand **Flow requests outside the session list** in Details. To answer in the sender, check the destination and enter **y** to grant or **n** to deny. **Assigned** in the sender means Flow paired the session and took the PR’s current state as its starting point.
4. **When a new change needs attention**, such as a newly failed check, Flow sends a notice. On 0.15.0 and later, Codex and Pi can queue it during a running turn and handle it after the turn finishes. Claude Code uses its idle inbox route. The agent runs the supplied `flow notice verify NOTICE-ID` command in that same session. A successful result names the PR, head commit and change the agent can act on.

With Flow 0.17.0 or later, add `--queue-entry` to `flow wakes send` to notify the paired agent when the PR enters the merge queue. Add it to `flow wakes show` to preview, or combine it with `--panel` or `--auto-assign`. A PR already queued at the pairing's baseline stays quiet. A move within the queue keeps the same entry.

To stop notices for one PR, enter `revoke OWNER/REPO#NUMBER` in the sender. To stop the sender, enter `quit`. The watcher keeps running.

From Flow 0.16.0 onward, run `flow update` to install the latest release. If Companion installed Flow, the command updates both together. To upgrade from an earlier version, rerun the standalone installer or use `agents --update` for the Companion copy.

Restart the watcher and sender afterward. Your repositories, PR history and saved pairings carry over. Use `:reload` to load the updated Companion panel in an open pane. If you receive wakes in Pi, rerun `flow setup pi`, then `/reload` and `/flow-wakes` in Pi to load the updated wake receiver.

## Open a view

| Command | Behavior |
| --- | --- |
| `agents --panel` | Run inside the current terminal pane or tab. |
| `agents --floating` | Open a Rex overlay that follows tabs, or a separate floating Ghostty window. |
| `agents --workspace` | Keep the session list beside interactive agent terminals. |
| `agents -h` | Show command instructions. |
| `agents -v` / `agents --version` | Show the installed version and build information. |

In Rex, use either view for read-only Codex activity after enabling the
native hooks below, or Pi activity after enabling its adapter. Enter or a
session-card click opens a verified local Codex terminal. Pi entries must be
opened in their original pane. Answers and last-run timing remain unavailable
for these observations.
The floating panel follows tabs within its Rex session without changing their
focus. Click it to use its keys. `F` docks only the panel beside a tiled pane;
`F` again floats it. Docked and minimized panels stay in their tab. Closing the
current tab also closes the panel; `:q` closes only the view. If following stops,
the view stays readable with a warning. Close it before reopening.

Panel and floating modes do not require tmux. Workspace mode requires
tmux 3.6 or later, installed locally:

```sh
brew install tmux
agents --workspace
```

In the workspace's left pane, type `:new codex` or `:new claude`, then Enter.
Use `:new --name 'Fix login' --cwd ~/src/app codex` to name it and choose a directory.
Provider arguments follow the provider name and remain literal. Enter or a click
opens the selected agent on the right. Click the list to return; merely moving
the highlight sends no input and changes no desktop focus.

The workspace owns a separate tmux server. Closing its views leaves agents
running; reopening reconnects. Existing sessions in ordinary tabs stay there.
Existing personal tmux configuration and servers remain separate.

## Track native sessions

Preview the native hook changes, then apply them:

```sh
terminal-workspace setup-hooks
terminal-workspace setup-hooks --apply
```

If the registered installation path changed, setup migrates its companion hooks
and existing status-line wrapper. Unrelated hooks and rendered output are preserved.
After a partial setup failure, rerun the same command to finish the migration.

Setup enables the Claude session observer by default so ordinary `claude`
launches register. It preserves your status line's output or runs silently when
you have no custom renderer, refreshing every five seconds to recover a missed
startup observation. Existing renderers keep their refresh settings.
Upgrades from 0.4.0 retain working hook settings. Rerun
`terminal-workspace setup-hooks --apply` only to enable missing tracking or
change its options.

Start or resume native clients after setup so they load the hooks. Allow macOS
Automation access to Ghostty when prompted; later opens reuse that grant.

For supported root Codex async questions in a registered session connected to a
verified shared server, Enter on **Answer** opens the choices. Each choice
advances through the batch; **Submit answers** sends them after a complete review.
A single question shows the chosen or written answer before Enter sends it.
Unregistered sessions, embedded Codex sessions and questions whose originating
turn ended require answering in Codex.

Optional Claude panel answers use the native question hook. Enable them explicitly:

```sh
terminal-workspace setup-hooks --claude-questions panel --apply
```

Open a new or resumed Claude session and keep a compatible terminal panel open
before the next question. **Answer question batch** collects all answers before
you send them. For multiple selections, type comma-separated numbers or click
checkboxes; Space toggles the highlighted choice. Written answers are supported.
**Open in Claude**, Ctrl+O or `:open` returns unsent questions to Claude, even
from another compatible panel. Esc closes only the local draft. Closing the
hosting panel or an expired channel returns unsent questions to Claude's native dialog. Existing dialogs stay in Claude. To restore native
answering for future sessions, run:

```sh
terminal-workspace setup-hooks --claude-questions native --apply
```

Ordinary setup and updates preserve your choice. Permission and plan approvals
remain in the agent session. Pi panel answers are not supported. For sessions
with a supported terminal connection, `:open` returns to the agent for other
requests. If opening is unavailable, switch to the original terminal yourself.
Acknowledging panel attention does not answer a question or grant permission.

## Pi trial

Pi 1.2.0, 1.3.0 and 1.5.0 are also supported for names, model/effort, activity and
errors. Install Pi separately, run `terminal-workspace setup-pi --apply`, then
restart Pi or use `/reload`. Use ordinary `pi` sessions with panel/floating mode,
or `:new pi` in workspace mode. Pi 1.7+ adds extension UI prompt observations;
question content, panel answers and child tracking remain unavailable.

## Antigravity CLI

Install Google's Antigravity CLI (`agy`) separately, then enable its observer:

```sh
terminal-workspace setup-antigravity --apply
```

Restart open Antigravity terminals after setup. Companion observes native names,
IDs, model, effort, activity, questions and tool-confirmation waits. Answer and
approve in Antigravity. Existing hooks and custom status-line output are
preserved. Setup leaves an explicitly disabled status line disabled and explains
how to enable observation. Updates refresh this adapter only after opt-in.

Launch `agy` normally or use `:new agy` in workspace mode. Companion preserves
native arguments and does not select a model or permission mode. This adapter
does not collect transcripts, usage limits or child-agent identities, and it
does not measure run duration. Remove it with
`terminal-workspace setup-antigravity --remove --apply`, then restart `agy`.

The compact agent-facing session JSON keeps its existing provider values, so
Antigravity appears as `provider: "unknown"` there. Native session IDs, activity
and input observations remain available. The panel identifies it as Antigravity.

## Session names

Native names take precedence for Codex, Claude, Pi and Antigravity. Unnamed sessions show an
abbreviated native session ID in the list and the full ID in Details. Pi's `/name`
command assigns a name. In Rex, a Codex terminal without a verified conversation
can use its program-written terminal title as a display label. Details marks its
unverified identity; this label does not enable answers or PR association.
Other sessions without a native ID keep an unnamed label.

Supported Claude versions also supply native background sessions with verified
running processes. These appear with a **Background** label. Old saved jobs stay
out of the default panel. Enter shows a profile-scoped `claude attach` command
to run yourself; Companion never attaches automatically. Child details separate
**Assigned:** work from timestamped activity. An older report retains its age
and previous-turn label. Claude's own UI may show progress prose that its native
APIs do not expose.

Claude may keep its original terminal alive after sending work to the background.
The panel follows that native handoff link and shows the worker once. Genuine
forks remain separate. A frontend retained for a pending request or an unverified
handoff says **Backgrounded**, instead of animating an old working observation.

## Controls

The header counts **All**, **Needs you**, **Working** and **To review**. Click a
count or press `1`–`4` in Sessions to filter. `:show-all` clears search and status
filters. Click the unconfirmed-request count or press `5` to find the sessions with those requests.
Session rows keep provider, path and activity age together; full messages and
run duration are in Details. Pending input appears before long work messages.

Use `j/k` or arrows to select; Enter opens sessions with a supported terminal
connection. If opening is unavailable, switch to the original terminal yourself.
Tab or Shift+Tab switches
Sessions and Details; `h/j/k/l` or arrows move the Details cursor. `/` searches
sessions and `?` shows contextual help. `v` selects characters, `V` selects lines,
and `y` copies the highlighted range. Drag within Details and release to copy;
`:copy` copies the expanded Details document. In every terminal panel mode,
`:d` or `:remove` removes a session from the list; `:attach` / `:a` restores it.
In workspace, `:detach` disconnects its viewer; `:close`, then `:close!`, confirms
closing its selected agent terminal. Detached jobs may continue. Cmd+Option+Left/Right
focuses the panel/agent split. Workspace windows start with floating off.
`F` toggles floating for the containing Ghostty
window. `:q` closes the panel and leaves agents running.
Esc, then `:`, opens a visible command line. Enter runs it; Esc cancels it.
Plain `q` never closes the panel.

Click a footer message or type `:messages` to read recent panel errors. Select
text and press `y`, or press `y` without a selection to copy the displayed history.
Esc clears a selection, then returns to the panel.

The session list fills available space when you resize a pane or sessions close,
while preserving your selection. Discovery warnings clear when updates recover.

Claude's **Shell task open** means an unfinished shell task remains while the
model may be idle. The panel reuses successful Claude job lists for five seconds;
`r` requests a fresh read. Current process and session-manifest checks continue.
A finished turn awaiting review stays under **To review** even while its shell
task remains open. Pending input still takes priority.
The passive Codex backend status reader is disabled until exact terminal-to-thread
binding is available. Existing Codex hooks, journals and terminal observations continue.

Optional PR tracking starts off. Type `:prs on` to enable it with your existing
GitHub CLI login, or `:prs off` to stop it. Codex checkout branch/commit matches
and supported native Claude links appear in Details. Checkout matches describe
Git relationships, not which agent owns the work; multiple matches stay visible.
A third session-card line shows the linked PR's cached state and its number
when it fits, or counts by state for multiple PRs. Stale and unchecked states stay explicit.
Sessions without linked PRs keep two lines. Clicking the PR summary opens the
agent session; individual PR links remain in Details.
Use `:pr URL` to choose an explicit session link. `:prs refresh 15s` saves a check
interval; `r` requests fresh checks, including after authenticating `gh` again.
Confirmed merged PRs stop automatic status checks and do not become stale just
from age. `r` still rechecks them; automatic checks resume if a successful check
reports a different status.
Select a PR row in Details and press Enter to open Files changed in your browser.
`:pr open` also works when the session has one PR; with several, choose a row.
The selected caption is highlighted and the footer shows `Enter browse`.
Opening messages identify the PR and host; `:messages` keeps the full repository,
PR number and host for copying. Copy the PR URL from Session details.
Discovery uses the checkout recorded by the harness. If that directory is not a
Git checkout, use `:pr URL` to associate a PR explicitly. Git, missing CLI,
authentication, repository access and timeout failures have separate messages.
`GH_TOKEN` or `GITHUB_TOKEN` can override a stored `gh` login; Companion preserves
those choices and does not change credentials.

For child details, type `:children`, then Enter; select a child and press Enter
again. `:requests` opens the current session's or opened child's request list.
For sessions with a supported terminal connection, `:dismiss` in the request
list hides an obsolete request locally; `:dismissed`
shows dismissed requests and Enter restores one. No answer or approval is sent.
Esc returns. In the child list, `:d` hides a child and `:attach` restores one.
`:clear-history` hides ended child turns; later turns appear again. Provider
logs and running processes stay intact.

## Read session state from another agent

The shared session monitor is a separate Zig process that checks sessions once
for compatible panels and agent queries. A panel starts or reuses it
automatically. After one minute without readers, an automatic monitor exits.
For tools that need it after panels close, keep it running with:

```sh
agents serve --background
agents serve --status
```

You can close that terminal. It does not start at login or restart after a reboot.
Repeating the start command keeps the running monitor. When its configuration
matches, an automatic monitor becomes persistent without restarting.
`agents sessions --help`
explains the monitoring workflow, JSON fields, exit codes and repeated signals,
with a diagram of the data flow. Readers use:

```sh
agents sessions --json
agents sessions --cursor --json
agents wait attention --timeout 1m --json
agents wait changes --since TOKEN --timeout 1m --json
agents socket
```

`sessions` returns the most recently collected observation. `wait attention`
waits for a recorded question, permission request, native waiting state or
explicitly reported blocker. Ordinary output awaiting review does not match.
Exit codes are 0 for an observation or match, 2 for a wait timeout, 3 when the
collector or its data is unavailable, and 4 for invalid arguments or protocol.
Check coverage and original observation times: a recorded request may already
have been answered in its harness.

To react to changes, start with `sessions --cursor --json`, retain its cursor,
then pass it to `wait changes`. A changed result includes the current snapshot
and a replacement cursor. A timeout retains the cursor. A reset means the monitor
restarted: use the returned snapshot as a new baseline. Changes can be combined;
this interface does not replay every event. Use `agents wait changes --help` for the
response fields and error handling.

Weekly usage is a separate query and does not need a running monitor:

```sh
agents query usage
agents query usage --provider codex --refresh
agents query usage --help
```

Ordinary queries read local reports. Claude reports usage through its configured
status line; Codex's explicit refresh reads its native account limits and makes no
model request. Refresh attempts share a 60-second cooldown. Responses distinguish
an observation from unavailable or unsupported data and retain the provider's
reported percentage and reset time. These values are not shown in the panel.

The collector shares collection work across readers. It checks for registry
changes and periodically discovers native activity. Reads do not initiate
scans. Responses omit names, paths, messages and question text; session references
are opaque and do not grant control.

Open panels also reuse the monitor's observations when their registry and native
configuration match. Each panel keeps its own navigation checks, question actions
and PR refresh schedule. If the monitor stops or its view is unusable, the panel
collects directly. Pressing `r` still requests a fresh local observation.
The header shows **SHARED MONITOR** or **LOCAL CHECKS**. A configuration mismatch
shows **LOCAL · SETTINGS DIFFER**, with an explanation in `:messages`. Matching
includes the full `PATH`; start a persistent monitor from the same shell as
the panel. An agent harness may use a different command environment.

`agents serve --stop` stops a background monitor without stopping agents or panels.
Open panels respect the stop and collect directly; reopening a panel tries
startup again. Failed startup also keeps the direct path. Workspace views use
their own checks and do not start an unused shared monitor.
Plain `agents serve` still runs in the foreground and stops with Ctrl+C.
Restart the monitor and use `:reload` in open panels after updating to load the
installed code. Reopen panels older than 0.9.0.
Agent read commands never start a service automatically. Use the same registry scope
(`TERMINAL_WORKSPACE_STATE`, when overridden) for the collector and its readers.

Sandboxed readers need access to the exact path printed by `agents socket`.
For a single Codex sandbox invocation, substitute that path and an existing
permission profile:

```sh
codex sandbox -P PROFILE --allow-unix-socket /exact/read.sock -- agents sessions --json
```

Companion does not change harness permissions. Keep existing settings and
grant only that endpoint; do not enable unrestricted socket access.

On macOS, the Codex socket flag can permit binding as well as connecting. To
restrict who can supply monitor observations, every untrusted client's filesystem
profile must keep the socket directory read-only, including when it does not yet
exist. Protecting only the reader cannot stop another client from replacing the
endpoint. Preserve workspace writes and existing secret exclusions, and test each
effective profile before granting persistent access. Start the monitor from your
normal terminal or panel. Unsandboxed processes running as your user share access
to these files and sockets.

## Files and updates

- Launchers: `~/.local/bin/agents` and `~/.local/bin/terminal-workspace`.
- Active version: `~/.local/share/agent-companion-current`.
- Versioned binaries: `~/.local/share/agent-companion-releases/`.
- Local session state: `~/.local/state/terminal-workspace/`.
- Workspace socket: `workspace.sock` in that state directory.

Ended or superseded entries expire 24 hours after their last observation.
Companion removes them on the next tracked session start or event, including
from `agents --resume`. For older conversations, use your provider's session
picker. Provider conversation files stay intact.

Run `agents --update` to install the latest public release. It verifies that
release's installer and files before running it, preserves launchers, local state and the previous version directory,
and leaves running agents alone. Type `:reload` in an open panel to load it.
You can also type `:update` in the panel to install and reload in one step.
Both interactive update paths offer Flow setup once the installation finishes.
Press Enter to skip, or enter **y** to open setup in the same terminal.
The panel reopens after setup. If you press Ctrl+C during Flow setup, the update is already installed. Type `:reload` in the restored panel to open it. A 0.11.0 panel can report that the update did not finish in this case. Unattended updates finish without prompting.
Installer progress appears in the same pane; the panel returns with its selected
session, search and filters. Finish or cancel any answer draft first.
Panels older than 0.9.0 must be reopened once to gain these commands.
Other open panels and the shared monitor keep their current build.
Run `/reload` inside each open Pi session to load its refreshed adapter.
Versions before 0.3.2 can update by running the installer again.

If you have 0.3.38 through 0.3.40, run the public installer above to upgrade
directly. To keep using the older updater, first download the five v0.10.0
assets and run `agents --update --from-directory=/absolute/path/to/assets`.
Then run `agents --update` to install the latest release. For 0.3.37 and
earlier, rerun the public installer. [v0.10.0 downloads](https://github.com/Carmezim/agent-companion-releases/releases/tag/v0.10.0)

For a development build prepared on your own Mac, run `agents --update --local`.
This installs the latest prepared local package; it does not compile unfinished
source. Preparing a local build requires the private source checkout and its
developer tools, so beta testers normally use `agents --update`.

For a bug report, include what happened and the output of
`agents --diagnostics > agent-companion-report.json`. The file includes at most
128 recent action timings/error codes and 64 workspace observations (process IDs,
rendered row counts and errors), plus app version and platform. It excludes
session content and paths; nothing is uploaded automatically.

 No histories, credentials, private source or
test fixtures are included in public downloads. This repository distributes
binaries and user documentation; the implementation source is private.

The macOS 13 deployment target is compiled and inspected; older OS runtime
compatibility still needs testing on those OS versions.

---
name: flow
description: Set up Flow on an Apple Silicon Mac, read GitHub pull request status from its local watcher, pair the current agent session with a PR, and verify incoming wake notices.
---

# Flow

Use the repository and open PR assigned to this session. If the user wants only a status update, go straight to **Read the PR**.

## Install and configure

1. Check for Flow with `flow --version` and, if needed, `"$HOME/.local/bin/flow" --version`. If another program owns that name, use the path printed by the Companion installer. The standalone installer leaves a conflicting launcher in place. Use the verified Flow executable throughout, including for notice verification. Wakes require version 0.13.0 or later. For an older standalone copy, rerun the installer below. For an older Companion copy, have the user run `agents --update`.
2. On Apple Silicon with macOS 13 or later, run this block in bash or zsh if the user requested a standalone installation. It installs the public release and skips interactive setup.

```sh
repo=Carmezim/agent-companion-releases
url="https://raw.githubusercontent.com/$repo/main/install-flow.sh"
(set -o pipefail; curl -fsSL "$url" | /bin/bash -s -- --no-setup)
```

3. Verify the installed version. If the new launcher is outside PATH, use `"$HOME/.local/bin/flow"` in place of `flow` below. Check `gh auth status`. If the command is missing, direct the user to [GitHub CLI](https://cli.github.com/). If login is needed, ask them to sign in with an account that can read the repository.
4. Find the Flow config. Use `$FLOW_CONFIG` if set, otherwise `$XDG_CONFIG_HOME/flow/config.json` or `~/.config/flow/config.json`. Reuse a configuration that already covers the PR’s host, repository and author. For a first install, create the parent directory and use this shape, replacing the example repository. By default Flow watches open PRs by the signed-in user. For another author, set `github.author` to their GitHub login.

```json
{"github":{"repositories":["octocat/hello-world"]}}
```

A watcher binds its state directory to the configured repositories, author, host and login. If an existing configuration or state directory covers a different set, preserve it. Set up the new selection with a separate config file and an empty state directory. Use the same absolute `FLOW_CONFIG` and `FLOW_STATE_DIR` paths for the new watcher, sender and agent commands. Start Pi itself with both variables if it will receive wakes.

Ask the user to start `flow pr watch` in a terminal if this configuration has no watcher. After an upgrade, have the user stop and restart the watcher and sender so both run the installed version. Wait for the watcher’s first successful pass before starting the sender.

## Read the PR

Run `flow pr show 'octocat/hello-world#42' --json --wait 30` with the assigned PR. Use its full URL if supplied so Flow checks the host. Report the head commit and how old the observation is. If the PR is missing or stale, check the configured repository and author with the user and confirm the watcher has completed a pass.

## Receive wakes in this session

Use the sender already running for this state directory. If there is none, have the user start `flow wakes send` in a second terminal. For automatic pairing, check `flow help wakes` first. If it lists `--auto-assign` and the user wants Flow to accept requests from local agents, have them run `flow wakes send --auto-assign`. Flow resumes a saved destination when it still identifies the same GitHub PR. For an unassigned, open PR with fresh data and one requesting session, Flow applies the destination automatically. If sessions compete, the PR identity changes, or an old assignment has no saved PR ID, follow the instruction in the sender. A sender started without the option asks the user to confirm each destination.

Claude Code needs a reachable session inbox. Codex needs a shared app server that knows the current thread. Pi users run `flow setup pi` in their terminal, then `/reload` and `/flow-wakes` in Pi. Antigravity users can read the PR with `flow pr show`.

From the session working on the PR, run `flow wakes request 'octocat/hello-world#42'` with the actual PR. In manual mode, have the user check the PR and session ID in the sender before entering `y`. On startup, check every saved PR and session before approving the list. One `y` enables them all. `Assigned` or `Auto-assigned` means the session is paired. Existing failures form the baseline. A later qualifying change triggers a notice once the session is idle.

## Confirm a wake arrived

The sender prints `wake queued:` for Codex or `wake posted:` for Claude and Pi, followed by the PR, destination and notice ID. `wake deferred:` means delivery is delayed and may include a reason. A preview from `flow wakes show` says `would wake`.

Look for `[Flow]: Automated Notice` in Codex or Claude Code. Pi displays `[Flow] Automated PR notice.` In the receiving session, run the `flow notice verify NOTICE-ID` command from that message. When it exits 0, report the notice ID, PR, head commit and what changed. Then resume the work the user authorized. Pushing and merging still require their usual authorization. If verification fails, report the diagnostic and leave the PR alone. The user can stop notices for one PR by entering `revoke OWNER/REPO#NUMBER` in the sender.

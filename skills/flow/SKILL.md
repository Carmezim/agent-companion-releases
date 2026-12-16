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

1. Once the PR read is fresh and the PR is open, use the sender already running for this state directory. If there is none, ask the user to start `flow wakes send` in a second terminal, or `flow wakes send --panel` with Agent Companion 0.15.0 or later. If the user wants the terminal sender to reuse saved destinations and accept uncontested requests for open PRs automatically, check that `flow help wakes` lists `--auto-assign` before asking them to run `flow wakes send --auto-assign`. Use that mode only when the user trusts agents to name the PRs they work on. If the sender first lists saved pairings, have the user check every destination before accepting the list. Claude Code needs a reachable session inbox. Codex needs a shared app server that knows this session. Pi users run `flow setup pi` in their terminal, then `/reload` and `/flow-wakes` in Pi. Antigravity has no wake receiver.
2. From this agent session, run `flow wakes request 'octocat/hello-world#42'` with the actual PR. In panel mode, Flow can pair an uncontested request when it verifies this session is the only match for the open PR. For a request that needs a decision, give the user its PR and session. They can select that session in the panel and look under **Needs your input** in Details, or answer in the sender. Leave Flow’s manual prompts to the user. Never type into another agent’s pane. **Assigned** in the sender means the pairing succeeded. Existing failures form the baseline. A later qualifying change can wake the session. Flow 0.15.0 and later can queue a notice during a Codex or Pi turn for the harness to process afterward.
3. When a notice arrives, run the supplied `flow notice verify NOTICE-ID` command in this same session. The first time verification exits 0, tell the user the notice ID, PR, head commit and what changed. Use the verified PR, head and change to resume the work the user authorized. Pushing and merging still require their usual authorization. If verification fails, report the diagnostic and leave the PR alone.

To stop delivery for this PR, have the user enter `revoke OWNER/REPO#NUMBER` in the sender.

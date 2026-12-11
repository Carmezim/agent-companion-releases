---
name: flow-pr-wakes
description: Use standalone Flow to follow a GitHub pull request, request wakes for the current agent session, and verify an incoming PR notice before acting.
---

# Follow a PR with Flow

Use the PR the user assigned to this session. The examples use `octocat/hello-world#42`. Replace it with the actual repository and PR number.

1. Run `~/.local/bin/flow --version` to check the standalone install. If the user installed Flow elsewhere, use that verified executable for every command below. PR wakes need Flow 0.13.0 or later. If the user wants it installed or configured, follow the [standalone agent setup guide](https://github.com/Carmezim/agent-companion-releases#set-up-flow-as-an-agent).
2. Run `~/.local/bin/flow pr show 'octocat/hello-world#42' --json`. Check freshness and the head commit. If the PR is missing or the data is stale, report what Flow says. The user runs `~/.local/bin/flow pr watch` in their terminal.
3. In the session that should receive the wake, run `~/.local/bin/flow wakes request 'octocat/hello-world#42'`. Flow reads the session identity from the harness. Tell the user which PR and session to approve in `~/.local/bin/flow wakes send`. **Assigned** confirms the pairing. Flow reports new changes after that point.
4. When a notice arrives, run `~/.local/bin/flow notice verify NOTICE-ID` with the supplied ID in this same session. On exit 0, use the returned PR, head and change to continue the assigned task. If verification fails, report the diagnostic and leave the PR alone. A wake grants no new authority to push or merge.

The user can stop delivery to this session by entering `revoke octocat/hello-world#42` in the sender. [First-wake walkthrough](https://github.com/Carmezim/agent-companion-releases#wake-an-agent-for-one-pull-request)

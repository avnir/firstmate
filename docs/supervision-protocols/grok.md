Mode: Grok background-notify supervision.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. Source `__FM_X_MODE_ENV__` first when Relay is active.
3. First cycle: arm with Grok's tracked background tool, as its own call:

   `run_terminal_command` with `background: true` on:
   `[ -f __FM_X_MODE_ENV_SH__ ] && . __FM_X_MODE_ENV_SH__; exec __FM_GROK_ARM__`

4. Trust only the arm's one-line status: `watcher: started ...` or `watcher: attached ...` means a live cycle exists, so end the turn.
   `watcher: FAILED ...` means supervision is down: fix and re-arm.
5. Waiting is silent.
6. Never use shell `&`, a pipe, or another command bundled onto the arm.

Grok injects a synthetic user message with `synthetic_reason: task_completed` when the background arm completes.
When you see that background-task-completed reminder for the arm:
1. Run `bin/fm-wake-drain.sh` first, optionally reading the reason line with `get_command_or_subagent_output(<task_id>)`, and handle the wake.
2. Re-arm with the same background `__FM_GROK_ARM__` call if the home still needs supervision.
   Act only on real wake records, the drain's `OPEN DECISIONS` and `UNREAD STATUS` entries, or a real watcher reason line.

The project Stop hook (`bin/fm-turnend-guard-grok.sh`, [`turnend-guard.md`](../turnend-guard.md)) is a backstop, not the wake path; after any forced continuation, arm again as above.
Do not run the primary firstmate as a one-shot headless `grok -p` process.

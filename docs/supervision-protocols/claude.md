Mode: Claude Stop-hook-owned supervision.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. The Stop `asyncRewake` hook (`bin/fm-claude-stop-autoarm.sh`) owns watcher arm and re-arm, never you; an actionable close wakes you as a `Stop hook feedback` message.
3. On that wake, drain and handle it, and do not run `bin/fm-watch-arm.sh`; the next turn end re-arms.
   Act only on real wake records, the drain's `OPEN DECISIONS` and `UNREAD STATUS` entries, or a real watcher reason line, never on an attach-status line alone.
4. On the automatic-mechanism failure notice (`firstmate watcher auto-arm FAILED ...`), or if the hook does not claim the home, inspect its registration and the watcher startup path before ending blind, not a repeating manual-arm loop.
5. Waiting on the hook-owned cycle is silent.

[`watcher-continuity.md`](../watcher-continuity.md) and [`turnend-guard.md`](../turnend-guard.md#guard-predicates) own the arm, recovery, and backstop-guard internals.

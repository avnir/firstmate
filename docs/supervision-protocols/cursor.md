Mode: Cursor stop-hook-owned park.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. The `stop` hook (`bin/fm-turnend-guard-cursor.sh`) owns watcher arm and re-arm, never you: every turn end while supervision is needed parks on one home-scoped watcher cycle.
3. An actionable close wakes you as a follow-up turn carrying the `watcher` operational kind: drain and handle it, and do not run `bin/fm-watch-arm.sh`.
   Act only on real wake records, the drain's `OPEN DECISIONS` entries, or a real watcher reason line, never on an attach-status line alone.
4. On a `turn-end-guard` follow-up, the park could not establish a live cycle: inspect the watcher startup path rather than looping on manual arms.
5. Waiting on the hook-owned park is silent.

A Cursor primary must be launched with `--trust` for its project hooks to load.
[`turnend-guard.md`](../turnend-guard.md) and [`watcher-continuity.md`](../watcher-continuity.md) own the park, supersession, and recovery internals.

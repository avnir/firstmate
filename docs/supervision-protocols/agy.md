<!-- fm:supervision-protocol:v3 harness=agy -->
Mode: Antigravity Stop-hook-owned supervision.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. The Stop hook (`.agents/hooks.json` running `bin/fm-turnend-guard-agy.sh`) owns watcher arm and re-arm, never you: it parks on one home-scoped watcher cycle, or, with [the Antigravity async flag](../configuration.md#harness-restrictions-and-credentials), hands the cycle to `bin/fm-agy-rewake.sh`.
3. An actionable close wakes you as a follow-up turn carrying the `watcher` operational kind, or as a message starting `firstmate watcher wake`: drain and handle it, and do not run `bin/fm-watch-arm.sh`.
   Act only on real wake records, the drain's `OPEN DECISIONS` entries, or a real watcher reason line, never on an attach-status line alone.
4. On a `[supervision-park]` continuation, end the turn briefly so the next turn boundary parks again.
   On `FIRSTMATE SUPERVISION FOLLOW-UP CEILING REACHED`, drain and handle queued wakes yourself.
5. On a `[supervision-register]` notice, run exactly `bin/fm-agy-rewake.sh register`, reply with one short line, and end the turn.
6. On a `turn-end-guard` follow-up or message, supervision could not establish a live cycle: inspect the watcher startup path rather than looping on manual arms.
7. Waiting on hook-owned or background supervision is silent.

[`turnend-guard.md`](../turnend-guard.md) and [`watcher-continuity.md`](../watcher-continuity.md) own the park, rewaker, ceiling, supersession, and recovery internals.

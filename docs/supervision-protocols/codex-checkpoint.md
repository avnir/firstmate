Mode: Codex foreground checkpoint.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. Source `__FM_X_MODE_ENV__` first when Relay is active.
3. Run one foreground `bin/fm-watch-checkpoint.sh` per cycle (295 seconds by default); it runs scheduled checks and exits on actionable work.
   If you must act sooner, pass `--seconds` with the remaining whole seconds and shorten the tool wait to that deadline, or act now if already due.
   In code mode, start `functions.exec` with `// @exec: {"yield_time_ms": 300000}` and keep any running `exec_command` session inside that cell with empty `write_stdin` calls using `yield_time_ms: 300000` until it exits.
   If Codex yields a running cell, use `functions.wait` on the same cell with `yield_time_ms: 300000`.
   Without code mode, use the same empty `write_stdin` wait on the original session.
   A still-running result is not a wake or a reason to poll more often, drain, or restart the watcher.
4. Ordinary wake: if the command prints `signal:`, `stale:`, `check:`, or `heartbeat`, drain queued wakes, handle that wake, then start the next checkpoint.
5. If the command prints `checkpoint:` or exits 124 with no wake, drain queued wakes anyway, process any queued user message now visible to Codex, then start the next checkpoint.
6. Never supervise with shell `&`, Codex background tasks, or `bin/fm-watch-arm.sh`.
7. Failure or missing cycle only: drain queued wakes, inspect the failure, then start a fresh foreground checkpoint.

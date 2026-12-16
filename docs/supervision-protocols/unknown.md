Mode: Unknown harness fallback.

This primary harness has no verified watcher wake adapter.
Follow the supervision contract in `AGENTS.md`.
First cycle: drain queued wakes, then choose a supervision wait that the harness can actually wake from.
Ordinary wake: drain, handle everything presented, run the printed `WAKE_ACK_REQUIRED` command, then repeat that verified wait while supervision is still required.
Use `bin/fm-watch-arm.sh` only when the harness has a tracked background mechanism that survives the tool call and notifies the model on process exit; otherwise use a bounded foreground wait over `bin/fm-watch.sh`.
Never use shell `&` for watcher supervision.
Failure or missing cycle only: inspect the failure and restore the same verified wait shape.
Record new verification evidence before promoting an unknown harness to a named snippet.

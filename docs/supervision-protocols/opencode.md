Mode: OpenCode TUI plugin background wake.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. `.opencode/plugins/fm-primary-watch-arm.js` arms supervision when the session goes idle and owns every later successor cycle, so do not re-arm on an ordinary wake.
3. Failure or missing cycle only: if the plugin reports a watcher failure, drain queued wakes, inspect the failure text, and use `bin/fm-watch-arm.sh` manually only as a short recovery probe.
4. Never use shell `&` for watcher supervision.
5. Primary supervision needs a persistent TUI, not headless `opencode run`, and on OpenCode 2 it must run as `opencode --standalone` so the plugin sees this home's environment and session lock.

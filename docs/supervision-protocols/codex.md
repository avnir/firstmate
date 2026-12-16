Mode: Codex asynchronous Stop-hook-owned supervision.

This mode is selected only in a home that opts in with `config/codex-stop-park`, for the native session registered by `bin/fm-codex-stop-park.sh` under the [supported-version policy](../configuration.md#codex-native-stop-park-configcodex-stop-park).
Other sessions use [the foreground checkpoint protocol](codex-checkpoint.md).

When this session owns supervision:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. End the turn when handling is complete.
   The asynchronous Stop hook owns one home-scoped watcher arm outside the model; never poll or manually re-arm a healthy park.
3. A real event arrives through Codex's native thread queue as a `Firstmate watcher wake` message: drain, handle, and acknowledge it; the next Stop re-arms.
   When the hook delivers a final queued result with a message saying supervision has ended, handle and acknowledge it too, and do not run a foreground checkpoint.
4. A park recovery or failure message is actionable: drain and inspect `state/.codex-park.json`.
   A repeated failure or failed queue delivery selects the foreground checkpoint protocol for the rest of this session.
5. Away and quiet daemons retain supervision while `state/.afk` exists.

Mode: omp (Oh My Pi) extension background wake.

When this session owns supervision and away mode is not active:
1. Drain first with `bin/fm-wake-drain.sh`, handle everything it presents, then run the printed `WAKE_ACK_REQUIRED` command.
2. A plain `omp` started with this home as its working directory auto-loads both project extensions from `.omp/extensions/`.
   If `bin/fm-session-start.sh` reported the omp extensions as not loaded, __FM_OMP_RESTART_LONG__.
3. Initial process cycle only: make the one required `fm_watch_arm_omp` call (an ownership-based no-op if startup already owned the fleet lock); `/fm-watch-arm-omp` is a human-only fallback.
   Never run `bin/fm-watch-arm.sh` through omp's bash tool because that foreground arm can wedge the agent.
4. If the extension says no live session holds the lock, run `bin/fm-session-start.sh`, then call `fm_watch_arm_omp` again.
   Run anything that takes the session lock as an ordinary bash call without `name`, because a `name`d call runs under omp's shared daemon broker and `bin/fm-lock.sh` refuses it.
5. The extension owns every successor cycle, including across `/new`, `/resume`, and `/fork`, so do not call `fm_watch_arm_omp` again on ordinary turns or wakes.
6. Missing, failed, or unhealthy cycle only, as explicitly reported by a later notification: drain queued wakes, inspect the failure text, call `fm_watch_arm_omp`, and __FM_OMP_RESTART_SHORT__ if the extensions are not loaded.
   `watcher: unchanged` is an ownership no-op, not a health claim.
7. Never use shell `&` for watcher supervision.

The turn-end guard extension lives at `__FM_OMP_TURNEND_EXT__`; it forces one continuation when supervision is missing, but never after an interrupted turn.
The watcher extension lives at `__FM_OMP_EXT__`; its header and `docs/watcher-continuity.md` own the generation and fallback internals.
The Pi supervision branch and its lease, outcome-store, and `fm_branch_processed` contracts do not apply on omp; a home with `config/supervision-host` (and no `config/supervision-host-off`) runs the host's away session ([`supervision-host.md`](../supervision-host.md)).

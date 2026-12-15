# shellcheck shell=bash
# Fresh conversations for idle secondmates. Source only. Stop supplies the
# exact transcript, never a search for the newest file in an account. Only a
# count and the launch/turn identity cross the remote state probe. The probe
# is advisory: fm-control rechecks the same observation before submitting exit.

FM_CONTEXT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

fm_secondmate_record_stop() {  # <state> <Stop payload>
  local state=$1 pid row tmp
  [ -n "${FM_SECONDMATE_GEN:-}" ] && fm_root_is_secondmate_home "$FM_ROOT" || return 1
  fm_session_lock_owned_by_self "$state" || return 1
  pid=$(cat "$state/.lock") || return 1
  row=$(jq -er 'select(.hook_event_name == "Stop")
    | [.session_id, (.turn_id // "-"), .transcript_path]
    | select(all(.[]; type == "string" and length > 0 and (test("[[:cntrl:]]") | not)))
    | @tsv' <<< "$2") || return 1
  tmp=$(mktemp "$state/.secondmate-context.XXXXXX") || return 1
  printf '%s\t%s\t%s\n' "$FM_SECONDMATE_GEN" "$pid" "$row" > "$tmp" &&
    mv -f "$tmp" "$state/.secondmate-context"
}

# A Stop hook can run before Codex commits task_complete. Require that exact
# turn at EOF. A foreground checkpoint is part of an open turn, even if quiet.
fm_secondmate_codex_tokens() {  # <rollout> <turn>
  tail -c 131072 "$1" | jq -Rse --arg turn "$2" '
    split("\n") | if .[-1] == "" then .[:-1] else empty end
    | select((.[-1] | fromjson) | .type == "event_msg" and
        .payload.type == "task_complete" and .payload.turn_id == $turn)
    | [ .[] | fromjson? | select(.type == "event_msg") | .payload
        | select(.type == "token_count" or .type == "task_started" or .type == "task_complete") ]
    | .[-2] | select(.type == "token_count") | .info.last_token_usage.total_tokens
    | select(type == "number" and . > 0 and . == floor)'
}

fm_secondmate_idle_context() {  # <endpoint-state> <id> <home>
  local state=$1 id=$2 home=$3 gen pid session turn path tokens busy
  local record="$3/state/.secondmate-context" meta="$1/$2.meta"
  [ -f "$record" ] && [ ! -L "$record" ] || return 1
  IFS=$'\t' read -r gen pid session turn path < "$record" || return 1
  [[ "$gen" =~ ^s[0-9]+\.[0-9]+\.[0-9]+$ && "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
  [ "$gen" = "$(fm_meta_get "$meta" spawn_gen)" ] &&
    [ "$id" = "$(cat "$home/.fm-secondmate-home")" ] &&
    [ "$pid" = "$(cat "$home/state/.lock")" ] && kill -0 "$pid" 2>/dev/null || return 1
  [[ "$session" =~ ^[a-zA-Z0-9-]+$ && "$path" = /* ]] &&
    [ -f "$path" ] && [ ! -L "$path" ] || return 1
  case "$(fm_meta_get "$meta" harness)" in
    codex)
      [[ "$turn" =~ ^[a-zA-Z0-9-]+$ && "$path" = */rollout-*-"$session".jsonl ]] || return 1
      tokens=$(fm_secondmate_codex_tokens "$path" "$turn") || return 1
      ;;
    claude)
      [[ "$path" = */"$session".jsonl ]] || return 1
      # shellcheck source=/dev/null
      . "$FM_CONTEXT_DIR/fm-busy-lib.sh"
      # shellcheck source=bin/fm-warm-compact-lib.sh
      . "$FM_CONTEXT_DIR/fm-warm-compact-lib.sh"
      busy=$(fm_busy_record_read "$state" "$id") || return 1
      case "$busy" in 'idle claude-hook stop '*) turn=${busy##* } ;; *) return 1 ;; esac
      tokens=$(fm_warm_compact_context_tokens "$path") || return 1
      ;;
    *) return 1 ;;
  esac
  [[ "$tokens" =~ ^[1-9][0-9]{0,8}$ ]] || return 1
  printf '%s:%s:%s\n' "$tokens" "$gen" "$turn"
}

# Parent decisions and the host-local steering inbox can live on different
# machines. Check the endpoint's side on both, even for fire-and-forget sends.
fm_secondmate_route_quiet() {  # <endpoint-state> <id>
  local state=$1 id=$2 f open
  local inbox="$1/$2.inbox" status="$1/$2.status"
  if [ -e "$inbox" ] || [ -L "$inbox" ]; then
    [ -d "$inbox" ] && [ ! -L "$inbox" ] && [ -r "$inbox" ] && [ -x "$inbox" ] || return 1
    for f in "$inbox"/*.msg; do
      [ ! -e "$f" ] && [ ! -L "$f" ] || return 1
    done
  fi
  if [ -e "$status" ] || [ -L "$status" ]; then
    [ -f "$status" ] && [ ! -L "$status" ] && [ -r "$status" ] || return 1
    open=$(status_open_decisions "$status" secondmate) || return 1
    [ -z "$open" ] || return 1
  fi
  ! fm_pending_reply_task_has_open "$state" "$id"
}

fm_secondmate_home_quiet() {  # <home-state>
  local state=$1 f open outbound
  [ -d "$state" ] && [ ! -L "$state" ] && [ -r "$state" ] && [ -x "$state" ] || return 1
  for f in "$state"/.control-*.lock "$state"/.task-set.lock "$state"/.afk \
      "$state"/.supervision-host.engine-pid "$state"/*.inbox/*.msg; do
    [ ! -e "$f" ] && [ ! -L "$f" ] || return 1
  done
  outbound=$(status_scan_parent_channel_exclude "$state") || return 1
  for f in "$state"/*.status "$state"/*.turn-ended; do
    [ "$f" != "$outbound" ] || continue
    [ -e "$f" ] || [ -L "$f" ] || continue
    [ -f "$f" ] && [ -r "$f" ] && [ ! -L "$f" ] || return 1
    # A signal can predate the watcher's publication to the queue.
    fm_wake_signal_seen_current "$state" "$f" || return 1
    case "$f" in *.turn-ended) continue ;; esac
    open=$(status_open_decisions "$f") || return 1
    [ -z "$open" ] || return 1
  done
  [ ! -L "$state/.wake-queue" ] && { [ ! -e "$state/.wake-queue" ] ||
    { [ -f "$state/.wake-queue" ] && [ -r "$state/.wake-queue" ] && [ ! -s "$state/.wake-queue" ]; }; }
}

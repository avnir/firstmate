#!/usr/bin/env bash
# Live driver: real bin/fm-teardown.sh + real Docker Compose, disposable fixtures.
set -u
WTREE=$1; EVID=$2
cd "$WTREE"
. tests/lib.sh
fm_git_identity fmtest fmtest@example.invalid
TEARDOWN="$ROOT/bin/fm-teardown.sh"
TMP_ROOT=$(fm_test_tmproot fm-compose-live)
eval "$(sed -n '/^make_case() {/,/^}/p; /^write_meta() {/,/^}/p; /^run_teardown() {/,/^}/p' tests/fm-teardown.test.sh)"
RID=fmlab$RANDOM$RANDOM
IMG=alpine:3.22
log(){ printf '%s\n' "$*"; }
yaml(){ printf 'services:\n  %s:\n    image: %s\n    command: ["sleep","3600"]\n' "$1" "$IMG" > "$2"; }
up(){ # project svc dir
  local f="$TMP_ROOT/yaml-$1-$2.yaml"; yaml "$2" "$f"
  docker compose -p "$1" -f "$f" --project-directory "$3" up -d >/dev/null 2>&1 || { log "compose up failed $1"; exit 2; }
}
state(){ docker ps -a --filter "label=com.docker.compose.project=$1" --format '{{.Names}} {{.State}} wd={{.Label "com.docker.compose.project.working_dir"}}' | sort; }
others(){ docker ps --format '{{.Names}}' | grep -v "^$RID" | sort; }
cleanup(){ for p in $(docker ps -a --filter "name=^$RID" --format '{{.Label "com.docker.compose.project"}}' | sort -u); do docker compose -p "$p" down -t 0 --remove-orphans >/dev/null 2>&1; done; }
trap 'cleanup; fm_test_cleanup' EXIT
others > "$TMP_ROOT/others.before"
docker events --filter type=container --filter event=stop --format "{{.Actor.Attributes.name}} {{.Actor.Attributes.com.docker.compose.project.working_dir}}" > "$TMP_ROOT/events" 2>/dev/null & EVPID=$!
sleep 1

for kind in ship scout; do
  log "=== S: $kind teardown stops worker Compose stack; sibling/prefix stacks untouched"
  c=$(make_case "c-$kind"); rm -f "$c/fakebin/docker"; write_meta "$c" local-only "$kind"
  [ "$kind" = scout ] && { mkdir -p "$c/data/task-x1"; echo "# report" > "$c/data/task-x1/report.md"; }
  mkdir -p "$c/wt-other"
  up "${RID}-$kind-w" app "$c/wt"           # worker stack (exact worktree)
  up "${RID}-$kind-p" app "$c/project"      # project-dir stack
  up "${RID}-$kind-x" app "$c/wt-other"     # prefix-sibling dir stack
  log "-- before"; state "${RID}-$kind-w"; state "${RID}-$kind-p"; state "${RID}-$kind-x"
  if [ "$kind" = scout ]; then run_teardown "$c" --force > "$c/out" 2> "$c/err"; else run_teardown "$c" > "$c/out" 2> "$c/err"; fi; rc=$?
  log "-- teardown rc=$rc"; sed 's/^/stderr: /' "$c/err" | tail -5
  log "-- after"; state "${RID}-$kind-w"; state "${RID}-$kind-p"; state "${RID}-$kind-x"
  log "-- meta removed: $([ -e "$c/state/task-x1.meta" ] && echo no || echo yes)"
done

log "=== S: mixed Compose project (stopped foreign container) refuses even with --force"
c=$(make_case c-mixed); rm -f "$c/fakebin/docker"; write_meta "$c" local-only ship
mkdir -p "$c/elsewhere"
up "${RID}-mix" app "$c/wt"
up "${RID}-mix" foreign "$c/elsewhere"
docker stop -t 0 "$(docker ps -q --filter "label=com.docker.compose.project=${RID}-mix" --filter "label=com.docker.compose.service=foreign")" >/dev/null
log "-- before"; state "${RID}-mix"
run_teardown "$c" --force > "$c/out" 2> "$c/err"; rc=$?
log "-- teardown --force rc=$rc"; sed 's/^/stderr: /' "$c/err" | tail -5
log "-- after"; state "${RID}-mix"
log "-- meta kept: $([ -e "$c/state/task-x1.meta" ] && echo yes || echo no)"

others > "$TMP_ROOT/others.after"
sleep 2; kill $EVPID; wait $EVPID 2>/dev/null
log "=== docker stop events during all teardowns (fixture cleanup excluded)"; sed "s#$TMP_ROOT#<case>#" "$TMP_ROOT/events"
log "=== S: unrelated running containers on this daemon unchanged"
if diff "$TMP_ROOT/others.before" "$TMP_ROOT/others.after" >/dev/null; then log "unchanged ($(wc -l < "$TMP_ROOT/others.after" | tr -d ' ') containers)"; else log "CHANGED:"; diff "$TMP_ROOT/others.before" "$TMP_ROOT/others.after"; fi

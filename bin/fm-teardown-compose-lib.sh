#!/usr/bin/env bash
# fm-teardown-compose-lib.sh - Docker Compose cleanup for bin/fm-teardown.sh.
#
# Sourced once by bin/fm-teardown.sh, only when config/teardown-compose exists,
# right after its work safety proof; never executed. Sourcing runs the cleanup in
# the teardown's own shell, so a refusal here exits the teardown.
#
# When Docker is installed, stop running Docker Compose containers before
# releasing a ship or scout worktree.
# Discover projects by the exact recorded
# working_dir label, and verify every container in each discovered project,
# including stopped containers, against that same path before stopping any.
# Bound each Docker command to 30 seconds. A conflicting label, Docker command
# failure, or timeout refuses cleanup with a diagnostic even with --force.
# The work safety proof runs again after the stop, because a container can write
# to the worktree while it shuts down.
# A `database-container=<name>` line in that file also deletes, after the work
# safety proof, each discovered project's containers, volumes, networks, and the
# Postgres database in <name> that shares a worker-style project name.

teardown_docker() {  # <operation> <docker arguments...>
  local operation=$1 rc
  shift
  if fm_run_timed 30 docker "$@"; then
    return 0
  else
    rc=$?
  fi
  if fm_timed_out "$rc"; then
    echo "REFUSED: Docker Compose $operation timed out for task $ID." >&2
  else
    echo "REFUSED: Docker Compose $operation failed for task $ID (exit $rc)." >&2
  fi
  return "$rc"
}

if [ "$KIND" != secondmate ] && teardown_owns_worktree \
    && [ -n "$WT" ] && [ "$WT" != "$PROJ" ] \
    && [ ! "$WT" -ef "$PROJ" ] && command -v docker >/dev/null 2>&1; then
  if [ "$BACKEND" = orca ] && [ "$ORCA_PATH_MATCH_VERIFIED" != 1 ]; then
    require_orca_worktree_path_match_if_present "$ORCA_WORKTREE_ID" "$WT" || exit 1
    ORCA_PATH_MATCH_VERIFIED=1
  fi
  docker_projects=$(
    set -o pipefail
    teardown_docker 'project discovery' ps -a --filter "label=com.docker.compose.project.working_dir=$WT" \
      --format '{{.Label "com.docker.compose.project"}}' | LC_ALL=C sort -u
  ) || exit 1
  docker_running=()
  docker_all=()
  while IFS= read -r docker_project; do
    [ -n "$docker_project" ] || continue
    docker_containers=$(teardown_docker "container listing for $docker_project" ps -a --no-trunc --filter "label=com.docker.compose.project=$docker_project" \
      --format '{{.ID}} {{.State}}') || exit 1
    while read -r docker_id docker_state; do
      [ -n "$docker_id" ] || continue
      docker_dir=$(teardown_docker "container inspection for $docker_id" inspect --type container \
        --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$docker_id") || exit 1
      if [ "$docker_dir" != "$WT" ]; then
        echo "REFUSED: Compose project $docker_project has a container outside worker worktree $WT ($docker_id)." >&2
        exit 1
      fi
      docker_all+=("$docker_id")
      case "$docker_state" in
        running|restarting|paused) docker_running+=("$docker_id") ;;
      esac
    done <<< "$docker_containers"
  done <<< "$docker_projects"
  if [ "${#docker_running[@]}" -gt 0 ]; then
    teardown_docker 'container stop' stop "${docker_running[@]}" >/dev/null || exit 1
  fi
fi

if teardown_owns_worktree && [ -d "$WT" ] && [ "$FORCE" != "--force" ]; then
  validate_worktree_teardown_safety || exit 1
fi

# Deletion runs only after the safety proof above, so a refused teardown keeps its data.
docker_db_container=
if [ -n "${docker_projects:-}" ]; then
  docker_db_container=$(sed -n 's/^database-container=//p' "$CONFIG/teardown-compose")
fi
if [ -n "$docker_db_container" ]; then
  # Databases go first and containers after, so a failed drop can be retried.
  while IFS= read -r docker_project; do
    # Only a worker-style name (takti_my_task) names a database; never a *_main one.
    [[ "$docker_project" =~ ^[a-z0-9]+(_[a-z0-9]+)+$ && "$docker_project" != *_main ]] || continue
    # shellcheck disable=SC2016 # expands inside the database container
    teardown_docker "database drop for $docker_project" exec "$docker_db_container" \
      sh -c 'dropdb -U "${POSTGRES_USER:-postgres}" --force --if-exists "$1"' sh "$docker_project" || exit 1
  done <<< "$docker_projects"
  if [ "${#docker_all[@]}" -gt 0 ]; then
    teardown_docker 'container removal' rm -f "${docker_all[@]}" >/dev/null || exit 1
  fi
  while IFS= read -r docker_project; do
    for docker_kind in volume network; do
      docker_items=$(teardown_docker "$docker_kind listing for $docker_project" "$docker_kind" ls -q \
        --filter "label=com.docker.compose.project=$docker_project") || exit 1
      for docker_item in $docker_items; do
        teardown_docker "$docker_kind removal" "$docker_kind" rm "$docker_item" >/dev/null || exit 1
      done
    done
  done <<< "$docker_projects"
fi

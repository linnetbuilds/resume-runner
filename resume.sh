#!/bin/bash
# resume-runner: restart unfinished long jobs after a reboot, a crash or a power cut.
#
# A job is jobs/<name>.job with two lines:
#   WORKDIR=/full/path/to/the/job
#   CMD=python3 train.py
# The command must save its own progress and continue from it when started again.
# On exit 0 the job gets state/<name>.done and is never started again. Otherwise it is
# started again on the next run, at most MAX_TRIES times. Run it from cron (see README.md).
# Each job runs as a systemd user service called job-<name>. Log: resume.log
set -u
MAX_TRIES=${MAX_TRIES:-6}
BASE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$BASE/state"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
for f in "$BASE"/jobs/*.job; do
  [ -e "$f" ] || continue
  name=$(basename "$f" .job); unit="job-$name"
  [ -f "$BASE/state/$name.done" ] && continue
  systemctl --user is-active --quiet "$unit" && continue
  tries=$(cat "$BASE/state/$name.tries" 2>/dev/null || echo 0)
  if [ "$tries" -ge "$MAX_TRIES" ]; then echo "$(date -Is) $name gave up after $tries tries"; continue; fi
  WORKDIR=$(sed -n 's/^WORKDIR=//p' "$f"); CMD=$(sed -n 's/^CMD=//p' "$f")
  if [ -z "$WORKDIR" ] || [ -z "$CMD" ]; then echo "$(date -Is) $name: missing WORKDIR= or CMD= line"; continue; fi
  echo $((tries + 1)) > "$BASE/state/$name.tries"
  systemctl --user reset-failed "$unit" 2>/dev/null
  systemd-run --user --quiet --unit="$unit" --working-directory="$WORKDIR" /bin/bash -c \
    "$CMD >> '$BASE/state/$name.log' 2>&1 && touch '$BASE/state/$name.done'"
  echo "$(date -Is) started $name (try $((tries + 1)))"
done >> "$BASE/resume.log" 2>&1

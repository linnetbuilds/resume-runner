#!/bin/bash
# End-to-end test, about 30 s: a short example job is started, killed mid-run (like a power
# cut), started again by the runner, and must finish from its checkpoint, not from step 0.
# Needs systemd user services (systemd-run --user). Uses its own copy, never your jobs/.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'systemctl --user stop job-testjob 2>/dev/null; rm -rf "$T"' EXIT
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
mkdir -p "$T/jobs" "$T/work"; cp "$SRC/resume.sh" "$T/"; cp "$SRC/example/train.py" "$T/work/"
printf 'WORKDIR=%s\nCMD=TRAIN_STEPS=12 python3 train.py\n' "$T/work" > "$T/jobs/testjob.job"
pass=0; fail=0
check() { if eval "$2"; then echo "PASS  $1"; pass=$((pass + 1)); else echo "FAIL  $1"; fail=$((fail + 1)); fi; }
bash "$T/resume.sh"; sleep 5
check "job started (try 1)" "grep -q 'started testjob (try 1)' '$T/resume.log'"
systemctl --user kill --signal=SIGKILL job-testjob; sleep 2
check "killed mid-run: no done marker" "[ ! -f '$T/state/testjob.done' ]"
bash "$T/resume.sh"; sleep 2
check "started again by the runner (try 2)" "grep -q 'started testjob (try 2)' '$T/resume.log'"
check "resumed from its checkpoint" "grep -q 'resuming from checkpoint' '$T/state/testjob.log'"
for _ in $(seq 1 30); do [ -f "$T/state/testjob.done" ] && break; sleep 1; done
check "done marker written on success" "[ -f '$T/state/testjob.done' ]"
bash "$T/resume.sh"
check "a done job is never started again" "! grep -q 'try 3' '$T/resume.log'"
echo "$pass/$((pass + fail)) checks: $([ $fail = 0 ] && echo PASS || echo FAIL)"
[ $fail = 0 ]

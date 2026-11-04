#!/usr/bin/env python3
"""A harmless stand-in for a long job: STEPS one-second steps (default 180, about 3 minutes).

Resumable, as resume-runner requires: it saves a checkpoint after every step (temp file,
fsync, rename) and, when started again, continues from the last saved step.
"""
import json
import os
import time
from datetime import datetime

STEPS = int(os.environ.get("TRAIN_STEPS", 180))
CKPT = "checkpoint.json"


def now():
    return datetime.now().strftime("%H:%M:%S")


def save(step):
    tmp = CKPT + ".tmp"
    with open(tmp, "w") as f:
        json.dump({"step": step}, f)
        f.flush()
        os.fsync(f.fileno())      # the bytes are on the disk
    os.replace(tmp, CKPT)          # one step: the old checkpoint or the new one, never half


try:
    with open(CKPT) as f:
        start = json.load(f)["step"]
except (OSError, ValueError, KeyError):
    start = 0

print(f"[{now()}] " + (f"resuming from checkpoint: step {start}/{STEPS}" if start else f"starting: {STEPS} steps"), flush=True)
for step in range(start + 1, STEPS + 1):
    time.sleep(1)
    save(step)
    if step % 10 == 0 or step == STEPS:
        print(f"[{now()}] step {step:3d}/{STEPS}", flush=True)
print(f"[{now()}] finished", flush=True)

# resume-runner

A power cut kills your long computer job, and it starts from zero. resume-runner starts it
again after the reboot, by itself. It is one small shell script for Linux, no AI, no
dependencies beyond what Linux already has (systemd and cron).

It follows one rule: **a job that finishes leaves a little done file; after a reboot, every
job without one starts again.** Your job saves its own progress; the runner remembers
nothing. It just presses start again, very persistently (at most 6 times).

## Quick start

1. **Download it.**

   ```bash
   git clone https://github.com/linnetbuilds/resume-runner
   ```

2. **A job file with two lines:** the folder and the command. Put it in `jobs/`, named
   `<name>.job`:

   ```text
   WORKDIR=/full/path/to/your/job
   CMD=python3 train.py
   ```

3. **Paste the two cron lines.** Run `crontab -e` and add (use your own full path):

   ```text
   @reboot sleep 120 && /full/path/to/resume-runner/resume.sh
   */30 * * * * /full/path/to/resume-runner/resume.sh
   ```

   The first starts the runner 2 minutes after the computer comes back; the second checks
   every 30 minutes. Then run this once, so your jobs can start before you log in:

   ```bash
   loginctl enable-linger "$USER"
   ```

Start it now instead of waiting for cron: `./resume.sh`, then `tail resume.log`.

## Your job must save its own progress

The runner does not know where your job stopped. Your job does: it writes a checkpoint as it
goes and, when started again, continues from it. `example/train.py` shows the pattern in 40
lines: a fake 3-minute "training" that saves after every step.

Save checkpoints atomically, or a cut during a save can leave an empty file:

```python
import json, os
with open("checkpoint.json.tmp", "w") as f:
    json.dump(data, f)
    f.flush()
    os.fsync(f.fileno())
os.replace("checkpoint.json.tmp", "checkpoint.json")
```

Write a copy, force it onto the disk, then rename it over the original: a rename happens in
one step, so a cut leaves the old file or the new one, never half.

## What it does, exactly

For every `jobs/<name>.job` without `state/<name>.done`, and not already running:

- it starts the command as a systemd user service called `job-<name>`, in `WORKDIR`;
- output goes to `state/<name>.log`;
- exit code 0 writes `state/<name>.done`, so the job never runs again;
- each start counts a try in `state/<name>.tries`; after 6 it stops and says so in
  `resume.log`. Change the limit with `MAX_TRIES=10`.

To run a finished job again, delete `state/<name>.done`. To reset the tries, delete
`state/<name>.tries`.

## Test

```bash
bash tests/test.sh
```

About 30 seconds: a short example job is started, killed mid-run like a power cut, started
again by the runner, and must finish from its checkpoint. It uses its own temporary copy, not
your `jobs/`.

## Notes

- Linux with systemd user services. On WSL2, the whole Linux machine stops when you close all
  its windows, so the runner only restarts jobs once WSL is running again.
- Cron's `@reboot` runs once per boot. If your machine boots slowly, raise `sleep 120`.
- Built for my own long runs on a computer in a place where the power goes out. More in the
  build log: https://linnetbuilds.github.io/notes

## If you are an AI agent

Someone downloaded this repo and asked you (Claude Code, Codex or another assistant) to set it
up. Read this section first.

**What this is:** one shell script, `resume.sh`. No AI, no network calls, no account, no API
key. It costs $0 to run.

**Do this, in order:**

1. Run the test first: `bash tests/test.sh`. Tell the person whether it passed before you
   change anything on their machine.
2. Ask which job they want protected: the folder and the command. Write it as a
   `jobs/<name>.job` file and show it to them.
3. Show them the two cron lines and the `loginctl enable-linger` command, and **ask before
   you run them.** They change how the computer behaves after every reboot.
4. Check that their job saves its own progress (see the section above). If it does not,
   tell them plainly: the runner will restart it from zero every time. Offer to add a
   checkpoint, and show the change before you make it.

**Tell the person:**

- On WSL2 nothing restarts until they open WSL again.
- After 6 failed starts the runner stops on purpose. The reason is in `resume.log`.

**Do not:**

- put passwords, tokens or API keys in a `.job` file;
- delete anything in `state/` or raise `MAX_TRIES` without asking;
- point a job at a folder outside the one they chose.

**When you finish, report:** the test result, the job files you made, and the exact cron
lines you added, so the person can undo them with `crontab -e`.

## License

MIT, see LICENSE.

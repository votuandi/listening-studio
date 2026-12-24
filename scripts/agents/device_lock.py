"""One Android build or device run at a time on this machine, across repositories.

Listening Studio and 1001bode share one emulator and limited RAM. Both keep an identical copy of
this file; the lock is flock(2) on LOCK, so a shell can take it too:
  flock -o ~/.local/state/android-device.lock <command>
The kernel releases it when the holder exits, so a crash leaves no stale lock.
"""
import contextlib
import os
import sys
import time
from pathlib import Path

LOCK = Path.home() / ".local/state/android-device.lock"
HELD = "ANDROID_DEVICE_LOCK_HELD"  # set for children, so a nested call does not wait for its parent
WAIT_SECONDS = 1200


@contextlib.contextmanager
def hold(owner, wait=None, path=LOCK, poll=2.0):
    """Hold the machine-wide lock; SystemExit when it stays busy longer than `wait` seconds."""
    if os.environ.get(HELD) or os.name != "posix":
        yield
        return
    import fcntl
    wait = float(os.environ.get("ANDROID_DEVICE_LOCK_WAIT", WAIT_SECONDS)) if wait is None else wait
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a+", encoding="utf-8") as handle:  # not inherited by children (PEP 446)
        deadline, announced = time.monotonic() + wait, False
        while True:
            try:
                fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                handle.seek(0)
                holder = handle.read().strip() or "another command"
                if time.monotonic() >= deadline:
                    raise SystemExit(f"FAIL: emulator busy for {wait:.0f}s ({holder}); nothing was run, retry later")
                if not announced:
                    print(f"WAIT: emulator in use by {holder}", file=sys.stderr, flush=True)
                    announced = True
                time.sleep(poll)
        handle.truncate(0)
        handle.write(f"{owner} (pid {os.getpid()})\n")
        handle.flush()
        os.environ[HELD] = "1"
        try:
            yield
        finally:
            os.environ.pop(HELD, None)
            handle.truncate(0)

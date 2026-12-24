#!/usr/bin/env python3
"""Machine-wide emulator lock; no device needed."""
import contextlib
import io
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import device_lock

HERE = Path(__file__).resolve().parent


@unittest.skipUnless(os.name == "posix", "flock is POSIX only")
class DeviceLockTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "state/device.lock"
        held = os.environ.pop(device_lock.HELD, None)
        if held is not None:
            self.addCleanup(os.environ.__setitem__, device_lock.HELD, held)

    def holder(self):
        code = ("import sys, pathlib, device_lock\n"
                "with device_lock.hold('other-repo', path=pathlib.Path(sys.argv[1])):\n"
                "    print('held', flush=True); sys.stdin.read()\n")
        proc = subprocess.Popen([sys.executable, "-c", code, str(self.path)], cwd=HERE, text=True,
                                stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.addCleanup(proc.communicate)
        self.addCleanup(proc.kill)
        self.assertEqual(proc.stdout.readline().strip(), "held")
        return proc

    def acquire(self, wait):
        with contextlib.redirect_stderr(io.StringIO()):
            with device_lock.hold("me", wait=wait, path=self.path, poll=0.05):
                return True

    def test_second_process_fails_and_names_the_holder(self):
        self.holder()
        with self.assertRaisesRegex(SystemExit, "FAIL: emulator busy.*other-repo"):
            self.acquire(0.2)

    def test_killed_holder_releases_the_lock(self):
        self.holder().kill()
        self.assertTrue(self.acquire(5))

    def test_nested_call_does_not_deadlock_and_lock_is_reusable(self):
        with device_lock.hold("outer", wait=0, path=self.path):
            self.assertTrue(self.acquire(0))
        self.assertNotIn(device_lock.HELD, os.environ)
        self.assertTrue(self.acquire(0))

    def test_background_child_does_not_keep_the_lock(self):
        with device_lock.hold("me", wait=0, path=self.path):
            child = subprocess.Popen(["sleep", "30"])  # like a Gradle daemon or adb server
        self.addCleanup(child.wait)
        self.addCleanup(child.kill)
        self.holder()

    def test_shell_flock_takes_the_same_lock(self):
        self.holder()
        self.assertEqual(subprocess.run(["flock", "-n", "-o", str(self.path), "true"]).returncode, 1)


if __name__ == "__main__":
    unittest.main()

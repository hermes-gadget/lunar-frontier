"""Exercise file lifetime in the test launchers without starting a renderer."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ScratchTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="lf-launcher-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.temp = self.root / "scratch area"
        self.temp.mkdir()
        self.profile = self.root / "player"
        self.profile.mkdir()
        self.save = self.profile / "original.lfc"
        self.save.write_text("keep")
        self.frames = self.root / "captures"
        self.frames.mkdir()

        engine = self.root / "mock-engine"
        engine.write_text("""#!/bin/bash
set -eu
printf '%s\\n' "$XDG_DATA_HOME" >> "$RECORD"
touch "$XDG_DATA_HOME/checkpoint"
for item in "$@"; do
    case "$item" in --frames=*) touch "${item#--frames=}/capture.png";; esac
done
echo "$MESSAGE"
exit "$STATUS"
""")
        display = self.root / "xvfb-run"
        display.write_text('#!/bin/bash\nshift 3\nexec "$@"\n')
        for script in (engine, display):
            script.chmod(0o700)
        self.record = self.root / "profiles"
        self.env = dict(PATH=f"{self.root}:{os.environ['PATH']}", HOME=str(self.root),
                        GODOT=str(engine), TMPDIR=str(self.temp), RECORD=str(self.record),
                        LF_LOCK=str(self.root / "display.lock"), MESSAGE="OK", STATUS="0")

    def launch(self, *args, ok=True, **env):
        run = subprocess.run(args, cwd=ROOT, env={**self.env, **env},
                             capture_output=True, text=True, timeout=10)
        self.assertEqual(run.returncode == 0, ok, run.stdout + run.stderr)
        self.assertEqual(self.save.read_text(), "keep")
        profile = Path(self.record.read_text().splitlines()[-1])
        if not ok:
            self.assertIn(str(profile), run.stderr)
            self.assertIn("Log is ", run.stderr)
        return profile

    def test_suite_owns_each_fresh_profile(self):
        self.launch("tools/check.sh", "options", "frontier/haul", LF_PROFILE=str(self.profile))
        first, second = map(Path, self.record.read_text().splitlines())
        self.assertTrue(first.name.startswith("lf-option-test-"))
        self.assertTrue(second.name.startswith("lf-replay-"))
        self.assertEqual(list(self.temp.iterdir()), [])

    def test_replay_preserves_captures_and_caller_profile(self):
        owned = self.launch("tools/replay.sh", self.frames)
        self.assertFalse(owned.exists())
        self.assertTrue((self.frames / "capture.png").exists())
        self.assertEqual(self.launch("tools/replay.sh", self.frames,
                                     LF_PROFILE=str(self.profile)), self.profile)
        self.assertTrue((self.profile / "checkpoint").exists())
        self.assertEqual(list(self.temp.iterdir()), [])

    def test_preserve_for_diagnosis(self):
        for args in [("tools/check.sh", "options"), ("tools/replay.sh", self.frames)]:
            for ok, case in [(True, dict(LF_KEEP_TEST_FILES="1")), (False, dict(STATUS="9")),
                             (False, dict(MESSAGE="SCRIPT ERROR: interrupted"))]:
                with self.subTest(args=args, case=case):
                    before = set(self.temp.iterdir())
                    profile = self.launch(*args, ok=ok, **case)
                    self.assertTrue((profile / "checkpoint").exists())
                    log, = set(self.temp.iterdir()) - before - {profile}
                    self.assertIn(case.get("MESSAGE", "OK"), log.read_text())


if __name__ == "__main__":
    unittest.main()

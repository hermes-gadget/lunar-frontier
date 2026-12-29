"""The display relay must release its turn after a genuine in-game quit."""
from pathlib import Path
import os
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import observer


@unittest.skipUnless(sys.platform == "linux", "Linux Xvfb relay")
class ObserverExit(unittest.TestCase):
    def test_live_operator(self):
        self.assertTrue(observer.running(os.getpid()))

    def test_quit_without_frame(self):
        with tempfile.TemporaryDirectory() as folder:
            with self.assertRaisesRegex(SystemExit, "closed without a frame"):
                observer.wait_for(Path(folder) / "reply", -1)

    def test_last_reply_wins(self):
        with tempfile.TemporaryDirectory() as folder:
            reply = Path(folder) / "reply"

            def exiting(pid):
                reply.write_text("Closing")
                return False

            with patch.object(observer, "running", exiting):
                observer.wait_for(reply, -1)
            self.assertEqual(reply.read_text(), "Closing")

    def test_reopen_preserves_retirement_and_migration_records(self):
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "a"
            target = Path(folder) / "b"
            relative = Path("godot/app_userdata/Lunar Frontier/colonies")
            records = source / relative / "expeditions"
            records.mkdir(parents=True)
            (source / relative / "quick.lfc").write_text("pilot")
            keep = {"1" * 32 + "." + suffix for suffix in (
                "ended", "ended.part", "grace", "grace.part")}
            for name in keep | {"visitor", "short.grace", "1" * 32 + ".grace.old"}:
                (records / name).write_text(name)
            (records / ("a" * 32 + ".ended")).symlink_to(records / "visitor")
            observer.resume_saves(source, target)
            recovered = target / relative / "expeditions"
            self.assertEqual({p.name for p in recovered.iterdir()}, keep)
            for path in recovered.iterdir():
                self.assertEqual(path.read_text(), path.name)

    def test_reopen_copies_only_save_generations(self):
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "a"
            target = Path(folder) / "b"
            relative = Path("godot/app_userdata/Lunar Frontier/colonies")
            (source / relative).mkdir(parents=True)
            for name in ("slot1.lfc", "slot1.lfc.previous", "slot1.lfc.tmp", "inputs.txt"):
                (source / relative / name).write_text(name)
            observer.resume_saves(source, target)
            self.assertEqual({p.name for p in (target / relative).iterdir()},
                             {"slot1.lfc", "slot1.lfc.previous"})
            (target / relative / "slot1.lfc").write_text("changed")
            self.assertEqual((source / relative / "slot1.lfc").read_text(), "slot1.lfc")

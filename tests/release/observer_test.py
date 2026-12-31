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

    def test_disconnected_batch_resumes_exactly_once(self):
        with tempfile.TemporaryDirectory(prefix="lf-observer-") as session:
            folder = Path(session)
            pid = os.getpid()
            (folder / "owner").write_text(str(pid))
            inbox = folder / "input"
            inbox.write_text("9000")
            reply = folder / "reply"

            def complete(path, owner):
                self.assertEqual((path, owner), (reply, pid))
                self.assertEqual(inbox.read_text(), "9000")
                reply.write_text("00001-00.png")
                inbox.unlink()

            with patch.object(observer, "wait_for", complete), patch("builtins.print") as show:
                observer.recover(folder)
                show.assert_called_once_with("00001-00.png")
                with self.assertRaisesRegex(SystemExit, "No completed reply"):
                    observer.recover(folder)
            self.assertFalse((folder / "inputs.txt").exists())

    def test_live_client_exclusively_owns_unread_reply(self):
        with tempfile.TemporaryDirectory(prefix="lf-observer-") as session:
            folder = Path(session)
            reply = folder / "reply"
            reply.write_text("00001-00.png")
            with observer.controller(folder):
                with self.assertRaisesRegex(SystemExit, "still connected"):
                    observer.recover(folder)
                self.assertTrue(reply.is_file())
            with patch("builtins.print") as show:
                observer.recover(folder)
                show.assert_called_once_with("00001-00.png")

    def test_batch_blocks_new_input_until_collected(self):
        with tempfile.TemporaryDirectory(prefix="lf-observer-") as session:
            folder = Path(session)
            (folder / "owner").write_text(str(os.getpid()))
            with patch.object(observer, "LOCK", folder / "lease"), patch.dict(
                    os.environ, {"LF_LOCK": str(folder / "lease")}), patch(
                    "sys.argv", ["observer.py", session, "escape"]), patch("builtins.print"):
                for name in ("input", "reply"):
                    pending = folder / name
                    pending.write_text("original")
                    with self.assertRaisesRegex(SystemExit, "Observer busy"):
                        observer.main()
                    self.assertEqual(pending.read_text(), "original")
                    pending.unlink()
            self.assertFalse((folder / "inputs.txt").exists())

    def test_reopen_preserves_retirement_and_migration_records(self):
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "a"
            target = Path(folder) / "b"
            relative = Path("godot/app_userdata/Lunar Frontier 3/colonies")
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
            relative = Path("godot/app_userdata/Lunar Frontier 3/colonies")
            (source / relative).mkdir(parents=True)
            for name in ("slot1.lfc", "slot1.lfc.previous", "slot1.lfc.tmp", "inputs.txt"):
                (source / relative / name).write_text(name)
            observer.resume_saves(source, target)
            self.assertEqual({p.name for p in (target / relative).iterdir()},
                             {"slot1.lfc", "slot1.lfc.previous"})
            (target / relative / "slot1.lfc").write_text("changed")
            self.assertEqual((source / relative / "slot1.lfc").read_text(), "slot1.lfc")

#!/usr/bin/env python3
"""Check a two-chapter flight log and run its launcher against a disposable stub."""
from base64 import b64decode
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from flight_log import build

PIXEL = b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk"
                  "+A8AAQUBAScY42YAAAAASUVORK5CYII=")
SAVE = Path("godot/app_userdata/Lunar Frontier 3/colonies/quick.lfc")


class FlightLog(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="Flight log ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.log = self.root / "Extracted log"
        self.legs, points = [], []
        previous = None
        for name in ("hearth", "departure"):
            chapter = self.root / name
            chapter.mkdir()
            (chapter / "quick.lfc").write_bytes(name.encode())
            (chapter / "still.png").write_bytes(PIXEL)
            (chapter / "session.log").write_text("CHECKPOINT still   3.20\n")
            digest = build.digest(chapter / "quick.lfc")
            self.legs.append(dict(chapter=name, input=previous, output=digest, images=1, checks=2))
            points.append(dict(chapter=name, output=digest, seconds=30, frames=1, checks=2))
            previous = digest
        self.record = dict(checkpoints=points)
        (self.log / "checkpoints").mkdir(parents=True)
        (self.log / "frames").mkdir()

    def test_broken_chain(self):
        self.legs[1]["input"] = self.legs[1]["output"]
        with self.assertRaisesRegex(ValueError, "departure"):
            build.attach(self.root, self.log, self.legs, self.record)

    def test_changed_source(self):
        (self.root / "departure/quick.lfc").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "Changed save"):
            build.attach(self.root, self.log, self.legs, self.record)

    def test_last_capture_sets_frame_order(self):
        chapter = self.root / "hearth"
        (chapter / "view.png").write_bytes(PIXEL)
        (chapter / "session.log").write_text("CHECKPOINT still   3\nCHECKPOINT view   4\nCHECKPOINT still   5\n")
        first = self.record["checkpoints"][0]
        self.legs[0]["images"] = first["frames"] = 2
        build.attach(self.root, self.log, self.legs, self.record)
        self.assertEqual(first["stills"], ["frames/001-view.png", "frames/001-still.png"])

    def prepare_launch(self):
        if sys.platform != "linux":
            self.skipTest("The replay helper is Linux only")
        build.attach(self.root, self.log, self.legs, self.record)
        (self.log / "journey.json").write_text(json.dumps(self.record))
        shutil.copyfile(build.HERE / "replay.py", self.log / "replay.py")
        self.stub = self.root / "Linux game/LunarFrontier.x86_64"
        self.stub.parent.mkdir()
        self.stub.with_suffix(".pck").touch()
        self.stub.write_text('#!/bin/sh\nprintf "%s\\n" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" '
                             '"$XDG_CONFIG_HOME" "$XDG_STATE_HOME" > launch.txt\n')
        self.stub.chmod(0o700)
        self.launch = self.stub.parent / "launch.txt"
        self.profiles = self.root / "Temporary profiles"
        self.profiles.mkdir()
        self.slot = self.log / "checkpoints/002.lfc"
        self.original = self.root / "normal" / SAVE
        self.original.parent.mkdir(parents=True)
        self.original.write_bytes(b"existing")

    def replay(self, game):
        env = dict(os.environ, HOME=str(self.root), TMPDIR=str(self.profiles),
                   XDG_DATA_HOME=str(self.root / "normal"))
        return subprocess.run([sys.executable, self.log / "replay.py", "2", game],
                              cwd=self.root, env=env, capture_output=True, text=True, timeout=10)

    def test_changed_checkpoint_stops_before_launch(self):
        self.prepare_launch()
        self.slot.write_bytes(b"changed")
        result = self.replay(self.stub)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("does not match", result.stderr)
        self.assertFalse(self.launch.exists())
        self.assertFalse(any(self.profiles.iterdir()))

    def test_symlink_to_self_contained_game(self):
        self.prepare_launch()
        shortcut = self.root / "Shortcut"
        shortcut.mkdir()
        (shortcut / self.stub.name).symlink_to(self.stub)
        (shortcut / "LunarFrontier.pck").touch()
        (self.stub.parent / "_sc_").touch()
        result = self.replay(shortcut)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("normal application data", result.stderr)
        self.assertFalse(any(self.profiles.iterdir()))

    def test_private_copies_with_spaces(self):
        self.prepare_launch()
        saves = []
        for game in (self.stub.parent, self.stub):
            result = self.replay(game)
            self.assertEqual(result.returncode, 0, result.stderr)
            paths = [Path(p) for p in self.launch.read_text().splitlines()]
            profile = paths[0].parent
            self.assertEqual(profile.parent, self.profiles)
            self.assertEqual(paths, [profile / k for k in ("data", "cache", "config", "state")])
            self.assertEqual(profile.stat().st_mode & 0o077, 0)
            save = paths[0] / SAVE
            self.assertEqual(save.read_bytes(), b"departure")
            save.write_bytes(b"progress")
            saves.append(save)
        self.assertNotEqual(*saves)
        self.assertEqual(saves[0].read_bytes(), b"progress")
        self.assertEqual(self.slot.read_bytes(), b"departure")
        self.assertEqual(self.original.read_bytes(), b"existing")


if __name__ == "__main__":
    unittest.main()

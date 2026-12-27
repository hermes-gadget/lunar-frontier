#!/usr/bin/env python3
"""Check the desktop archive safeguards using a disposable pair of builds."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import package


class DesktopPair(unittest.TestCase):
    def setUp(self):
        self.shared = dict.fromkeys(["LunarFrontier.pck", "ENGINE-NOTICES.txt", "run_benchmark.py",
                                    "Guide/FRONTIER.md", "Guide/RECIPES.md", "Guide/BENCHMARK.md"], "a")

    def test_native_launchers_and_paths_differ(self):
        builds = []
        for platform, (_, exe) in package.PRESETS.items():
            members = {**self.shared, exe: platform, "README.txt": platform, "SHA256SUMS": platform}
            builds.append(package.shared_payload(platform, members))
        self.assertEqual(builds, [self.shared, self.shared])
        package.compare_payloads(*builds)

    def test_updated_manual_between_exports(self):
        for name in self.shared:
            with self.subTest(name=name), self.assertRaisesRegex(SystemExit, name):
                package.compare_payloads(self.shared, {**self.shared, name: "b"})

    def test_missing_or_one_sided_content(self):
        with self.assertRaisesRegex(SystemExit, "EXTRA.txt"):
            package.compare_payloads(self.shared, {**self.shared, "EXTRA.txt": "b"})
        del self.shared["Guide/RECIPES.md"]
        with self.assertRaisesRegex(SystemExit, "RECIPES.md"):
            package.shared_payload("Windows", self.shared)

    def test_changed_file_and_unlisted_file(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp) / "Build"
            folder.mkdir()
            target = Path(temp) / "test.zip"
            item = folder / "LunarFrontier.pck"
            item.write_bytes(b"before")
            contents = {item.name: package.checksum(item)}
            package.archive(folder, target, 1767225600, contents)
            item.write_bytes(b"after!")
            with self.assertRaisesRegex(SystemExit, "Archived bytes changed"):
                package.archive(folder, target, 1767225600, contents)
            (folder / "unlisted").touch()
            with self.assertRaisesRegex(SystemExit, "members changed"):
                package.archive(folder, target, 1767225600, contents)

    def test_missing_linux_permission(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp) / "Build"
            folder.mkdir()
            exe = folder / "Game.x86_64"
            exe.touch(mode=0o644)
            with self.assertRaisesRegex(SystemExit, "executable permission"):
                package.archive(folder, folder.with_suffix(".zip"), 1767225600, {exe.name: package.checksum(exe)})


if __name__ == "__main__":
    unittest.main()

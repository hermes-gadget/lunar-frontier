#!/usr/bin/env python3
"""Check the desktop archive safeguards using a disposable pair of builds."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import package


class DesktopPair(unittest.TestCase):
    def setUp(self):
        self.shared = dict.fromkeys(["LunarFrontier.pck", "ENGINE-NOTICES.txt", "run_benchmark.py",
                                    "Guide/FRONTIER.md", "Guide/RECIPES.md", "Guide/BENCHMARK.md",
                                    "Guide/sky-data.json"], "a")

    def test_both_guides_retain_sky_credits_and_camera_controls(self):
        with tempfile.TemporaryDirectory() as temp:
            for platform in package.PRESETS:
                folder = Path(temp) / platform
                folder.mkdir()
                package.manuals(folder, platform, "test")
                self.assertEqual((folder / "Guide/sky-data.json").read_bytes(),
                                 (package.ROOT / "assets/orbit/manifest.json").read_bytes())
                readme = (folder / "README.txt").read_text(encoding="utf-8")
                self.assertIn("F12", readme)
                self.assertIn("captures", readme)

    def test_native_launchers_and_paths_differ(self):
        builds = []
        for platform, (_, exe) in package.PRESETS.items():
            members = {**self.shared, exe: platform, "README.txt": platform, "SHA256SUMS": platform}
            builds.append(package.shared_payload(platform, members))
        self.assertEqual(builds, [self.shared, self.shared])
        package.compare_payloads(*builds)

    def test_pack_checks_cannot_resolve_checkout_files(self):
        locations = []

        def probe(command, *, cwd, env, **kwargs):
            self.assertEqual(command[1:4], ["--path", cwd, "--headless"])
            self.assertEqual(command[4], "--main-pack")
            self.assertNotEqual(cwd, package.ROOT)
            self.assertFalse(list(cwd.iterdir()))
            state = {Path(env[key]) for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}
            self.assertEqual(len(state), 3)
            self.assertTrue(all(p.parent == cwd.parent and p.is_dir() and p != cwd for p in state))
            locations.append(cwd)
            return 0

        with tempfile.TemporaryDirectory() as temp, mock.patch.object(package, "renderer", package.contextlib.nullcontext), \
                mock.patch.object(package.shutil, "which", return_value=sys.executable), \
                mock.patch.object(package.subprocess, "call", side_effect=probe):
            for name in ("Linux", "Windows"):
                package.engine(Path(temp) / (name + ".log"), "--main-pack", Path(temp) / (name + ".pck"))
        self.assertEqual(len(set(locations)), 2)
        self.assertFalse(any(cwd.exists() for cwd in locations))

    def test_export_retains_the_project_and_wrapper(self):
        with tempfile.TemporaryDirectory() as temp, mock.patch.object(package, "renderer", package.contextlib.nullcontext), \
                mock.patch.object(package.subprocess, "call", return_value=0) as call:
            package.engine(Path(temp) / "export.log", "--export-release", "Linux")
        self.assertEqual(call.call_args.args[0], [package.ENGINE, "--headless", "--export-release", "Linux"])
        self.assertEqual(call.call_args.kwargs["cwd"], package.ROOT)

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

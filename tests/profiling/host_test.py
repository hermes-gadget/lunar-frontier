#!/usr/bin/env python3
"""Run with Python 3.10+ from any directory, no GPU access required."""

import datetime as dt
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import run_benchmark as runner


class HostSampleTests(unittest.TestCase):
    def test_surface_only(self):
        with tempfile.TemporaryDirectory() as folder:
            bad_game = str(Path(folder) / "missing")
            def message(*args):
                cmd = [sys.executable, "-B", runner.__file__, "--game", bad_game, *args]
                result = subprocess.run(cmd, capture_output=True, text=True)
                self.assertEqual(result.returncode, 2)
                return result.stderr
            for feature in runner.SUN + ("dlss", "dlaa", "dlss-g", "motion"):
                self.assertIn("Surface-only", message("--feature", feature))
                self.assertIn("Surface-only", message("--feature", feature, "--scene", "ignition"))
            for args in ([], ["--feature", "fsr2"], ["--feature", "sun4", "--scene", "factory"]):
                self.assertIn("Missing", message(*args))

    def test_snapshot(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "nvidia.log"
            notes = []
            self.assertEqual(runner.parse_gpu(log, notes), [])
            self.assertFalse(notes)
            sample = "2026/12/26 11:12:13.500, 1, Example card, 9.99, 58, 1456, 8192\n"
            log.write_text("A system notice\n" + sample +
                           sample.replace("1456", "[N/A]") +
                           sample.replace("58", "NaN") +
                           sample.replace("1456", "-2"), encoding="utf-8")
            rows = runner.parse_gpu(log, notes)
            self.assertFalse(notes)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]["unix"], dt.datetime(2026,12,26,11,12,13,500000).timestamp())
            self.assertEqual(rows[0]["adapter"], "Example card")
            self.assertEqual(rows[0]["gpu_pct"], 58.)
            self.assertEqual(rows[0]["vram_mib"], 1456.)
            self.assertEqual(rows[0]["device_total_mib"], 8192.)
            log.write_text("Unavailable\n", encoding="utf-8")
            self.assertEqual(runner.parse_gpu(log, notes), [])
            self.assertEqual(len(notes), 1)

    def test_average_slices(self):
        frame = {"samples": 4, "p50": 8., "p95": 17., "p99": 18., "worst": 18.}
        scenario = {"frame_ms": frame, "fps": 76.5, "one_percent_low": None,
                    "first_sample_ms": 100., "last_sample_ms": 1900., "viewport_cpu_ms": {},
                    "viewport_gpu_ms": {"mean": 4.23}, "peak_video_mib": 760.,
                    "peak_draw_calls": 11, "peak_primitives": 1234}
        report = {"start_unix": 123., "preset": "Medium", "validation_only": True,
                  "display": {"width": 960, "height": 540, "scale_3d": .90},
                  "order": ["factory"], "results": {"factory": scenario}}
        cores = [{"unix": stamp, "cores": demand, "resident_mib": rss, "machine_cpu_pct": demand*25}
                 for stamp, demand, rss in [(122,7,9000),(123.5,1.,800),(124.,2.,990),(125.,6.,1700)]]
        devices = [{"unix": 123.2, "gpu_pct": 87., "vram_mib": 1280.}]
        result, = runner.combine(report, cores, devices)
        self.assertEqual(result["route"], "rook_v1")
        self.assertEqual(result["features"], "")
        report["requested_features"] = ["sun4", "dlss-g"]
        trial, = runner.combine(report, cores, devices)
        self.assertEqual(trial["features"], "sun4+dlss-g")
        report["route"] = "south_pole_v2"
        self.assertEqual(result["cpu_samples"], 2)
        self.assertEqual(result["process_cores"], 1.5)
        self.assertEqual(result["peak_process_mib"], 990.)
        self.assertEqual(result["device_gpu_pct"], 87.)
        self.assertEqual(result["render_gpu_ms"], 4.23)
        self.assertEqual(result["render_cpu_ms"], "")
        self.assertEqual(result["one_percent_low"], "")
        empty, = runner.combine(report, [], [])
        self.assertEqual(empty["route"], "south_pole_v2")
        self.assertEqual(empty["peak_device_vram_mib"], "")
        self.assertEqual(empty["gpu_samples"], 0)
        self.assertEqual(empty["peak_engine_buffers_mib"], "")
        self.assertEqual(empty["draw_pipeline_compilations"], "")
        scenario.update(peak_buffers_mib=84.75, peak_textures_mib=104.5, pipeline_compilations=None)
        fallback, = runner.combine(report, [], [])
        self.assertEqual(fallback["peak_engine_buffers_mib"], 84.75)
        self.assertEqual(fallback["peak_engine_textures_mib"], 104.5)
        self.assertEqual(fallback["draw_pipeline_compilations"], "")
        scenario.update(pipeline_compilations={"draw": 0})
        sampled, = runner.combine(report, [], [])
        self.assertEqual(sampled["draw_pipeline_compilations"], 0)

    @unittest.skipUnless(sys.platform in ("linux", "win32"), "Unsupported counters")
    def test_process_reader(self):
        notes = []
        with subprocess.Popen([sys.executable, "-c", "from time import sleep; sleep(1.2)"]) as child:
            samples = runner.cpu_samples(child, notes)
            self.assertEqual(child.wait(), 0)
        self.assertFalse(notes)
        self.assertGreater(len(samples), 0)
        self.assertGreater(samples[0]["resident_mib"], 0.)
        self.assertGreaterEqual(samples[0]["cores"], 0.)


if __name__ == "__main__":
    unittest.main()

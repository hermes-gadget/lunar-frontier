"""Regression cases for asynchronous saves from the exported game."""
from pathlib import Path
import os
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from probe_linux import atlas_open, menu_open, save_from_window, scan_open


class WindowSamples(unittest.TestCase):
    def test_scan_requires_focus_controls_under_the_return(self):
        plate, teal, text = bytes((21, 32, 36)), bytes((57, 110, 93)), bytes((62, 70, 71))
        frame = bytearray((96 * 54) * 3)

        def paint(x, y, length, color):
            i = (y * 96 + x) * 3
            frame[i:i + length * 3] = color * length

        self.assertFalse(scan_open(frame))
        paint(3, 8, 14, teal)  # The objective still offers to scan.
        paint(32, 6, 12, teal)
        paint(75, 7, 17, text)  # Quick-save notice.
        self.assertFalse(scan_open(frame))
        paint(32, 10, 29, plate)
        paint(32, 11, 29, plate)
        self.assertFalse(scan_open(frame))  # A bearing with no actions.
        paint(33, 11, 15, text)
        self.assertTrue(scan_open(frame))
        paint(32, 6, 12, plate)
        self.assertFalse(scan_open(frame))
        self.assertFalse(scan_open(teal * (96 * 54)))

    def test_empty_workbench_has_no_batch_button(self):
        shade = bytes([24, 36, 40])
        panel = shade * 4300 + bytes((96 * 54 - 4300) * 3)
        self.assertTrue(menu_open(panel))
        self.assertFalse(atlas_open(panel))

    def test_field_instruments_are_not_a_window(self):
        partial = bytes([24, 36, 40]) * 1400 + bytes((96 * 54 - 1400) * 3)
        self.assertFalse(menu_open(partial))
        self.assertFalse(atlas_open(partial))

    def test_atlas_requires_the_marker_and_the_heading(self):
        light = bytes([230, 229, 218])
        orange = bytes([254, 118, 61])
        header = (light * 96) * 4
        base = bytes(96 * 3)
        rest = bytes(96 * 49 * 3)
        self.assertFalse(atlas_open(base + header + rest))
        self.assertTrue(atlas_open(base + (light + orange * 3 + light * 92) * 4 + rest))

    def test_atlas_under_a_live_suit_alarm(self):
        # The banner can cover most of the heading. The map tile,
        # separate alert and pale right rim are still visible.
        dark = bytes([22, 33, 38])
        light = bytes([230, 229, 218])
        orange = bytes([254, 118, 61])

        def frame(symbol, warning, rim):
            row = dark + symbol * 4 + warning * 5 + dark * 83 + rim * 3
            return dark * 96 + row * 4 + dark * (96 * 49)

        self.assertTrue(atlas_open(frame(orange, orange, light)))
        self.assertFalse(atlas_open(frame(dark, orange, light)))
        self.assertFalse(atlas_open(frame(orange, dark, light)))
        self.assertFalse(atlas_open(frame(orange, orange, dark)))


class ProbeSave(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        self.path = Path(root.name) / "quick.lfc"
        self.actions = []

    def write(self, second, size=70):
        self.path.write_bytes(bytes(size))
        os.utime(self.path, (second, second))
        return self.path.stat().st_mtime_ns

    def poll(self, check, label, timeout):
        self.assertEqual(label, "quick-save")
        for _ in range(5):
            if check():
                return
        self.fail("Save not detected")

    def test_previous_repeat_cannot_satisfy_post_flight_save(self):
        first = self.write(5)
        self.write(6)  # Second F5 queued during loading, before take-off.

        def key(symbol, delay):
            self.actions.append(symbol)
            if len(self.actions) == 2:
                self.write(115)  # The game now accepts saving in free play.

        actual = save_from_window(self.path, key, self.poll, first)
        self.assertEqual(actual, 115_000_000_000)
        self.assertEqual(self.actions, ["F5", "F5"])

    def test_missing_then_partial(self):
        def key(symbol, delay):
            self.actions.append(symbol)
            if len(self.actions) == 1:
                self.write(1, 20)
            else:
                self.write(2)

        self.assertEqual(save_from_window(self.path, key, self.poll), 2_000_000_000)
        self.assertEqual(self.actions, ["F5", "F5"])

    def test_same_file_is_not_confirmation(self):
        stamp = self.write(4)

        def retry(check, label, timeout):
            self.assertFalse(check())
            self.assertFalse(check())
            raise TimeoutError(label)

        def key(symbol, delay):
            self.actions.append(symbol)

        with self.assertRaisesRegex(TimeoutError, "quick-save"):
            save_from_window(self.path, key, retry, stamp)
        self.assertEqual(self.actions, ["F5", "F5"])


if __name__ == "__main__":
    unittest.main()

#!/usr/bin/env python3
"""A cold reimport may change node IDs, but no game data may be ignored."""
import hashlib
import io
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import compare_packs as packs
import package


def scene(a=10, b=11, name=b"Hearth", count=2):
    fields = struct.pack("<II", 5, 11) + b"node_count\0" + struct.pack("<II", 3, count)
    fields += struct.pack("<II", 5, 9) + b"node_ids\0" + struct.pack("<4I", 32, 2, a, b)
    fields += struct.pack("<II", 5, 11) + b"conn_count\0" + struct.pack("<II", 3, 0)
    return b"RSRC" + name + fields + b"RSRC"


def pack(data, path=b"test.scn", corrupt=False):
    offset = 112
    header = struct.pack("<4s5I2Q", b"GDPC", 4, 4, 8, 0, 2, offset, offset + len(data))
    table = struct.pack("<2I", 1, len(path)) + path
    digest = bytes(16) if corrupt else hashlib.md5(data, usedforsecurity=False).digest()
    table += struct.pack("<QQ16sI", 0, len(data), digest, 0)
    return io.BytesIO(header.ljust(offset, b"\0") + data + table)


class Comparison(unittest.TestCase):
    def test_raw_data_matches_source(self):
        with tempfile.TemporaryDirectory() as temp, mock.patch.object(package, "ROOT", Path(temp)):
            (Path(temp) / "assets").mkdir()
            for name in ("assets/chart.lfh", "assets/reference.json"):
                with self.subTest(name=name):
                    path = Path(temp) / name
                    data = b'{"data":2}'
                    path.write_bytes(data)
                    resources = ["res://scenes/main.tscn", "res://" + name]
                    other = b'{"data":1}'
                    self.assertEqual(package.audit_data(pack(data, name.encode()), resources), (1, len(data)))
                    with self.assertRaisesRegex(ValueError, "differs in " + name):
                        package.audit_data(pack(other, name.encode()), resources)
                    with self.assertRaisesRegex(ValueError, "length mismatch"):
                        package.audit_data(pack(data[:-1], name.encode()), resources)
                    with self.assertRaisesRegex(ValueError, "checksum"):
                        package.audit_data(pack(data, name.encode(), corrupt=True), resources)
                    with self.assertRaisesRegex(ValueError, "file set"):
                        package.audit_data(pack(data, name.encode()), [])
                    with self.assertRaisesRegex(ValueError, "file set"):
                        package.audit_data(pack(scene()), resources)

    def test_same_export(self):
        self.assertEqual(packs.compare(pack(scene()), pack(scene())), (1, 0, 0))

    def test_new_ids(self):
        self.assertEqual(packs.compare(pack(scene()), pack(scene(48, 88))), (1, 1, 2))

    def test_real_differences(self):
        for changed in [scene(name=b"Beacon"), scene(count=3), scene(24, 24),
                        scene(48, 88)[:-4] + b"extraRSRC", scene().replace(b"node_ids", b"node_map")]:
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                packs.compare(pack(scene()), pack(changed))

    def test_other_resources_and_paths(self):
        with self.assertRaisesRegex(ValueError, "Different resource"):
            packs.compare(pack(scene(), b"text"), pack(scene(9), b"text"))
        with self.assertRaisesRegex(ValueError, "file sets"):
            packs.compare(pack(scene()), pack(scene(), b"replaced.scn"))

    def test_bad_checksums_and_truncation(self):
        with self.assertRaisesRegex(ValueError, "checksum"):
            packs.compare(pack(scene()), pack(scene(), corrupt=True))
        with self.assertRaisesRegex(ValueError, "block table"):
            packs.scene(b"RSCC" + struct.pack("<4I", 2, 4096, 7, 16) + b"RSCC")


if __name__ == "__main__":
    unittest.main()

"""Conservative visibility bounds derived from the shipped relief samples."""

from pathlib import Path
import zlib

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/frontier_geo"


def heights(name):
    return np.frombuffer(zlib.decompress((OUT / (name + ".lfh")).read_bytes()), dtype="<f2")


def bake():
    # Bilinear interpolation never exceeds the maximum of the four corners.
    # Include the shared edge and the maximum of the repeating fine relief.
    base = heights("massif").reshape(4001, 4001)
    tile = np.lib.stride_tricks.sliding_window_view(base, (9, 9))[::8, ::8]
    high = tile.max(axis=(2, 3)).astype("<f4") + float(heights("drift").max())
    high = np.ceil(high * 4) / 4
    wide = high.reshape(125, 4, 125, 4).max(axis=(1, 3))
    wide = np.lib.stride_tricks.sliding_window_view(np.pad(wide, 1, mode="edge"), (3, 3))
    wide = wide.max(axis=(2, 3))
    values = np.concatenate([high.ravel(), wide.ravel()]).astype("<f4")
    assert values.size == 265625 and np.isfinite(values).all()
    (OUT / "skyline.lfh").write_bytes(zlib.compress(values.tobytes(), 9))


if __name__ == "__main__":
    bake()

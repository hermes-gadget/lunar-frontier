"""Bake approximate travel distances to fixed polar landmarks for route search.

Run after region.py with Python 3 and NumPy. Scoring prefers gentle benches over
steep crater walls. The player still needs to reckon with rocks, their own
settlement and the haul vehicle's actual radius and clearance in the game.
"""
from heapq import heappop, heappush
from pathlib import Path
import zlib
import numpy as np

ROOT = Path(__file__).resolve().parents[2] / "assets/terrain"
SIZE = 6145
ORIGIN = SIZE // 2
LIMIT = 3000
STEP = 8
WIDTH = 1 + LIMIT * 2 // STEP
SITES = [(0, 0), (-583, -705), (-1180, -485), (1300, -1430),
         (-1850, 1730), (1370, 850)]
BLOCK = 65535


def weights():
    raw = b"".join(zlib.decompress((ROOT / f"polar_{i}.lfh").read_bytes()) for i in range(4))
    field = np.frombuffer(raw, dtype="<f2").reshape(SIZE, SIZE)
    # Evaluate gradients at 2 metre spacing with the same 4 m chord used
    # for local planning. Only this pass needs the full resolution chart.
    lo = ORIGIN - LIMIT - STEP
    hi = ORIGIN + LIMIT + STEP + 1
    area = field[lo - 2:hi + 2:2, lo - 2:hi + 2:2].astype("f")
    slope = ((area[1:-1, 2:] - area[1:-1, :-2]) ** 2 +
             (area[2:, 1:-1] - area[:-2, 1:-1]) ** 2) / 16
    cost = 1 + slope * (5 + 92 * slope)
    cost[slope > .415 ** 2] = 1e5
    base = np.arange(WIDTH) * (STEP // 2) + STEP // 2
    result = {}
    for dx, dz in [(1, 0), (0, 1), (-1, 1), (1, 1)]:
        target = dz * WIDTH + dx
        edge = np.zeros((WIDTH, WIDTH), "f")
        for i, weight in enumerate([1, 2, 2, 2, 1]):
            edge += cost[np.ix_(base + dz * i, base + dx * i)] * weight
        edge *= np.hypot(dx, dz) * STEP / 8
        if dz:
            edge[-1] = 1e5
        if dx:
            edge[:, -1 if dx > 0 else 0] = 1e5
        result[target] = edge.ravel().tolist()
        result[-target] = np.roll(edge.ravel(), target).tolist()
    return result


def solve(point, costs):
    x, z = point
    x = round((LIMIT + x) / STEP)
    z = round((LIMIT + z) / STEP)
    source = z * WIDTH + x
    score = [float(BLOCK)] * (WIDTH * WIDTH)
    todo = [(0., source)]
    score[source] = 0.
    while todo:
        total, index = heappop(todo)
        if total > score[index]:
            continue
        for offset, data in costs.items():
            value = total + data[index]
            if value >= BLOCK:
                continue
            other = index + offset
            if value < score[other]:
                score[other] = value
                heappush(todo, (value, other))
    print(point, "landmark reaches", sum(v < BLOCK for v in score), "cells", flush=True)
    return np.asarray(score).round().astype("<u2")


def main():
    costs = weights()
    result = np.stack([solve(p, costs) for p in SITES], axis=-1)
    packed = zlib.compress(result.tobytes(), 9)
    (ROOT / "traverse.lfh").write_bytes(packed)
    print(len(packed), "bytes")


if __name__ == "__main__":
    main()

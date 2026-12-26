#!/usr/bin/env python3
"""Check the camera against the moving Tern body in raw frames and edited films."""
import argparse
from pathlib import Path

import cv2
import numpy as np

if __package__:
    from . import showcase, teaser, trailer
else:
    import showcase, teaser, trailer

cv2.setNumThreads(1)
SIZE = (640, 360)


def source(path, first, end):
    if path.is_dir():
        for n in range(first, end):
            frame = cv2.imread(str(path / f"tern_{n:05d}.png"))
            if frame is None:
                raise ValueError(f"Unable to read frame {n}")
            yield frame
        return
    video = cv2.VideoCapture(str(path), cv2.CAP_FFMPEG, [cv2.CAP_PROP_N_THREADS, 1])
    try:
        if video.get(cv2.CAP_PROP_FPS) != 30 or not video.set(cv2.CAP_PROP_POS_FRAMES, first):
            raise ValueError(f"Expected a 30 fps edit at {path}")
        for n in range(first, end):
            ok, frame = video.read()
            if not ok:
                raise ValueError(f"Failed to decode frame {n} at {path}")
            yield frame
    finally:
        video.release()


def track(a, b):
    # Avoid the passing terrain and rotating tyres. Estimate translation
    # at the centre, allowing a slow push in, yaw or lens adjustment.
    roi = np.zeros_like(a)
    roi[120:238, 207:433] = 255
    points = cv2.goodFeaturesToTrack(a, 175, .008, 5, mask=roi)
    if points is None:
        raise ValueError("No features on vehicle")
    match, found, err = cv2.calcOpticalFlowPyrLK(a, b, points, None)
    keep = (found[:, 0] != 0) & (err[:, 0] < 40)
    if keep.sum() < 8:
        raise ValueError("Could not follow the hauler")
    pose, inliers = cv2.estimateAffinePartial2D(points[keep, 0], match[keep, 0])
    if pose is None or inliers.sum() < 8:
        raise ValueError("Could not resolve camera motion")
    return pose @ np.array([320, 180, 1]) - [320, 180]


def inspect(path, first, end):
    prev, shifts = None, []
    for frame in source(path, first, end):
        current = cv2.cvtColor(cv2.resize(frame, SIZE, interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2GRAY)
        if prev is not None:
            shifts.append(track(prev, current))
        prev = current
    movement = np.linalg.norm(np.array(shifts), axis=1)
    jumps = np.where(movement > 10.)[0] + first + 1
    print(f"{path.name} {first}–{end-1}  {len(shifts)} transitions  "
          f"peak {movement.max():.2f} px at {first+1+movement.argmax()}  "
          f"jumps {len(jumps)} {jumps.tolist()}", flush=True)
    return len(jumps) == 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("frames", "ignition", "recut", "trailer", "showcase"):
        parser.add_argument("--" + key, type=Path)
    args = parser.parse_args()
    tests = []
    if args.frames:
        tests.append((args.frames, 535, 685))
    for path, cut in ((args.ignition, teaser.CUT), (args.recut, teaser.RECUT)):
        if not path:
            continue
        # Contiguous shots must also track across changes of crop.
        for i, shot in enumerate(cut):
            if shot.take != "tern":
                continue
            end = cut[i+1].frame if i+1 < len(cut) else teaser.TITLE
            if tests and (tests[-1][0], tests[-1][2]) == (path, shot.frame):
                tests[-1] = (path, tests[-1][1], end)
            else:
                tests.append((path, shot.frame, end))
    if args.trailer:
        tests.append((args.trailer, round(trailer.START["truck"] * 30), round(trailer.START["lift"] * 30)))
    if args.showcase:
        tests.append((args.showcase, round(showcase.cue("tern") * 30), round(showcase.cue("rail") * 30)))
    if not tests:
        parser.error("Select the frames directory or an edited film")
    results = [inspect(*test) for test in tests]
    raise SystemExit(0 if all(results) else 1)


if __name__ == "__main__":
    main()

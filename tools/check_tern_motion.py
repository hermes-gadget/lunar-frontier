#!/usr/bin/env python3
"""Check the camera against the moving Tern body in raw frames and edited films."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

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


def verify_movie(path, frames, writer, embedded):
    """Check the whole timeline, including the parts outside the camera test."""
    def probe(*args):
        return subprocess.check_output(["ffprobe", "-v", "error", *args, str(path)], text=True)

    info = json.loads(probe("-show_entries",
                            "stream=codec_name,width,height,avg_frame_rate,nb_frames,pix_fmt,"
                            "channels,sample_rate,duration:stream_tags=language", "-of", "json"))
    video, audio, *other = info["streams"]
    if (video["codec_name"], video["width"], video["height"], video["avg_frame_rate"],
            int(video["nb_frames"]), video["pix_fmt"]) != ("h264", 1920, 1080, "30/1", frames, "yuv420p"):
        raise ValueError(f"Unexpected video format or length in {path}")
    if (audio["codec_name"], audio["channels"], audio["sample_rate"]) != ("aac", 2, "48000"):
        raise ValueError(f"Expected stereo AAC at 48 kHz in {path}")
    if any(abs(float(s["duration"]) - frames / 30) >= 1 / 30 for s in (video, audio)):
        raise ValueError(f"Picture or soundtrack duration differs from the edit in {path}")
    # B-frames can be stored out of presentation order.
    times = probe("-select_streams", "v:0", "-show_entries", "packet=pts_time", "-of", "csv=p=0")
    pts = sorted(float(t.split(",")[0]) for t in times.splitlines() if t)
    if len(pts) != frames or any(abs(t-i/30) > 1e-5 for i, t in enumerate(pts)):
        raise ValueError(f"Missing, duplicated or irregular presentation time in {path}")

    ffmpeg = ["ffmpeg", "-v", "error", "-nostdin", "-xerror", "-threads", "2", "-i", str(path)]
    subprocess.run(ffmpeg + ["-map", "0:v:0", "-map", "0:a:0", "-f", "null", "-"], check=True)
    if embedded:
        if len(other) != 1 or other[0]["codec_name"] != "mov_text" or other[0]["tags"]["language"] != "eng":
            raise ValueError(f"Missing English caption track in {path}")
        actual = subprocess.check_output(ffmpeg + ["-map", "0:s:0", "-f", "srt", "-"], text=True)
    else:
        actual = path.with_suffix(".en.srt").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as folder:
        expected = Path(folder) / "radio.srt"
        writer(expected)
        if actual.strip() != expected.read_text(encoding="utf-8").strip():
            raise ValueError(f"Radio caption text or timing differs from the edit in {path}")
    print(f"{path.name} decoded all {frames} frames, stereo mix and {actual.count('-->')} radio cues", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("frames", "ignition", "recut", "trailer", "showcase"):
        parser.add_argument("--" + key, type=Path)
    parser.add_argument("--decode", action="store_true",
                        help="Also verify every video timestamp, decode picture and audio, and match radio captions")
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
    if args.decode:
        if not any((args.ignition, args.recut, args.trailer, args.showcase)):
            parser.error("--decode requires an edited film")
        for path, count, writer, embedded in (
            (args.ignition, teaser.TOTAL, teaser.captions, False),
            (args.recut, teaser.TOTAL, teaser.captions, False),
            (args.trailer, trailer.TOTAL, trailer.captions, True),
            (args.showcase, showcase.FRAMES, showcase.captions, True),
        ):
            if path:
                verify_movie(path, count, writer, embedded)
    raise SystemExit(0 if all(results) else 1)


if __name__ == "__main__":
    main()

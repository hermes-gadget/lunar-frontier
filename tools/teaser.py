#!/usr/bin/env python3
"""Build Ignition, the 150 bpm gameplay teaser, from the showcase captures.

    python3 tools/teaser.py /tmp/lf-reel/frames
    python3 tools/teaser.py /tmp/lf-reel/frames --recut

Uses FFmpeg, OpenCV, NumPy and Pillow. The score and accents in art/marketing
were made for this cut. The rest comes from the game, including the radio.
"""
import argparse
from dataclasses import dataclass
import math
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

if __package__:
    from .trailer import FPS, RATE, SIZE, IDENTITY, ROOT, audio_source, ease, patch
else:
    from trailer import FPS, RATE, SIZE, IDENTITY, ROOT, audio_source, ease, patch

cv2.setNumThreads(1)
MARKETING = ROOT / "art/marketing"
W, H = SIZE
FULL = (960, 540, 1.)
TITLE = round(33.6 * FPS)
TOTAL = round(36.8 * FPS)
# A small midtone lift keeps dark equipment legible through video compression.
VALUES = np.arange(256, dtype=np.float32)
LIFT = np.rint(VALUES + 6 * np.sin(VALUES * (np.pi / 255))).astype(np.uint8)


@dataclass(frozen=True)
class Shot:
    at: float
    take: str
    first: int
    last: int
    # Camera centre in pixels, then magnification. Full frames retain the HUD.
    start: tuple = FULL
    finish: tuple = FULL
    number: str = ""

    @property
    def frame(self):
        return round(self.at * FPS)


# Twelve frames per quarter note. Inserts pick out the double kicks and the
# three-beat fills. Non-overlapping source ranges keep the montage moving.
CUT = [
    Shot(0., "ignition", 480, 501, (820, 444, 1.57), (770, 435, 1.68), "3"),
    Shot(.6, "ignition", 87, 92, (960, 674, 1.72), (960, 696, 1.94)),
    Shot(.8, "ignition", 571, 591, (749, 433, 1.77), (780, 423, 1.61), "2"),
    Shot(1.4, "crossing", 300, 305, (851, 760, 2.10), (895, 756, 2.2)),
    Shot(1.6, "ignition", 602, 630, (734, 452, 1.73), (764, 493, 2.04), "1"),
    Shot(2.4, "hatch", 22, 37, (1077, 554, 1.55), (1030, 534, 1.46)),
    Shot(2.8, "hatch", 39, 56, (960, 539, 1.52), (960, 530, 1.68)),
    Shot(3.2, "hatch", 57, 95, (960, 530, 1.68), (960, 546, 1.48)),
    Shot(4., "ramp", 22, 146),
    Shot(5.6, "crane", 64, 157),
    Shot(6.4, "hearth", 1, 34),
    Shot(7.4, "hearth", 44, 57, (870, 527, 1.8), (881, 530, 1.94)),
    Shot(7.6, "hearth", 70, 137, (881, 530, 1.94), (817, 530, 1.73)),
    Shot(8., "hearth", 141, 188),
    Shot(8.8, "construction", 135, 160),
    Shot(9.6, "crossing", 309, 398),
    Shot(10.6, "crossing", 399, 406, (849, 754, 2.1), (853, 765, 2.21)),
    Shot(10.8, "crossing", 407, 447, (853, 765, 2.21), (937, 758, 1.84)),
    Shot(11.2, "crossing", 951, 998),
    Shot(12.2, "crossing", 999, 1041, (979, 556, 1.66), (955, 549, 1.74)),
    Shot(12.8, "ice", 185, 237, (942, 550, 1.14), FULL),
    Shot(13.8, "ice", 245, 279, (1035, 588, 1.55), (943, 644, 1.72)),
    Shot(14.4, "rail", 185, 232, (985, 540, 1.05), (901, 532, 1.13)),
    # A continuous 1:1 tracking pass. The crop reaches each beat with zero
    # velocity, keeping the wheels and payload in one unbroken movement.
    Shot(16., "tern", 535, 570, FULL, (962, 552, 1.09)),
    Shot(17.2, "tern", 571, 606, (962, 552, 1.09), (968, 581, 1.22)),
    Shot(18.4, "tern", 607, 630, (968, 581, 1.22), (978, 551, 1.32)),
    Shot(19.2, "ignition", 47, 86, (960, 576, 1.28), (960, 586, 1.48)),
    Shot(20., "ignition", 93, 134, (960, 580, 1.39), (960, 513, 1.18)),
    Shot(20.8, "ignition", 502, 552, (960, 410, 1.48), (960, 441, 1.87)),
    Shot(21.6, "black", 0, 0),
    Shot(22., "ignition", 634, 653, (903, 598, 2.19), (909, 590, 2.1)),
    Shot(22.4, "ignition", 654, 680, (917, 457, 1.52), (948, 448, 1.43)),
    Shot(23.2, "ignition", 681, 718, (948, 448, 1.43), (955, 538, 1.19)),
    Shot(24.4, "ignition", 771, 803, (963, 548, 1.23), (963, 509, 1.36)),
    Shot(25.4, "ignition", 835, 911, (960, 549, 1.31), (960, 542, 1.16)),
    Shot(27.8, "rail", 233, 318, (893, 543, 1.17), FULL),
    Shot(28.6, "tern", 655, 684),
    Shot(29.6, "ignition", 1106, 1194, (1034, 542, 1.25), (968, 542, 1.18)),
    Shot(32.2, "crossing", 1042, 1079, (965, 520, 1.51), (982, 535, 1.64)),
    Shot(32.5, "ignition", 135, 148, (954, 586, 1.48), (964, 595, 1.65)),
    # Push into the stationary stencil after the interaction prompt clears.
    Shot(32.8, "hatch", 20, 21, (936, 542, 1.53), (814, 507, 2.53)),
]

# Alternate industrial montage. Both edits use the corrected Tern tracking
# camera. Only these two windows change. Score, radio and timestamps match.
RECUT = sorted([s for s in CUT if s.take != "tern"] + [
    Shot(16., "tern", 535, 558),
    Shot(16.8, "rail", 319, 332, (967, 529, 1.11), (963, 517, 1.22)),
    Shot(17.2, "crane", 1, 62, (937, 542, 1.44), (1014, 554, 1.56)),
    Shot(18.4, "glass", 2170, 2193),
    Shot(28.6, "ice", 280, 309, (967, 555, 1.10), FULL),
], key=lambda shot: shot.frame)


def reframe(image, pose):
    if pose == FULL:
        return image
    x, y, scale = pose
    x = min(W - W / (2 * scale), max(x, W / (2 * scale)))
    y = min(H - H / (2 * scale), max(y, H / (2 * scale)))
    matrix = np.array([[scale, 0., W / 2 - scale * x],
                       [0., scale, H / 2 - scale * y]])
    return cv2.warpAffine(image, matrix, SIZE, flags=cv2.INTER_CUBIC,
                          borderMode=cv2.BORDER_REPLICATE)


def slates():
    font = ImageFont.truetype(str(IDENTITY / "meridian.ttf"), 358)
    labels = {}
    for number in "321":
        alpha = Image.new("L", (370, 308))
        draw = ImageDraw.Draw(alpha)
        draw.text((185, 146), number, font=font, fill=255, anchor="mm")
        labels[number] = np.array(alpha)[:, :, None].astype(np.float32) / 255
    return labels


def shot_frame(folder, shot, step, duration, labels):
    if shot.take == "black":
        return np.zeros((H, W, 3), np.uint8)
    t = step / max(1, duration - 1)
    index = round(shot.first + t * (shot.last - shot.first))
    path = folder / f"{shot.take}_{index:05d}.png"
    # Captures can be refreshed while cutting. Never pass on an incomplete PNG.
    for _ in range(4):
        image = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if image is not None:
            break
        time.sleep(.8)
    if image is None or image.shape != (H, W, 3):
        raise ValueError(f"Missing or invalid frame: {path}")
    if shot.take == "tern":
        if duration != shot.last - shot.first + 1:
            raise ValueError("Tern tracking shots must retain 30 fps playback")
        phase = ease(t)
    elif shot.at == 32.8:
        phase = t ** 2
    else:
        phase = t * (.6 + .4 * (2 - t))
    pose = tuple(a + phase * (b - a) for a, b in zip(shot.start, shot.finish))
    image = cv2.LUT(reframe(image, pose), LIFT)
    if shot.number:
        label = labels[shot.number]
        block = image[386:694, 145:515]
        block[:] = (1. - label) * block + label * [232, 241, 242]
        image[688:701, 208:208 + round(244 * (1 - t))] = (30, 104, 255)
    return image


def wordmark():
    """High-resolution master for the moving end lockup."""
    mark = Image.new("RGB", (2180, 760))
    draw = ImageDraw.Draw(mark)
    face = ImageFont.truetype(str(IDENTITY / "meridian.ttf"), 360)
    for y, line in ((310, "LUNAR"), (663, "FRONTIER")):
        x = 0
        for letter in line:
            draw.text((x, y), letter, font=face, fill="#f2f1e8", anchor="ls")
            x += face.getlength(letter) + 18
    draw.rectangle((1500, 168, mark.getbbox()[2] - 1, 195), fill="#ff681e")
    return cv2.cvtColor(np.array(mark.crop(mark.getbbox())), cv2.COLOR_RGB2BGR)


def end_card():
    # Match the last frame's 400 px Shearwater stencil exactly, then punch
    # the insignia across on the final accents, revealing the wordmark.
    words = wordmark()
    emblem = cv2.cvtColor(np.array(patch(500)), cv2.COLOR_RGB2BGR)
    duration = TOTAL - TITLE
    for i in range(duration):
        image = np.zeros((H, W, 3), np.uint8)
        open_up = ease((i - 4) / 13)
        scale = 1 + .04 * ease((i - 15) / 68)
        width = round((400 + 48 * math.sin(math.pi * min(i / 12, 1.))) * scale)
        x = round(W / 2 - 530 * open_up * scale)
        icon = cv2.resize(emblem, (width, round(width * emblem.shape[0] / emblem.shape[1])),
                          interpolation=cv2.INTER_AREA)
        left, top = x - width // 2, (H - icon.shape[0]) // 2
        image[top:top + icon.shape[0], left:left + width] = icon
        if open_up:
            w = round(948 * scale)
            line = cv2.resize(words, (w, round(w * words.shape[0] / words.shape[1])),
                              interpolation=cv2.INTER_AREA)
            start = x + width // 2 + round(112 * open_up * scale)
            end = start + round(w * open_up)
            top = (H - line.shape[0]) // 2
            image[top:top + line.shape[0], start:end] = line[:, :end - start]
        fade = ease((duration - 3 - i) / 13)
        if fade < 1:
            image = cv2.convertScaleAbs(image, alpha=fade)
        yield image


def marketing_track(name):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-threads", "1", "-filter_threads", "1",
        "-i", str(MARKETING / (name + ".flac")), "-ac", "2", "-ar", str(RATE),
        "-f", "f32le", "-",
    ])
    return np.frombuffer(raw, "<f4").reshape(-1, 2).copy()


def mix_audio(destination):
    """Use the dry vocal in the stop. Let the last score hit ring out."""
    mix = marketing_track("ignition")
    if len(mix) != TOTAL * RATE // FPS:
        raise ValueError("Expected the 36.8 second Ignition master")
    accents = marketing_track("impacts")
    # Score gain automation in dB, timed around Noor and the two big drops.
    levels = [
        (0., -7.5), (.55, -8.), (1.3, -5.), (2.2, -5.), (2.4, -3.),
        (3.18, -3.), (3.2, -4.), (3.78, -2.6), (12., -2.5), (15.9, -2.2),
        (16.43, -3.), (16.66, -8.8), (19.8, -8.8), (20.12, -2.9),
        (21.4, -2.7), (21.6, -14.), (22.34, -14.), (22.4, -3.4),
        (23.4, -2.6), (27.8, -2.), (32.2, -2.5), (33.55, -3.8),
        (33.98, -4.4), (34.27, -8.), (35.83, -7.), (36.8, -12.),
    ]
    for (lo, a), (hi, b) in zip(levels, levels[1:]):
        region = mix[round(lo * RATE):round(hi * RATE)]
        gain = np.linspace(a, b, len(region), endpoint=False, dtype=np.float32)
        region *= (10 ** (gain / 20))[:, None]

    def lay(clip, at, level, attack=.006, release=.045, pan=0.):
        # Match the selected excerpt's RMS and taper both boundaries, including
        # the individual words cut out of the recorded six-second countdown.
        start = round(at * RATE)
        data = clip[:len(mix) - start].copy()
        data *= 10 ** (level / 20) / max(1e-6, math.sqrt(float(np.mean(data ** 2))))
        for side, length in ((data, attack), (data[::-1], release)):
            n = min(len(side) // 2, round(length * RATE))
            side[:n] *= np.linspace(0., 1., n, dtype=np.float32)[:, None]
        if pan:
            drift = np.linspace(pan, -pan, len(data), dtype=np.float32)
            data[:, 0] *= np.sqrt(1. - drift)
            data[:, 1] *= np.sqrt(1. + drift)
        mix[start:start + len(data)] += data

    def fx(name, at, level, duration=0., **options):
        lay(audio_source(name, duration=duration), at, level, **options)

    def excerpt(track, lo, hi):
        return track[round(lo * RATE):round(hi * RATE)]

    hit = excerpt(accents, 0., 2.77)
    rush = excerpt(accents, 3.31, 4.19)
    rise = excerpt(accents, 5.82, 8.23)
    burn = excerpt(accents, 9.21, 14.58)
    voice = audio_source("radio/noor_start")
    for start, end, at in [(2.133, 2.699, .014), (3.317, 3.921, .82),
                           (4.529, 5.17, 1.604), (5.591, 6.606, 21.535)]:
        lay(excerpt(voice, start, end), at, -17.7)
    lay(hit, 0., -22.3, release=.55)
    fx("flight/dog", .377, -31)
    fx("flight/clamp", 1.231, -31)
    fx("effects/latch", 2.18, -26)
    fx("effects/pressure_release", 2.6, -28)
    lay(rush, 2.776, -24, pan=-.48)
    lay(hit, 3.17, -22.3, release=.65)
    fx("loops/suit", 3.18, -31, 3.4, release=.35)
    fx("effects/deck_1", 4.12, -30)
    fx("effects/deck_2", 4.94, -31)
    fx("effects/crane", 5.46, -25, 1.23, attack=.14, release=.18)
    fx("effects/submit", 7.28, -28)
    lay(rush, 7.27, -25, pan=.66)
    fx("flight/collar", 7.58, -32)
    fx("effects/lock", 8.55, -29)
    fx("loops/motor", 9.32, -22, 3.85, attack=.23, release=.45)
    fx("effects/regulator", 10.36, -32)
    lay(rush, 10.72, -26, pan=-.6)
    fx("loops/plant", 12.56, -23.4, 3.57, attack=.18, release=.4)
    fx("flight/valve", 13.58, -35)
    lay(rush, 14.706, -22., pan=.82)
    fx("loops/motor", 15.68, -27.8, 3.84, attack=.29, release=.42)
    fx("radio/noor_window", 16.56, -17.6)
    fx("flight/hoist", 18.9, -30, 2.56, release=.14)
    lay(rise, 19.239, -25., release=.068)
    fx("flight/clamp", 20.676, -32)
    lay(burn, 22.357, -20.3, attack=.03, release=.68)
    fx("flight/engine", 22.3, -25, 5.75, attack=.08, release=.49)
    lay(rush, 25.06, -25, pan=.61)
    fx("loops/plant", 27.63, -26, 1.1, attack=.2, release=.18)
    fx("loops/motor", 28.49, -24, 1.23, attack=.16, release=.26)
    lay(rush, 29.19, -23.5, pan=-.86)
    lay(rise, 31.274, -26)
    fx("flight/dog", 32.28, -31.5)
    fx("effects/latch", 32.57, -28.5)
    lay(hit, 33.572, -21.7, release=.81)
    lay(excerpt(audio_source("radio/noor_farewell"), 1.615, 3.15), 34.24, -18.8)

    # A soft knee catches only the shortest transients, with headroom for AAC.
    selected = np.abs(mix) > .55
    peaks = mix[selected]
    mix[selected] = np.sign(peaks) * (.55 + .205 * np.tanh((np.abs(peaks) - .55) / .205))
    mix.astype("<f4", copy=False).tofile(destination)


def sequence(folder, start, end, cut=CUT, tern_frames=None):
    labels = slates()
    for shot, after in zip(cut, [s.frame for s in cut[1:]] + [TITLE]):
        duration = after - shot.frame
        if duration < 1:
            raise ValueError(f"Invalid timing at {shot.at}")
        source = tern_frames if shot.take == "tern" and tern_frames else folder
        for step in range(max(0, start - shot.frame), min(end, after) - shot.frame):
            yield shot_frame(source, shot, step, duration, labels)
    if end == TOTAL:
        yield from end_card()


def encode_section(folder, work, start, end, cut=CUT, tern_frames=None):
    command = [
        "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-filter_threads", "1",
        "-f", "rawvideo", "-video_size", f"{W}x{H}", "-pix_fmt", "bgr24",
        "-framerate", str(FPS), "-threads", "1", "-i", "pipe:0",
        "-vf", "scale=out_color_matrix=bt709,format=yuv420p,unsharp=5:5:0.25:3:3:0",
        "-c:v", "libx264", "-preset", "fast", "-crf", "16", "-threads:v", "2",
        "-x264-params", "rc-lookahead=10:sync-lookahead=1", "-g", "48",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-y", "section.mp4",
    ]
    with subprocess.Popen(command, cwd=work, stdin=subprocess.PIPE) as encoder:
        for n, frame in enumerate(sequence(folder, start, end, cut, tern_frames), start + 1):
            encoder.stdin.write(memoryview(frame))
        encoder.stdin.close()
        if encoder.wait() or n != end:
            raise RuntimeError("Incomplete video export")
    (work / "section.mp4").replace(work / f"{start}.mp4")
    print(f"Encoded {end} of {TOTAL} frames", flush=True)


def encode(folder, work, recut=False, tern_frames=None):
    # Checkpoint on hard cuts. Only join finished sections, and encode audio
    # once over the complete timeline so there are no seams in the score.
    boundaries = [0, 120, 240, 384, 480, 600, 732, 834, 966, TOTAL]
    cut = RECUT if recut else CUT
    for start, end in zip(boundaries, boundaries[1:]):
        if not (work / f"{start}.mp4").is_file():
            encode_section(folder, work, start, end, cut, tern_frames)
    (work / "sections.txt").write_text("".join(
        f"file '{start}.mp4'\n" for start in boundaries[:-1]
    ), encoding="utf-8")
    mix_audio(work / "mix.raw")
    subprocess.run([
        "ffmpeg", "-v", "error", "-nostdin", "-xerror", "-threads", "1",
        "-f", "concat", "-i", "sections.txt",
        "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "mix.raw",
        "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "320k",
        "-movflags", "+faststart", "-metadata", "title=Lunar Frontier | Ignition" + (" Recut" if recut else ""),
        "-metadata:s:a:0", "language=eng", "-y", "ignition.mp4",
    ], cwd=work, check=True)


def captions(destination):
    """Sidecar captions keep the title and the countdown clear by default."""
    destination.write_text("""1
00:00:00,014 --> 00:00:02,400
Noor: Three. Two. One.

2
00:00:16,560 --> 00:00:19,880
Noor: We're in the launch window.
You have the controls.

3
00:00:21,535 --> 00:00:22,680
Noor: Ignition.

4
00:00:34,240 --> 00:00:35,940
Noor: See you on Mars.
""", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path, help="Showcase PNG capture directory")
    parser.add_argument("--recut", action="store_true", help="Use the alternate industrial montage")
    parser.add_argument("--tern-frames", type=Path, help="Separate directory of corrected Tern PNGs")
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    if args.out is None:
        name = "Lunar-Frontier-Ignition-Recut.mp4" if args.recut else "Lunar-Frontier-Ignition.mp4"
        args.out = ROOT / "dist" / name
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="ignition-") as tmp:
        work = Path(tmp)
        encode(args.frames.resolve(), work, args.recut, args.tern_frames)
        shutil.move(work / "ignition.mp4", args.out)
    captions(args.out.with_suffix(".en.srt"))
    print(f"{args.out} ({TOTAL / FPS:.2f}s)")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Capture the game at fixed ticks, then cut and mix a local 106 second film."""
import argparse
import os
from pathlib import Path
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
RATE = 48_000
FPS = 30
# Each tuple is a real-time excerpt, cut on a game frame at 30 fps.
CUT = [
    ("hatch", 0, 110), ("ramp", 4, 140), ("crane", 38, 120),
    ("hearth", 0, 178), ("scan", 0, 156), ("loadout", 0, 108),
    ("crossing", 325, 122), ("crossing", 950, 130),
    ("ice", 185, 126), ("tern", 535, 150), ("rail", 175, 158),
    ("glass", 2170, 112), ("wires", 60, 86), ("reactor", 30, 114),
    ("yard", 140, 118), ("habitat", 185, 66), ("watch", 267, 109),
    ("ignition", 47, 102), ("ignition", 480, 113), ("ignition", 593, 126),
    ("ignition", 771, 141), ("ignition", 1106, 89), ("ignition", 1595, 173),
    ("ignition", 2135, 93), ("ignition", 2460, 120), ("ignition", 2895, 120),
]
FRAMES = sum(size for _, _, size in CUT)
assert FRAMES == 106 * FPS

# The short cuts use extra head and tail frames and one separate mast shot.
# Keep the first/last frame of each dolly identical across all deliveries.
RUSHES = [
    ("hatch", 0, 130), ("ramp", 4, 152), ("crane", 0, 158),
    ("hearth", 0, 190), ("construction", 135, 156),
    ("crossing", 300, 148), ("crossing", 950, 130),
    *[clip for clip in CUT if clip[0] not in {"hatch", "ramp", "crane", "hearth", "crossing"}],
]


def cue(take: str, frame=0) -> float:
    """Translate a frame from a take to seconds on the edit timeline."""
    cursor = 0
    for name, first, length in CUT:
        if name == take and (frame == 0 or first <= frame < first + length):
            return (cursor + (frame - first if frame else 0)) / FPS
        cursor += length
    raise ValueError(f"No shot for {take}/{frame}")


RADIO = [
    ("noor_start", cue("ignition", 480), 6.61, "Noor: Guide arms clear. Three. Two. One. Ignition."),
    ("noor_dock", cue("ignition", 1747), 3.93, "Noor: Capture confirmed. Both propellant lines are green."),
    ("sam_burn", cue("ignition", 2553), 1.05, "Sam: Would you look at that."),
    ("noor_farewell", cue("ignition", 2911), 3.15, "Noor: Safe travels. See you on Mars."),
]


def captions(destination: Path) -> None:
    def mark(seconds):
        whole, millis = divmod(round(1000 * seconds), 1000)
        return f"00:{whole // 60:02d}:{whole % 60:02d},{millis:03d}"
    destination.write_text("".join(
        f"{i}\n{mark(at)} --> {mark(at + length)}\n{text}\n\n"
        for i, (_, at, length, text) in enumerate(RADIO, 1)
    ), encoding="utf-8")


def valid_png(path: Path) -> bool:
    if not path.is_file() or path.stat().st_size < 10000:
        return False
    with path.open("rb") as stream:
        header = stream.read(24)
        stream.seek(-8, 2)
        return (header[0:8] == b"\x89PNG\r\n\x1a\n"
                and struct.unpack(">II", header[16:24]) == (1920, 1080)
                and stream.read(4) == b"IEND")


def frames(folder: Path, capture: bool, cuts=CUT) -> list[Path]:
    result = []
    for take, start, count in cuts:
        paths = [folder / f"{take}_{i:05d}.png" for i in range(start, start + count)]
        missing = [path for path in paths if not valid_png(path)]
        if missing and capture:
            log = folder / f"{take}-{start}.log"
            # Reuse the completed prefix. Replay motion from the start so
            # dolly timing, game inputs and the vehicle pose remain unchanged.
            render_from = start + paths.index(missing[0])
            print(f"Rendering {take} from {render_from} through {start+count-1}", flush=True)
            env = dict(os.environ, LF_TRIAL="tests/visual/showcase.gd", LF_SIZE="1920x1080")
            env.pop("LF_PROFILE", None)
            with log.open("w") as stream:
                code = subprocess.call([
                    "tools/replay.sh", str(folder), "--quality=high", f"--take={take}",
                    f"--start={start}", f"--length={count}", f"--render-from={render_from}",
                ], cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
            transcript = log.read_text(errors="replace")
            if (code or "Errors 0" not in transcript or "ERROR:" in transcript):
                raise SystemExit(f"Review {log}")
            missing = [path for path in paths if not valid_png(path)]
        if missing:
            raise SystemExit(f"Missing or invalid frame {missing[0]}")
        result.extend(paths)
    return result


def soundtrack(destination: Path) -> None:
    import numpy as np
    n = FRAMES * RATE // FPS
    mix = np.zeros((n, 2), dtype=np.float32)
    duck = np.ones(n, dtype=np.float32)

    def add(clip, moment, level, length=0., blend=.025, pitch=1.):
        source = ROOT / "assets/audio" / (clip + (".wav" if clip.startswith("effects/") else ".ogg"))
        buf = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i", str(source),
                                       "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"])
        data = np.frombuffer(buf, np.float32).reshape(-1, 2)
        if pitch != 1.:
            data = data[np.arange(0, len(data), pitch).astype(int)]
        at = round(moment * RATE)
        size = min(n - at, round(length * RATE) if length else len(data))
        if size > len(data):
            data = np.tile(data, (1 + size // len(data), 1))
        data = data[:size] * (level / max(.05, float(np.abs(data).max())))
        ramp = min(size // 2, round(blend * RATE))
        env = np.linspace(0., 1., ramp, dtype=np.float32)[:, None]
        data[:ramp] *= env
        data[-ramp:] *= env[::-1]
        if clip.startswith("radio/"):
            lo, hi = max(at - RATE // 4, 0), min(at + size + RATE // 2, n)
            duck[lo:at] = np.minimum(duck[lo:at], np.linspace(1., .37, at - lo))
            duck[at:at+size] = .37
            duck[at+size:hi] = np.minimum(duck[at+size:hi], np.linspace(.37, 1., hi - at - size))
        if clip.startswith("music/"):
            data *= duck[:size, None]
        mix[at:at+size] += data

    add("loops/suit", 0., .095, cue("loadout"), .4)
    add("effects/latch", .63, .30)
    add("effects/pressure_release", .72, .28)
    for index in range(6):
        add(f"effects/deck_{index % 3 + 1}", cue("ramp") + .3 + index * .76, .12)
    add("effects/crane", cue("crane"), .24)
    add("effects/submit", cue("hearth") + 1.1, .17)
    add("effects/submit", cue("scan") + .3, .11)
    for after, pitch, peak in [(0., 1.12, .19), (.88, 1.23, .15), (1.31, 1.06, .10), (1.93, .89, .063)]:
        add("effects/scan", cue("scan") + 2.25 + after, peak, pitch=pitch)
    add("effects/submit", cue("loadout") + 1.55, .16)
    add("loops/motor", cue("crossing"), .23, cue("ice") - cue("crossing"), .5)
    add("loops/plant", cue("ice"), .16, cue("habitat") - cue("ice"), .5)
    add("loops/motor", cue("tern"), .15, cue("rail") - cue("tern"), .5)
    add("loops/cabin", cue("habitat"), .18, cue("ignition", 480) - cue("habitat"), .5)
    # Noor walks a 32-frame cycle. Align the metal deck transients,
    # including the lead-in before the first impact on each recording.
    for i, level in enumerate((.045, .052, .061, .072, .074, .064)):
        step = i % 3
        strike = cue("watch", 279 + 16 * i)
        add(f"effects/deck_{step + 1}", strike - (.108, .106, .122)[step], level)
    add("flight/hoist", cue("ignition"), .22, 3.35, .1)
    add("flight/clamp", cue("ignition", 638), .23)
    add("flight/engine", cue("ignition", 654), .31, 6.65, .19)
    add("flight/collar", cue("ignition", 1628), .24)
    add("flight/dog", cue("ignition", 2174), .16)
    for key, at, _, _ in RADIO:
        add("radio/" + key, at, .65)
    add("music/crossing", 0., .52, blend=.17)
    mix *= .88 / max(.01, float(np.abs(mix).max()))
    # Ride the original score through the quieter scanner and factory
    # passages, leaving headroom for Kestrel, the radio and the burn.
    rides = [
        (0., 5.5), (cue("loadout"), 5.5), (cue("crossing"), 1.5),
        (cue("ice") - 1., 1.5), (cue("ice") + .6, 5.),
        (cue("rail"), 6.5), (cue("wires"), 9.), (cue("yard") + 1., 9.),
        (cue("habitat"), 5.), (cue("ignition"), 5.),
        (cue("ignition", 480), 3.), (n / RATE, 3.),
    ]
    for (lo, a), (hi, b) in zip(rides, rides[1:]):
        block = mix[round(lo * RATE):round(hi * RATE)]
        db = np.linspace(a, b, len(block), endpoint=False, dtype=np.float32)
        block *= np.power(10., db[:, None] / 20.)
    # A shared gain on the two channels keeps transient peaks centred.
    peak = np.max(np.abs(mix), axis=1)
    hot = peak > .56
    gain = (.56 + .22 * np.tanh((peak[hot] - .56) / .22)) / peak[hot]
    mix[hot] *= gain[:, None]
    mix.astype("<f4").tofile(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="Directory for 3180 High PNGs, outside Git")
    parser.add_argument("--render", action="store_true", help="Render missing takes in Godot")
    parser.add_argument("--all-takes", action="store_true", help="Include the handles and extra shots for both trailers")
    parser.add_argument("--frames-only", action="store_true", help="Check the images and skip encoding")
    parser.add_argument("--out", type=Path, default=ROOT / "dist/Lunar-Frontier.mp4")
    args = parser.parse_args()
    folder = args.folder.resolve()
    folder.mkdir(exist_ok=True, parents=True)
    if args.all_takes:
        frames(folder, args.render, RUSHES)
    files = frames(folder, args.render and not args.all_takes)
    if args.frames_only:
        print(f"Verified {len(files)} timeline frames at 1920 × 1080")
        return
    target = args.out.resolve()
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="lf-cut-", dir=target.parent) as working:
        tmp = Path(working)
        soundtrack(tmp / "mix.raw")
        captions(tmp / "radio.srt")
        for i, file in enumerate(files):
            (tmp / f"{i:05d}.png").symlink_to(file)
        subprocess.run([
            "ffmpeg", "-loglevel", "warning", "-xerror", "-threads", "2", "-filter_threads", "1",
            "-framerate", str(FPS), "-i", "%05d.png",
            "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "mix.raw", "-i", "radio.srt",
            "-map", "0:v", "-map", "1:a", "-map", "2:s", "-c:s", "mov_text",
            "-metadata:s:s:0", "language=eng", "-disposition:s:0", "0",
            "-vf", "scale=out_color_matrix=bt709,format=yuv420p,fade=in:n=14,fade=out:s=3157:n=23",
            "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-threads", "4",
            "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
            "-c:a", "aac", "-b:a", "224k", "-movflags", "+faststart",
            "-metadata", "title=Lunar Frontier | From Shearwater to Mars", "film.mp4",
        ], check=True, cwd=tmp)
        (tmp / "film.mp4").replace(target)
    print(target)


if __name__ == "__main__":
    main()

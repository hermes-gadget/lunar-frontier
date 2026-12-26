"""Exercise the powered crossing, two-way road and Kestrel in isolation."""
from argparse import ArgumentParser
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = Path(tempfile.gettempdir()) / "lf-art" / "overpass"
sys.path.insert(0, str(ROOT / "art" / "overpass"))
import route


def survey():
    for millimetres in range(-24600, 24601, 30):
        x = millimetres / 1000.
        p, angle, _ = route.pose(x)
        yield [route.chainage(x), *p, angle]


def invoke(command, env):
    result = subprocess.run(command, env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=220)
    if result.returncode or "ERROR:" in result.stdout or "SHADER ERROR" in result.stdout:
        print(result.stdout, flush=True)
        raise RuntimeError("S13 isolated Godot check failed")
    return result.stdout


def exercise(temp, args):
    project = temp / "mini"

    def copy(name):
        target = project / name
        target.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(ROOT / name, target)

    def scripts(group, names):
        for stem in names.split():
            copy("scripts/" + group + "/" + stem + ".gd")

    scripts("sim", "catalog process_book foundation crossing guideway")
    scripts("routes", "alignment clearance profile road survey tracks traffic")
    scripts("world", "region")
    scripts("vehicles", "hauler_art")
    for i in range(4):
        copy("assets/terrain/polar_%d.lfh" % i)
    copy("tests/overpass/geometry.gd")
    (project / "tests/overpass/arc.json").write_text(json.dumps(list(survey())))
    if args.drive or args.plates:
        copy("scripts/structures/overpass.gd")
        scripts("world", "terrain")
        scripts("structures", "solid sled freight footing")
        scripts("vehicles", "kestrel kestrel_art ridge_assist")
        for name in ("shaders/regolith.gdshader", "assets/terrain/fines.png",
                     "assets/terrain/ejecta.png", "assets/overpass/overpass.json",
                     "assets/footings/contacts.json", "assets/identity/transit.ttf"):
            copy(name)
        for name in ("industry/sled", "industry/ore", "industry/ice", "industry/cassette"):
            for suffix in (".glb", "_far.glb"):
                copy("assets/" + name + suffix)
        for name in ("overpass/overpass", "rover/kestrel_s6"):
            copy("assets/" + name + ".glb")
    if args.drive:
        copy("tests/overpass/drive.gd")
    if args.plates:
        copy("tests/overpass/plates.gd")
        copy("assets/hauler/tern_h8.glb")
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Sled crossing"\n'
        '[rendering]\nrenderer/rendering_method="' + args.renderer + '"\n'
        '[physics]\ncommon/physics_ticks_per_second=60\n3d/default_gravity=1.62\n'
        '3d/default_linear_damp=0.0\n3d/default_angular_damp=0.0\n'
        '3d/physics_engine="Jolt Physics"\n[threading]\nworker_pool/max_threads=4\n')
    env = os.environ.copy()
    for key in ("DISPLAY", "XAUTHORITY", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
        env.pop(key, None)
    for key in ("HOME", "TMPDIR", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME",
                "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
        (temp / key).mkdir(mode=0o700)
        env[key] = str(temp / key)
    env.update(OPENBLAS_NUM_THREADS="1", OMP_NUM_THREADS="1", LP_NUM_THREADS="4")
    engine = [args.godot, "--path", str(project), "--audio-driver", "Dummy"]
    invoke(engine + ["--headless", "--editor", "--import"], env)
    for name in (["geometry", "drive"] if args.drive else ["geometry"]):
        report = invoke(engine + ["--headless", "--fixed-fps", "60", "--script",
                                  "res://tests/overpass/" + name + ".gd"], env)
        print(report, flush=True)
        if "S13 checks passed" not in report:
            raise RuntimeError("Missing verification result")
    if args.plates:
        screen = ["xvfb-run", "-a", "-s", "-screen 0 1280x800x24"]
        frames = engine + ["--display-driver", "x11", "--rendering-method", args.renderer,
                           "--resolution", "1120x700", "--script", "res://tests/overpass/plates.gd",
                           "--", str(OUT), args.prefix, *args.plates]
        print(invoke(screen + frames, env), end="")


if __name__ == "__main__":
    parser = ArgumentParser()
    parser.add_argument("--godot", default=shutil.which("godot"))
    parser.add_argument("--drive", action="store_true")
    parser.add_argument("--renderer", choices=("gl_compatibility", "forward_plus"), default="gl_compatibility")
    parser.add_argument("--plates", nargs="+", choices=("wide", "lane", "dark", "cab", "rise", "lower", "rack"))
    parser.add_argument("--prefix", default="engine-")
    arguments = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as folder:
        exercise(Path(folder), arguments)

"""Exercise O11 in a small disposable Godot project without touching live imports."""
from argparse import ArgumentParser
from pathlib import Path
import os,shutil,subprocess,tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
STUDY=Path(tempfile.gettempdir())/'lf-art'/'meridian'


def run(args,env):
    result=subprocess.run(args,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                          text=True,timeout=180)
    failed=result.returncode!=0 or 'ERROR:' in result.stdout or 'SCRIPT ERROR' in result.stdout
    if failed:
        print(result.stdout)
        raise RuntimeError('Meridian isolated Godot check failed')
    return result.stdout


def test(dst,args):
    project=dst/'mini'
    assets=project/'assets'/'meridian'
    code=project/'scripts'/'structures'
    tests=project/'tests'/'meridian'
    for path in (assets,code,tests):
        path.mkdir(parents=True)
    source=STUDY if args.study else ROOT/'assets'/'meridian'
    for name in ('receiver.glb','receiver.json','relay.glb','relay.json'):
        if name.startswith('relay') and args.ground_only:
            continue
        shutil.copyfile(source/name,assets/name)
    shutil.copyfile(ROOT/'scripts'/'structures'/'receiver.gd',code/'receiver.gd')
    for script in HERE.glob('*.gd'):
        shutil.copyfile(script,tests/script.name)
    (project/'project.godot').write_text(
        'config_version=5\n[application]\nconfig/name="Meridian fit test"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        '[threading]\nworker_pool/max_threads=4\n')
    env=os.environ.copy()
    for key in ('DISPLAY','DBUS_SESSION_BUS_ADDRESS','WAYLAND_DISPLAY','XAUTHORITY'):
        env.pop(key,None)
    for key in ('HOME','TMPDIR','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME',
                'XDG_STATE_HOME','XDG_RUNTIME_DIR'):
        (dst/key).mkdir(mode=0o700)
        env[key]=str(dst/key)
    env.update(OPENBLAS_NUM_THREADS='1',OMP_NUM_THREADS='1',LP_NUM_THREADS='4')
    engine=[args.godot,'--path',str(project),'--audio-driver','Dummy']
    run(engine+['--headless','--editor','--import'],env)
    checks=engine+['--headless','--script','res://tests/meridian/receiver_test.gd']
    output=run(checks+(['--','--ground-only'] if args.ground_only else []),env)
    print(output,end='')
    assert 'Meridian checks passed' in output
    if args.plates:
        screen=['xvfb-run','-a','-s','-screen 0 1280x800x24']
        shots=engine+['--display-driver','x11','--rendering-method','gl_compatibility',
                      '--resolution','1120x700','--script','res://tests/meridian/plates.gd',
                      '--',str(STUDY)]
        if args.ground_only:
            shots.append('--ground-only')
        print(run(screen+shots,env),end='')


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--ground-only',action='store_true')
    p.add_argument('--plates',action='store_true')
    p.add_argument('--godot',default=shutil.which('godot'))
    args=p.parse_args()
    STUDY.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=STUDY) as tmp:
        test(Path(tmp),args)

"""Exercise the D01 rig against real model imports in a temporary Godot project."""
from argparse import ArgumentParser
from pathlib import Path
import json,os,shutil,subprocess,sys,tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
STUDY=Path(tempfile.gettempdir())/'lf-art'/'harbor'
sys.dont_write_bytecode=True
sys.path.insert(0,str(ROOT/'art'/'harbor'))
import kinematics as movement


def run(args,env):
    result=subprocess.run(args,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                          text=True,timeout=180)
    if result.returncode or 'ERROR:' in result.stdout or 'SCRIPT ERROR' in result.stdout:
        print(result.stdout)
        raise RuntimeError('D01 isolated Godot check failed')
    return result.stdout


def poses():
    # Non-chronological samples are intentional. This repeats jumps, pauses and
    # restores without relying on a simulation update or an accumulated delta.
    for slot in (8,0,4,2,3,7,6,5,1):
        for heading in (1,-1):
            for loading in (False,True):
                for t in (.487,.038,.317,.3341,.521,.755,.171,.237,.435,.885,.426,
                          .318,.644,.711,.94,.75,.993,.99,.2,.3341,.814,.2,.3339,
                          .416,.592,.888,.655,.649,.832,1.,0.,1.4,-.5):
                    progress=1.-t if loading else t
                    pose=movement.pose(slot,heading,progress,loading)
                    yield dict(slot=slot,heading=heading,loading=loading,progress=progress,
                               pose=pose,offsets=movement.offsets(pose),
                               leaves=[movement.slat(i,pose['door']) for i in (0,5,11)])


def test(dst,args):
    project=dst/'mini'
    assets=project/'assets'/'harbor'
    code=project/'scripts'/'structures'
    tests=project/'tests'/'harbor'
    for path in (assets,code,tests):
        path.mkdir(parents=True)
    source=STUDY if args.study else ROOT/'assets'/'harbor'
    for name in ('handler.glb','handler.json'):
        shutil.copyfile(source/name,assets/name)
    for name in ('works/depot.glb','cargo/dewar.glb','cargo/cast.glb'):
        target=project/'assets'/name
        target.parent.mkdir(exist_ok=True)
        shutil.copyfile(ROOT/'assets'/name,target)
    shutil.copyfile(ROOT/'scripts'/'structures'/'handler.gd',code/'handler.gd')
    for script in HERE.glob('*.gd'):
        shutil.copyfile(script,tests/script.name)
    (tests/'poses.json').write_text(json.dumps(list(poses())))
    (project/'project.godot').write_text(
        'config_version=5\n[application]\nconfig/name="Harbor fit test"\n'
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
    output=run(engine+['--headless','--script','res://tests/harbor/handler_test.gd'],env)
    print(output,end='')
    assert 'Harbor checks passed' in output
    if args.plates:
        screen=['xvfb-run','-a','-s','-screen 0 1280x800x24']
        shots=engine+['--display-driver','x11','--rendering-method','gl_compatibility',
                      '--resolution','1120x700','--script','res://tests/harbor/plates.gd',
                      '--',str(STUDY)]
        print(run(screen+shots,env),end='')


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--plates',action='store_true')
    p.add_argument('--godot',default=shutil.which('godot'))
    args=p.parse_args()
    STUDY.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=STUDY) as tmp:
        test(Path(tmp),args)

"""Run contact geometry tests and optional terrain captures in an isolated project."""
from argparse import ArgumentParser
from pathlib import Path
import os,shutil,subprocess,tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
STUDY=Path(tempfile.gettempdir())/'lf-art'/'footings'
SOURCES=('scripts/world/terrain.gd','shaders/regolith.gdshader','shaders/lunar_relief.gdshaderinc',
         'scripts/world/region.gd','scripts/structures/footing.gd',
         'scripts/sim/catalog.gd','scripts/sim/process_book.gd',
         'assets/footings/contacts.json','assets/terrain/fines.png','assets/terrain/ejecta.png',
         'assets/terrain/breccia.png')
MODELS=('works/depot','industry/press','industry/digger','freight/dispatch','habitat/habitat')


def run(cmd,env):
    result=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                          text=True,timeout=200)
    if result.returncode or any(msg in result.stdout for msg in ('ERROR:', 'SCRIPT ERROR', 'SHADER ERROR')):
        print(result.stdout,flush=True)
        raise RuntimeError('Isolated footing check failed')
    print(result.stdout,end='',flush=True)
    return result.stdout


def check(temp,args):
    project=temp/'mini'
    def copy(name,source=ROOT):
        target=project/name
        target.parent.mkdir(exist_ok=True,parents=True)
        shutil.copyfile(source/name,target)
    for name in SOURCES:
        copy(name)
    for i in range(4):
        copy('assets/terrain/polar_%d.lfh'%i)
    if args.plates:
        for name in MODELS:
            copy('assets/'+name+'.glb')
    for source in HERE.glob('*.gd'):
        copy(source.relative_to(ROOT))
    (project/'project.godot').write_text(
        'config_version=5\n[application]\nconfig/name="Surface contacts"\n'
        '[rendering]\nrenderer/rendering_method="'+args.renderer+'"\n'
        '[threading]\nworker_pool/max_threads=4\n')
    env=os.environ.copy()
    for key in ('DISPLAY','XAUTHORITY','WAYLAND_DISPLAY','DBUS_SESSION_BUS_ADDRESS'):
        env.pop(key,None)
    for key in ('HOME','TMPDIR','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME',
                'XDG_STATE_HOME','XDG_RUNTIME_DIR'):
        (temp/key).mkdir(mode=0o700)
        env[key]=str(temp/key)
    env.update(OMP_NUM_THREADS='1',OPENBLAS_NUM_THREADS='1',LP_NUM_THREADS='4')
    engine=[args.godot,'--path',str(project),'--audio-driver','Dummy']
    run(engine+['--headless','--editor','--import'],env)
    output=run(engine+['--headless','--script','res://tests/footings/geometry.gd'],env)
    assert 'Contact checks passed' in output
    if args.plates:
        screen=['xvfb-run','-a','-s','-screen 0 1280x800x24']
        captures=engine+['--display-driver','x11','--rendering-method',args.renderer,
                         '--resolution','1120x700','--script','res://tests/footings/plates.gd',
                         '--',str(STUDY),args.prefix,*args.plates]
        run(screen+captures,env)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--godot',default=shutil.which('godot'))
    parser.add_argument('--renderer',choices=('gl_compatibility','forward_plus','mobile'),default='gl_compatibility')
    parser.add_argument('--plates',nargs='+',choices=('control','depot','shade','eye','low','cold',
                       'under','under_low','press','press_low','dispatch','dispatch_low','cabin','seam'))
    parser.add_argument('--prefix',default='ground_')
    args=parser.parse_args()
    STUDY.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=STUDY) as temp:
        check(Path(temp),args)

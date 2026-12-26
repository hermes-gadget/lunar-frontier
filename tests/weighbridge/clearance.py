"""Check GLB structure, labels, S6 stencils and open A04 pickup shaft."""
from argparse import ArgumentParser
from hashlib import sha256
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import json, sys, tempfile
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
STUDY = Path(tempfile.gettempdir()) / 'lf-art' / 'weighbridge'
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'art' / 'freight'))
import rig
from vehicles import Clearance, Vehicle

spec = spec_from_file_location('line', ROOT / 'art' / 'industry' / 'verify.py')
line = module_from_spec(spec)
spec.loader.exec_module(line)


def check(path):
    data = json.loads((path / 'gauge.json').read_text())
    assert sha256((path / 'gauge.glb').read_bytes()).hexdigest() == data['sha256']
    geo, points = line.read('gauge', path)
    print('All UVs, normals, tangents and triangles checked', data['mesh']['triangles'])
    assert set(geo) == {'ReadoutCases', 'RailMounts', 'CellLens'}
    assert data['mesh']['triangles'] < 24000
    assert data['cells'] == 12 and data['pitch'] == .078
    assert np.allclose(points['RearDial'] + np.array([-.429, -.071, .004]), points['CellLens'])
    assert np.allclose(points['PortDial'] * [-1, 1, 1], points['StarboardDial'])
    low, high = line.dimensions(geo)
    print('Instrument bounds', low.round(4).tolist(), high.round(4).tolist())
    # Keep the new assembly within the existing body length and width. It
    # must remain below the roof and aft of the hinges on the gull-wing hatch.
    assert low[0] >= -1.30 and high[0] <= 1.30
    assert low[1] >= 1.16 and high[1] <= 2.27
    assert low[2] >= 1.22 and high[2] <= 2.69
    panel = Clearance(geo)
    # Cargo, both A04 jaw sections, the locator nipples and maximum-size package.
    at = np.array(rig.ROVER) - [rig.LANE_X, 0, 0]
    panel.clear(at + [-.371, 0., -.533], at + [.371, 5., .533])
    panel.clear(at + [-.405, .211, -.645], at + [.405, 5., .645])
    panel.clear(at + [-.308, .058, -.566], at + [.308, .212, .566])
    panel.clear([-.673, 1.151, 1.137], [.673, 5., 2.404])
    panel.clear([-.598, 1.315, 2.404], [.598, 5., 2.457])
    panel.clear([-.535, 1.377, 2.457], [.535, 5., 2.513])
    panel.clear([-.483, 1.397, 2.456], [.483, 1.468, 3.00])
    panel.clear([-.327, 1.041, 2.585], [.327, 1.153, 3.00])
    for side in (-1, 1):
        center = np.array([side * 1.254, 1.642, 1.793])
        panel.clear(center - [.035, .074, .508], center + [.035, .074, .508])
        # Fully bumped and steered axle. The nearest instruments outboard
        # of the deck begin above the rear fenders.
        panel.clear([side * 1.545 - .47, 0., 1.15], [side * 1.545 + .47, 1.705, 2.55])
    print('Vertical hoist, existing sample boxes, side stencils and rear lift clear')
    parts, anchors = Vehicle(rover=True).pose()
    delta = np.array([rig.LANE_X, 0., 0.])
    original = Clearance({k: t - delta for k, t in parts.items()})
    assert np.allclose(anchors['CargoAnchor'] - delta, at, atol=1e-6)
    # Sweep each readout, not merely its baseline, all the way to the reader.
    for key in ('PortDial', 'StarboardDial', 'RearDial'):
        p = points[key]
        h = np.array([.47, .102, 0.]) if key == 'RearDial' else np.array([0., .102, .47])
        direction = np.array({'PortDial': [-1., 0., 0.], 'StarboardDial': [1., 0., 0.],
                              'RearDial': [0., 0., 1.]}[key])
        eye = p + 2.6 * direction
        original.clear(np.minimum(p, eye) - h, np.maximum(p, eye) + h)
    print('Sightlines clear from 2.6 m normal to each aperture')


if __name__ == '__main__':
    parser = ArgumentParser()
    parser.add_argument('--study', action='store_true')
    args = parser.parse_args()
    check(STUDY if args.study else ROOT / 'assets' / 'weighbridge')

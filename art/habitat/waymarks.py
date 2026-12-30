"""Rebuild the punched outlines for H01 from the original hull linework.

Run from the project root with Python 3. Blender is only needed to rebuild
the surrounding pressure vessel. Coordinates are pixels on the print, Y down.
"""
import ast
from pathlib import Path


def plot(source: str) -> str:
    alphabet = next(ast.literal_eval(n.value) for n in ast.parse(source).body
                    if isinstance(n, ast.Assign) and getattr(n.targets[0], 'id', '') == 'LETTERS')
    result = ['<svg xmlns="http://www.w3.org/2000/svg" width="512" height="384" viewBox="0 0 512 384">',
              '<rect width="512" height="384" fill="#27363c"/>',
              '<g fill="none" stroke="#f6f5e8" stroke-width="9" stroke-linejoin="round" stroke-linecap="round">']
    for band, label in enumerate(('EGRESS', 'HEARTH', 'SURFACE', 'LINK 02')):
        pitch = 63
        paths = []
        for i, letter in enumerate(label):
            if letter == ' ':
                continue
            start = 256 + (2*i+1-len(label))*pitch//2 - 21
            for line in alphabet[letter].split('/'):
                points = ['%d,%d' % (start + 7*int(line[j]), 79 + band*96 - 7*int(line[j+1]))
                          for j in range(0, len(line), 2)]
                paths.append('M' + ' '.join(points))
        result += [f'<path id="sign-{band}" d="{" ".join(paths)}"/>']
    return '\n'.join(result + ['</g>', '</svg>', ''])


if __name__ == '__main__':
    root = Path(__file__).resolve().parents[2]
    text = plot((root / 'art/habitat/fabricate.py').read_text(encoding='utf-8'))
    (root / 'assets/habitat/waymarks.svg').write_text(text, encoding='utf-8')

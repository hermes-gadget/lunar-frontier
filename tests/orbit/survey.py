"""Check source registration, on-disk channel layout and the full orbital view envelope."""
from pathlib import Path
import hashlib
import json
import math
import zlib

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "assets"
manifest = json.loads((ROOT/"art/orbit/survey.json").read_text())


def check_ground(tile):
    # Compare all 78,400 inner cells, including every named site, to the game data.
    # Four half-float strips. The final row/column are the extra field boundary.
    mid = len(tile)//2
    block = tile[mid-192:mid+192,mid-192:mid+192]
    maximum = 0.
    for i in range(4):
        source = zlib.decompress((DATA/f"terrain/polar_{i}.lfh").read_bytes())
        strip = np.frombuffer(source,dtype="<f2").reshape(-1,6145)[:1536,:6144]
        mean = strip.reshape(96,16,384,16).mean(axis=(1,3),dtype=np.float32)
        inner = np.abs(np.arange(96*i,96*(i+1))-191.5)<140.
        error = np.max(np.abs(block[96*i:96*(i+1)]-mean)[inner,52:-52])
        maximum = max(maximum,float(error))
    print("Maximum error against campaign means",round(maximum,5),"m")
    assert maximum <= .125


def check_map(item):
    name = item["name"]
    n = item["edge_samples"]
    raw = (DATA/f"orbit/{name}.lfh").read_bytes()
    assert len(raw)<50*1024*1024 and hashlib.sha256(raw).hexdigest()==item["sha256"]
    offset = 2*n*n if "cell_m" in item else 0
    atlas = zlib.decompress(raw)
    assert len(atlas)==offset+4*n*n
    pigments = np.frombuffer(atlas,offset=offset,dtype=np.uint8).reshape(n,n,4)
    assert abs(float(pigments[:,:,0].mean())-128.)<1.5
    assert abs(float(pigments[:,:,1].mean())-128.)<1.5
    assert pigments[:,:,2].std()>4.
    if offset:
        height = np.frombuffer(atlas,count=n*n,dtype="<f2").reshape(n,n)
        assert np.isfinite(height).all()
        assert np.max(np.abs(height))<6000.
        # The widest chart carries the complete 110 km limb plus a 450 km
        # ground track, the launch offset and sufficient allowance for peaks.
        if name=="highlands":
            r = 1737400.
            horizon = r*math.acos(r/(r+110000.))
            assert n*item["cell_m"]*.5 > horizon+450000.+2000.+95000.
        if name=="terrace":
            check_ground(height)
    print(name,n,"samples per edge,",len(raw),"compressed bytes")


if __name__=="__main__":
    assert [c["name"] for c in manifest]==["highlands","uplands","terrace","secondaries"]
    for chart in manifest:
        check_map(chart)

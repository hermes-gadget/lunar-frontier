"""Test the visible stops in exported Low and High proofs, including a 4:3 inset."""
from itertools import groupby
from pathlib import Path
import sys

from PIL import Image


def inspect(folder):
    def frame(key):
        return Image.open(folder/(key+'.png')).convert('RGB')

    def probe(x,y):
        # Account for the vertical FOV compensation on narrower displays.
        return image.getpixel((round(x*image.width),round(image.height*.5+(y-.5)*.5625*image.width)))

    image=frame('locked')
    assert image.width/image.height<=16/9+.001
    # White centre with orange shoulders, directly over the orange fixed arrow.
    assert min(probe(.5,.48))>135
    for x,y in ((.475,.48),(.525,.48),(.5,.79)):
        red,green,blue=probe(x,y)
        assert red>170 and red-green>50 and red-blue>80
    if image.width/image.height<1.77:
        stages=[('receive',True,3,5)]
    else:
        stages=[('open',False,0,0),('receive',True,3,5),('full',True,8,8),('withdraw',False,8,8)]
        assert frame('receive').tobytes()==frame('repeat').tobytes()
    for stage,locked,hydrogen,oxygen in stages:
        image=frame(stage)
        for x in (.458,.543):
            assert (probe(x,.557)[1]>130)==locked,(folder,stage,'lock')
        for start,n in ((.338,hydrogen),(.541,oxygen)):
            for i in range(8):
                assert (probe(start+i*.0177,.327)[1]>130)==(i<n),(folder,stage,n,i)
    if len(stages)>1:
        # Outside Harrier the viewing direction reverses. Count the bright
        # bands on the existing tank panel to detect occlusion or lost lights.
        for stage,oxygen,hydrogen in [('loaded',8,8),('balance',2,5),('spent',0,0)]:
            image=frame(stage)
            for x,n in ((.460,oxygen),(.533,hydrogen)):
                bright=(probe(x,y/image.height)[1]>145
                        for y in range(round(.23*image.height),round(.806*image.height)))
                bands=sum(len(list(g))>.011*image.height for lit,g in groupby(bright) if lit)
                assert bands==n,(folder,stage,bands,n)
    print(folder, image.size, 'visible witnesses and scales pass')


if __name__=='__main__':
    assert len(sys.argv)>1,'Supply one or more proof folders'
    for path in sys.argv[1:]:
        inspect(Path(path))

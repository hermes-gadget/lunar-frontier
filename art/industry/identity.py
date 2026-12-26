"""Interchangeable panel kits. Place one kit at the miner's unrotated local origin."""
from math import pi
from fabricate import TOP,part,wall


def kit(name,resource,color,text):
    part('Digger'+name+'Plates')
    # Each adhesive-backed face panel sits 1.5 mm clear of the silk screen.
    for f,x,y,z,w,h in [(wall('y',1,1.398),-2.021,1.614,.11,.536,.192),
                        (wall('y',-1,2.127),-1.113,1.531,.14,.758,.234),
                        (wall('x',-1,2.042),-.287,3.288,.043,.737,.216),
                        (wall('x',1,2.295),-1.109,2.132,.094,.437,.148)]:
        g=f.at(x,y,z)
        g.plate((0,0,.009),(w,h,.018),'ink',.016,.003,2)
        g.plate((0,0,.02),(w-.022,h-.021,.014),color,.009,.002,2)
        size=min(h*.429,(w-.075)/(len(resource)*.89))
        g.label(resource,0,0,.029,size,text,gap=.217,weight=.15)
    # Paint across the counterweight lid and a dominant heat shield band make
    # the selected deposit visible from a ridge, even above the nameplate.
    g=TOP.at(-1.434,-.121,4.18)
    g.plate((0,0,.011),(.803,1.151,.026),'graphite',.044,.005,3)
    g.plate((0,0,.028),(.751,1.094,.018),color,.031,.005,3)
    g.at(0,0,.039,pi/2).label(resource,0,0,0,.108,text,gap=.261,weight=.144)
    g=TOP.at(-1.098,1.842)
    g.rim((0,0,3.926),.402,.372,.139,color,32,.005)
    g.rim((0,0,3.926),.384,.307,.083,'iron',28,.006)
    for side in [-1,1]:
        f=wall('x',side,2.295)
        for y in [-1.109,1.109]:
            f.plate((y,2.467,.055),(.707,.115,.037),color,.019,.004)


def digger_ice():
    kit('Ice','H2O ICE','mint','white')


def digger_silica():
    kit('Silica','SILICA','saffron','ink')


def digger_ilmenite():
    kit('Ilmenite','ILMENITE','brick','white')

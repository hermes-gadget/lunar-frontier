"""Twin vertical augers. The opposed helix hands balance reaction torque."""
from workshop import *

OFFSET = 1.6


def flute(a, hand, phase):
    # Wear strip shares the screw's helical sweep. Its tapered outer glint
    # remains readable through the work aperture at the operator's eye height.
    steps = 13 if a.far else 34 if a.low else 84
    core, edge = [], []
    for i in range(steps+1):
        t = i/steps
        z = .414 + 1.328*t
        r = radial(phase + hand*1.49*tau*t)
        width = .597 - .131*max(0., 1.-t*5.) - .088*max(0., 5.*t-4.)
        section = [(.239, -.049), (.239, .064), (width, .045), (width, -.032)]
        core.append([r*x + Z*(z+y) for x,y in section])
        if not a.far:
            lip = [(width-.023,-.037), (width-.023,.054),
                   (width+.014,.054), (width+.037,.032), (width+.037,-.021)]
            edge.append([r*x + Z*(z+y) for x,y in lip])
    sweep(a,core[::hand],'copper' if not a.far else 'brass')
    if edge:
        sweep(a,edge[::hand],'machined' if phase else 'silver')


def crown(a,hand):
    a.turn(O,Z,[(-.014 if a.far else .071,.518),(.113,.645,'armor'),(.22,.675),
                (.311,.673,'alloy'),(.389,.596,'ink'),(.422,.415)],'grid',36)
    if not a.far:
        a.band(Z*.336,Z,.064,.663,'orange',36)
        a.band(Z*.411,Z,.059,.466,'alloy',36)
    for j in range(12):
        angle = j*tau/12
        r, t = radial(angle), radial(angle+pi/2)
        p = r*.644 + Z*.22
        a.box(p,(.167,.212,.146),'clay' if j%3 else 'armor',.026,.008,frame(t,Z))
        if a.far:
            continue
        # Tapered pins incline into the cut. Keep the tooth tips just under
        # grade so terrain ripple at a seam cannot lift the tool off the rock.
        tilt = (-Z + r*.126 - t*(hand*.372)).normalized()
        q = p + r*.033 - Z*.068
        if a.low:
            a.turn(q,tilt,[(0,.063),(.085,.064,'tip'),(.204,.023)],'alloy',12)
        else:
            a.turn(q,tilt,[(0,.061),(.033,.077),(.082,.077,'brass'),(.097,.065,'alloy'),
                           (.135,.049,'tip'),(.202,.027)],'titanium',10)
            a.band(p + r*.078,r,.011,.053,'seal',12)
            a.lug(p+r*.084,r,.039)
            a.box(r*.681+Z*.365,(.085,.032,.021),'bone',.004,0,frame(t,Z))


def spindle(s):
    a = Part('RotorA' if s>0 else 'RotorB',-Y*s*OFFSET)
    crown(a,s)
    a.band(Z*1.373,Z,2.193,.258,'ink',32)
    for phase in [0.,pi]:
        flute(a,s,phase)
    a.band(Z*1.972,Z,.454,.309,'silver',36)
    if not a.far:
        for i in range(3):
            a.band(Z*(1.774+i*.031),Z,.022,.319,'ink',28)
        for j in range(6):
            r = radial(tau*j/6)
            a.box(r*.258+Z*1.043,(.071,1.373,.022),'titanium',0,0,frame(Z.cross(r),Z))
    return a


def pressure_head(a, s):
    f = face(s)
    u, _, n = f
    p = n*OFFSET
    a.turn(p,Z,[(2.083,.381),(2.137,.482,'alloy'),(2.231,.482,'ink'),
                (2.265,.561,'orange'),(2.645,.561,'ink'),(2.737,.496)],'ink',36)
    for t in BOTH:
        # Hollow-looking slide eyes on the two polished ways.
        at = p+u*t*.905
        a.box(p + u*(t*.593)+Z*2.451,(.711,.464,.286),'grid',.074,.011)
        a.band(at+Z*2.459,Z,.396,.168,'ink',22)
        a.band(at+Z*2.459,Z,.255,.193,'orange',20)
        if not a.far:
            q = at+Z*2.459+n*.171
            a.band(q,n,.095,.098,'seal',16)
            a.band(q+n*.049,n,.027,.077,'alloy',12)
            a.lug(q+n*.066,n,.046)
            a.band(at+Z*2.648,Z,.073,.172,'alloy',16)
            a.band(at+Z*2.277,Z,.068,.172,'silver',16)
    a.band(p+Z*2.584,Z,.174,.593,'ivory',40)
    if a.far:
        return
    a.band(p+Z*2.375,Z,.077,.568,'clay',36)
    a.band(p+Z*2.247,Z,.056,.553,'seal',32)
    for i in range(12):
        r = radial(i*tau/12)
        h = frame(Z.cross(r), Z)
        q = p + r*.585 + Z*2.578
        a.box(q,(.146,.168,.046),'grid',.029,.005,h)
        if not a.low:
            a.lug(q+r*.027,r,.041)
    # A short vernier plate at the work face identifies each carriage.
    q = p + n*.622 + Z*2.437
    a.box(q,(.617,.293,.097),'ink',.046,.009,f)
    a.box(q+n*.053,(.552,.229,.025),'orange',.031,.006,f)
    a.stripe(q+n*.069,f,4,.091,.055,.171,'paint')
    a.studs(q+n*.07,f,.477,.164,.012)


def ways(a,s):
    """Fixed hydraulic cylinders, their rods, and the two linear guides."""
    u, _, n = face(s)
    p = n*OFFSET
    a.band(p+Z*2.798,Z,.677,.424,'alloy',32)
    a.turn(p,Z,[(2.89,.51),(2.939,.559,'armor'),(3.02,.559,'silver'),
                (3.073,.628,'grid'),(3.318,.641)],'seal',36)
    for t in BOTH:
        rail = p + u*t*.905
        a.band(rail+Z*1.956,Z,2.782,.095,'silver',20)
        a.band(rail+Z*.786,Z,.285,.172,'ink',18)
        a.band(rail+Z*.907,Z,.082,.176,'orange',18)
        a.band(rail+Z*3.155,Z,.712,.153,'ink',18)
        a.band(rail+Z*3.153,Z,.493,.175,'copper',20)
        if not a.far:
            for z in [1.,2.91,3.321]:
                a.band(rail+Z*z,Z,.054,.135 if z==1. else .183,'alloy',18)
            a.box(rail + u*t*.136 + Z*.785,(.232,.212,.194),'armor',.033,.009)
            if not a.low:
                for i in range(5):
                    a.band(rail+Z*(1.043+i*.029),Z,.032,.132,'rubber',16)
                # Paired copper pressure feeds return into the bridge.
                a.pipe([rail+n*.133+Z*2.964, rail+n*.287+Z*2.964,
                        rail+n*.287+Z*3.282,rail+u*.32*t+n*.287+Z*3.282], .039,'copper')
    if not a.far:
        for j in range(3):
            a.band(p+Z*(2.98+.079*j),Z,.044,.634,'titanium',28)
        for j in range(12):
            r = radial(tau*j/12)
            a.box(p+r*.52+Z*2.939,(.089,.095,.095),'amber',.017,.003,frame(Z.cross(r),Z))

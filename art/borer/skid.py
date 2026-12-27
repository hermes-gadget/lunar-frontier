"""Ground shoes, trunnions and the 820 mm sled station."""
from workshop import *


def jack(a, axis, direction):
    p = axis*1.951+direction*1.914
    if a.far:
        a.band(p+Z*.087,Z,.174,.402,'ink',16)
        a.band(p+Z*.328,Z,.391,.207,'alloy',16)
        return
    a.turn(p,Z,[(0,.39),(.047,.427,'armor'),(.092,.427,'alloy'),
                (.136,.343,'grid'),(.14,.257),(.216,.2)],'ink',24)
    a.band(p+Z*.301,Z,.27,.155,'silver',22)
    a.turn(p,Z,[(.334,.19),(.367,.224,'orange'),(.431,.224,'grid'),
                (.492,.268),(.542,.27)],'seal',16)
    a.shaft(p+Z*.206-axis*.056,p-axis*.733+Z*.538,.071,'alloy',14)
    a.shaft(p+Z*.293-axis*.216,p-axis*.666+Z*.51,.098,'ink',14)
    a.band(p+Z*.266,Z,.071,.174,'orange',16)
    if not a.low:
        for lug in a.circle(p+Z*.146, PLAN, .318, 8):
            a.lug(lug, Z, .027)
        for step in [.212,.327]:
            a.band(p+Z*step,Z,.028,.178,'titanium',16)


def base(a):
    for side_sign in BOTH:
        x = X*side_sign
        for end in BOTH:
            y = Y*end
            jack(a,x,y)
            # Separate pads at the ends leave the flight and cutter open.
            q = x*1.649+y*1.581
            a.box(q+Z*.565,(1.493,1.614,.215),'ink',.135,.017)
            a.box(q+Z*.685,(1.494,1.618,.114),'alloy',.138,.009)
            if not a.far:
                for n, length in [(x,1.176),(y,1.062)]:
                    f = frame(Z.cross(n),Z)
                    p = q + Z*.582 + n*(.759 if n==x else .819)
                    a.box(p,(length,.19,.052),'seal',.021,.006,f)
                    a.box(p+n*.032,(length-.061,.129,.024),'orange',.014,0,f)
                    a.stripe(p+n*.046,f,8,.112,.059,.122)
                    if not a.low:
                        for t in BOTH:
                            a.lug(p+f[0]*(t*(length*.5-.056))+n*.048,n,.023)
        f = side(side_sign)
        a.box(x*2.267+Z*.579,(.23,2.89,.242),'grid',.067,.016)
        a.box(x*2.388+Z*.57,(1.63,.219,.082),'armor',.046,.008,f)
        if not a.far:
            for j in range(3):
                p = x*2.433+Y*(j-1)*.46+Z*.598
                a.box(p,(.353,.064,.027),'ivory',.012,0,f)
        a.box(x*1.33+Z*.616,(.293,3.25,.241),'ink',.034,.008)
    a.box(Z*.659,(4.627,1.609,.173),'grid',.106,.02)


def rail(a):
    # Keep the shipping gauge, rail heads and load height of the T01.
    for s in BOTH:
        p = Y*(s*.41)
        a.box(p+Z*.932,(5.,.072,.191),'armor')
        a.box(p+Z*1.019,(5.,.137,.062),'silver')
        if not a.far:
            a.box(p+Z*.862,(5.,.151,.041),'ink')
            a.box(p+Y*.086*s+Z*.847,(4.986,.061,.103),'grid')
            a.box(Y*(s*.179)+Z*.934,(4.998,.043,.102),'grid')
            a.box(Y*(s*.179)+Z*.984,(4.995,.036,.024),'copper')
    a.box(Z*.872,(4.996,.321,.184),'ink',.028,.008)
    if not a.far:
        for j in range(-5,6):
            p = X*(j*.458)
            a.box(p+Z*.794,(.123,1.055,.115),'alloy',.027,.006)
            a.box(p+Z*.967,(.416,.284,.033),'rubber',.022,0)
            a.prism(p+Z*.986,[(-.086,.109),(-.029,0.),(-.086,-.109),(-.008,-.109),
                              (.065,0.),(-.008,.109)],.005,'orange')


def gutter(a):
    """Discharge lip and one sliding grate over the centre of the track."""
    hatch = Part('Hatch')
    a.box(Z*2.802,(1.838,1.245,.319),'grid',.073,.01)
    a.box(Z*2.658,(1.417,1.026,.085),'ink',.042,.006)
    hatch.box(Z*2.601,(1.203,.849,.082),'alloy',.033,.008)
    if not a.far:
        for j in range(6):
            hatch.box(X*((j-2.5)*.178)+Z*2.56,(.13,.701,.023),'seal',.021)
        for s in BOTH:
            a.box(Y*(s*.493)+Z*2.593,(2.654,.087,.118),'orange',.031,.008)
    return hatch

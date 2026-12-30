extends RefCounted
## An ideal eclipse alignment as seen from the Moon. Real apparent
## diameters at mean distance, a selectable impact parameter, and
## uniform synodic motion. Independent of the fixed expedition orbit.
const SkyClock:=preload("res://scripts/world/celestial.gd")
const MOON_DISTANCE:=384400.
const AU:=149597870.7
const EARTH:=asin(6371./MOON_DISTANCE)
const SUN:=asin(695700./(AU+MOON_DISTANCE))
const RAD_PER_MINUTE:=TAU/(SkyClock.SYNODIC_DAYS*1440.)


static func offset(minutes:float,impact_degrees:float)->Vector2:
	return Vector2(minutes*RAD_PER_MINUTE,deg_to_rad(impact_degrees))


## Intersection of two circular discs in angular coordinates.
## Opaque geometric coverage excludes the thin refracted annulus.
static func uncovered(separation:float)->float:
	var d:=absf(separation)
	if d>=EARTH+SUN:return 1.
	if d<=EARTH-SUN:return 0.
	var chord:=(d*d+SUN*SUN-EARTH*EARTH)/(2.*d)
	var a:=acos(clampf(chord/SUN,-1.,1.))
	var b:=acos(clampf((d-chord)/EARTH,-1.,1.))
	var overlap:=SUN*SUN*a+EARTH*EARTH*b-d*sqrt(maxf(0.,SUN*SUN-chord*chord))
	return clampf(1.-overlap/(PI*SUN*SUN),0.,1.)

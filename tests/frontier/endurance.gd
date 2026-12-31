extends "res://tests/frontier/ring_life.gd"
## Continuous Moon, station construction and a cold return: one player,
## two industrial districts and an independent crew at each end.
const Local:=preload("res://tests/frontier/orbit_surface.gd")
var before:={}

func build_site()->bool:
	if not await super.build_site():return false
	var where:Vector3=w.actor.position
	if not Local.seed(self):return false
	observe(where,w.port.stations[uid].pos+Vector3.UP*8.)
	return true

func parts()->bool:
	before=Local.begin(self)
	if not before:return false
	return await super.parts()

func round_trip()->bool:
	if not await super.round_trip():return false
	if not Local.check(self,before):return false
	return account("Surface services after return")

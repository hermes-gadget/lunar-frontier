extends RefCounted
## Only a player-requested Grid watch can continue through a ridge warning.
## A reading is a short steady-load projection. Real-time trips, oxygen and
## solar-event checks are independent and take precedence throughout.
const Outlook:=preload("res://scripts/frontier/industry/outlook.gd")
const HORIZON:=360
const INTERVAL:=96
var enabled:=false
var _next:={}
var forecasts:=0

func begin(active:bool)->void:
	enabled=active
	_next.clear()
	forecasts=0

func clear(id:int)->void:
	_next.erase(id)

func inspect(w:Node,id:int)->String:
	if not enabled or w.elapsed<_next.get(id,-1.):return ""
	forecasts+=1
	var projection:=Outlook.sample(w.net,id,w.sunlight,HORIZON)
	if projection.is_empty():return "Grid %03d   ·   Forecast unavailable"%id
	var trip:float=projection.trip
	var loss:float=projection.shortfall
	if trip>=0. and (loss<0. or trip<=loss):
		return "Heat trip at %03d"%projection.trip_id+_when(trip)
	if loss>=0.:
		return "Grid %03d   ·   Power shortfall"%id+_when(loss)
	_next[id]=w.elapsed+INTERVAL
	return ""

static func _when(seconds:float)->String:
	if seconds<=0.:return " now"
	return " in about %d s"%roundi(seconds) if seconds<60. else " in about %d min"%maxi(1,roundi(seconds/60.))

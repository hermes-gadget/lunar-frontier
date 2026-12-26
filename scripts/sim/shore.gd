class_name RoverInverter
extends RefCounted
## One physical DC connection. The same energy runs the drive hubs, cab and
## detachable conversion unit. Never allow conversion in both directions.
const CAPACITY:=44.
const PROTECTED:=6.
const OUTPUT:=3.2
const CHARGER:=7.2
const INVERTER_YIELD:=.89
const CHARGING_YIELD:=.93
const REACH:=12.
const OPEN:=0
const SOURCE:=1
const SINK:=2
var station:=0
var mode:=OPEN
var charge:=CAPACITY
var flow:=0.
var serial:=0


func attach(id:int, setting:int) -> void:
	station=id if setting!=OPEN else 0
	mode=setting if station>0 else OPEN
	flow=0.
	serial+=1


func unplug() -> void:
	if mode!=OPEN:attach(0,OPEN)


func accessible(at:Vector3, p:Vector3) -> bool:
	return at.distance_squared_to(p)<=(REACH+.001)*(REACH+.001)


func available_kwh() -> float:
	return maxf(0.,charge-PROTECTED)*INVERTER_YIELD if mode==SOURCE else 0.


func limit(seconds:float) -> float:
	return minf(OUTPUT,available_kwh()*3600./maxf(.0001,seconds))


func supply(needed:float, seconds:float) -> float:
	if mode!=SOURCE:return 0.
	flow=clampf(needed,0.,limit(seconds))
	if flow>0. and seconds>0.:
		charge=maxf(PROTECTED,charge-flow*seconds/(INVERTER_YIELD*3600.))
	return flow


func absorb(surplus:float, seconds:float) -> float:
	if mode!=SINK:return 0.
	var gap:=maxf(0.,CAPACITY-charge)/CHARGING_YIELD
	flow=-minf(maxf(0.,surplus),minf(CHARGER,gap*3600./maxf(.0001,seconds)))
	if flow<0. and seconds>0.:
		charge=minf(CAPACITY,charge-flow*seconds*CHARGING_YIELD/3600.)
	return -flow

extends RefCounted
## Energy budget for an autonomous Tern. Integrate the driven altitude
## profile once. Only the mass and the amount returned change per trip.
## All stored energy is in kJ and all charge rates are in kW.
const GRAVITY:=1.62
const EMPTY_KG:=1160.
const ROLLING:=.063
const DRIVE:=.82
const REGEN:=.32
const AUX_KW:=.39
const CHARGER:=.91
const DEFAULT_KW:=3.6
const RATES:=[1.2,2.4,3.6,4.8]
const ACCEL:=1.1
const CRUISE:=13.5

static func _draw(work:float)->float:
	return work/DRIVE if work>=0. else work*REGEN

static func survey(path:PackedVector3Array,length:float)->Dictionary:
	var out:=0.
	var back:=0.
	for i in range(1,path.size()):
		var d:=path[i]-path[i-1]
		var friction:=Vector2(d.x,d.z).length()*ROLLING
		out+=_draw(friction+d.y)
		back+=_draw(friction-d.y)
	# A short service cannot accelerate all the way to cruising speed.
	var peak:=minf(CRUISE,sqrt(length*ACCEL))
	var seconds:=length/maxf(.1,peak)+peak/ACCEL
	var restart:=.5*peak*peak*(1./DRIVE-REGEN)
	return {"out":maxf(0.,GRAVITY*out+restart)/1000.,
		"back":maxf(0.,GRAVITY*back+restart)/1000.,"seconds":seconds}

static func legs(line:Dictionary,load_kg:float)->Vector2:
	if not line.has("traction"):line.traction=survey(line.path,line.length)
	var curve:Dictionary=line.traction
	var aux:float=curve.seconds*AUX_KW
	return Vector2(curve.out,curve.back)*(EMPTY_KG+maxf(0.,load_kg))+Vector2(aux,aux)

static func price(line:Dictionary,units:int,kg:float,rate:float,return_units:=0,return_kg:=0.)->Dictionary:
	var run:=legs(line,kg*units)
	var back:=legs(line,return_kg)
	# One bay carries either the recalled shipment or the return load.
	var energy:=(run.x+back.y)/CHARGER
	# The external socket can be engaged while the manifest is secured.
	var dwell:=maxf(2.+units*.14,energy/rate)+5.+2.+4.
	if return_units:dwell+=4.+return_units*.14
	var cycle:=2.*float(line.traction.seconds)+dwell
	cycle=maxf(cycle,line.get("interval",0))
	return {"energy":energy,"reserve":run.x+maxf(run.y,back.y),"seconds":cycle,
		"rate":60.*units/cycle,"return_rate":60.*return_units/cycle}

static func need(line:Dictionary,v:Dictionary,kg:float,return_kg:=0.)->float:
	if v.mode!="home" or not line.enabled or v.recall or v.load<=0 or v.has("return_item"):return 0.
	var run:=legs(line,kg*v.load)
	if return_kg>kg*v.load:run.y=legs(line,return_kg).y
	return maxf(0.,run.x+run.y-float(v.get("battery_kj",0.)))

static func debit(line:Dictionary,v:Dictionary,kg:float,back:bool)->void:
	var run:=legs(line,kg*v.load)
	var cost:=run.y if back else run.x
	v.battery_kj=maxf(0.,float(v.get("battery_kj",0.))-cost)
	v.used_kj=float(v.get("used_kj",0.))+cost

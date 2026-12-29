extends RefCounted
## A pulse measures the route through the current terrain once, at the
## receiver. Keep the observation off both the persistent survey and the
## actual deposit, which can move or run out while the atlas is open.
const NAMES:={"seam":"Seam","sample":"Sample","rare":"Find","frost":"Ice lens"}
const QUALITY:=["","Low","Fair","High"]

static func bearing(offset:Vector3)->int:
	if offset.x*offset.x+offset.z*offset.z<.0001:return 0
	return posmod(roundi(rad_to_deg(atan2(offset.x,-offset.z))),360)

static func distance(metres:float)->String:
	return "%.2f km"%(metres*.001) if metres>=1000. else "%d m"%roundi(metres)

static func observe(geo:Node,receiver:Vector3,contacts:Array)->Dictionary:
	var readings:={}
	for contact in contacts:
		var sample:Vector3=contact.pos
		var depth:=maxf(0.,geo.height(sample.x,sample.z)-sample.y)
		# Keep a direct underground sightline strong inside an open tube.
		# A distant return through a ridge loses two bands of confidence.
		var blocked:bool=geo.covers_ray(receiver,sample+Vector3.UP*.55,20.)
		var far:=receiver.distance_squared_to(sample)>1000.*1000.
		readings[contact.id]={"depth":depth if depth>=.5 else 0.,
			"confidence":3-int(blocked)-int(far),"blocked":blocked,"far":far}
	return readings

static func stratum(contact:Dictionary,reading:Dictionary)->String:
	var depth:float=reading.get("depth",contact.get("depth",0.))
	var kind:String=NAMES.get(contact.kind,"Find")
	return ("%s  ↓%.0f m"%[kind,depth]) if depth>=.5 else ("Surface "+kind.to_lower())

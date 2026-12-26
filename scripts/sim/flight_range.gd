extends RefCounted
## The launch site, shelter window and overhead tracking view use the same
## surveyed positions. Angles are measured from the gallery's local +Z.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Foundation:=preload("res://scripts/sim/foundation.gd")
const SITE:="Departure Terrace"
const RADIUS:=55.
const MIN_SIGHT:=180.
const MAX_SIGHT:=420.
const PERSONNEL:=155.
const SCOPE:=Vector3(0,2.292,3.177)
const CENTRE:=Vector3(0,7.95,0)
const BASE:=Vector3(0,1.65,0)
const CHILL_KW:=16.
const CHECKOUT:=30.
# Surveyed shelves on the ridge, east flank and basin floor. A candidate
# still has to clear the chosen pad, new buildings and today's terrain.
const SHELF_NAMES:=["South Rim","East Shelf","West Hollow","Upper Shelf"]
const SHELVES:=[Vector2(1483.143,1062.79),Vector2(1565.083,877.4171),
	Vector2(1076.752,980.5625),Vector2(1602.961,984.5)]


static func span(a:Vector3,b:Vector3) -> float:
	return Foundation.xz(a-b).length()


static func bearing(p:Vector3,apron:Vector3) -> float:
	return atan2(apron.x-p.x,apron.z-p.z)


static func scope(u:Dictionary) -> Vector3:
	return u.position+SCOPE.rotated(Vector3.UP,u.yaw)


static func _in_view(eye:Vector3,toward:Vector3,unit:Dictionary) -> bool:
	# Clip the descending sight line against the actual oriented footprint.
	var local:Vector3=(eye-Catalog.footprint_center(unit.kind,unit.position,unit.yaw)).rotated(Vector3.UP,-unit.yaw)
	var step:Vector3=(toward-eye).rotated(Vector3.UP,-unit.yaw)
	var spec:Dictionary=Catalog.CARDS[unit.kind]
	var size:Vector2=spec.size
	var margin:=.35
	var r:=Vector3(size.x*.5+margin,spec.height+margin,size.y*.5+margin)
	return AABB(Vector3(-r.x,-.4,-r.z),Vector3(r.x*2.,r.y+.4,r.z*2.)).intersects_segment(local,local+step)!=null


static func sight(field,units:Dictionary,room:Dictionary,pad:Dictionary) -> String:
	var distance:=span(pad.position,room.position)
	if distance<MIN_SIGHT or distance>MAX_SIGHT:
		return "Build 180–420 m from L01. Range here is %.0f m."%distance
	var eye:=scope(room)
	var base:Vector3=pad.position+BASE
	var top:Vector3=pad.position+CENTRE
	var target:Vector3=(top-room.position).rotated(Vector3.UP,-room.yaw)
	if target.z<=0. or absf(target.x)>1.55*target.z:
		return "Turn the gallery window toward the launch apron."
	var drop:float=(base.y-eye.y)/(distance-SCOPE.z)
	if drop<-.43 or drop>.56:return "Choose a gentler angle to the apron."
	if field.covers_ray(eye-Vector3.UP*.22,base,1.):
		return "Ridge in the way. Find a clear view of the apron."
	for u:Dictionary in units.values():
		if u.kind in ["launch","gallery"]:continue
		if _in_view(eye,base,u) or _in_view(eye,top,u):
			return Catalog.noun(u.kind)+" blocks the gallery view."
	return ""


static func placement(field,units:Dictionary,plan:Dictionary,apron:int,gallery:int) -> String:
	var kind:String=plan.kind
	if kind=="launch":
		if apron:return "An L01 apron is already installed."
		if span(plan.position,field.site(SITE))>RADIUS:
			return "Build within 55 m of Departure Terrace."
		if gallery:return sight(field,units,units[gallery],plan)
	elif kind=="gallery":
		if gallery:return "A G01 gallery is already installed."
		if not apron:return "Install a launch apron on Departure Terrace first."
		return sight(field,units,plan,units[apron])
	elif apron and gallery:
		# Preserve the view as the user extends the range's power network.
		var eye:=scope(units[gallery])
		if _in_view(eye,units[apron].position+BASE,plan) or _in_view(eye,units[apron].position+CENTRE,plan):
			return "Leave a clear view from the gallery to L01."
	return ""


static func tower_side(pad:Dictionary,site:Vector3) -> bool:
	# The feed tower stands on the apron's local +X edge. From the
	# service side the ship clears its silhouette only after liftoff.
	var view:Vector3=(site-pad.position).rotated(Vector3.UP,-pad.yaw)
	return view.x>0. and absf(view.z)<view.x*.54


static func hints(yard,pad:int) -> Array[Dictionary]:
	var list:Array[Dictionary]=[]
	if pad:
		for i in SHELVES.size():
			var p:Vector3=yard.field.ground(SHELVES[i])
			var yaw:=bearing(p,yard.units[pad].position)
			var plan:Dictionary=yard.preview("gallery",p,yaw,[],false)
			if plan.ok:
				var meters:=span(plan.position,yard.units[pad].position)
				list.append({"position":plan.position,"name":"%s   /   %.0f m"%[SHELF_NAMES[i],meters],
					"distance":meters,"label":SHELF_NAMES[i],"behind":tower_side(yard.units[pad],plan.position)})
	return list


static func valid(u:Dictionary) -> bool:
	var enabled=u.get("conditioning",false)
	var seconds=u.get("chilled",0.)
	if not enabled is bool or not seconds is float or not is_finite(seconds):return false
	return seconds>=0. and seconds<=CHECKOUT and (enabled or seconds==0.)


static func service(u:Dictionary,dt:float) -> void:
	# Test the actual dispatched load in each quarter-second of a fast
	# shift. A single missed interval must invalidate a previous pass.
	if not u.get("conditioning",false):return
	if not u.powered or -u.flow+.001<Catalog.CARDS.launch.kw+CHILL_KW:
		u.chilled=0.
	else:
		u.chilled=minf(CHECKOUT,u.get("chilled",0.)+dt)


static func ready(u:Dictionary) -> bool:
	return u.get("conditioning",false) and u.powered and u.get("chilled",0.)>=CHECKOUT and -u.flow+.001>=Catalog.CARDS.launch.kw+CHILL_KW


static func exclusion(yard,apron:int) -> String:
	if not apron:return "Install L01 on Departure Terrace."
	var at:Vector3=yard.units[apron].position
	var truck:Vector3=yard.fleet.rover
	if not truck.is_finite():truck=yard.parked
	if truck.is_finite() and span(at,truck)<PERSONNEL:
		return "Park Kestrel at least %d m from L01. Current distance is %d m."%[int(PERSONNEL),floori(span(at,truck))]
	for t:Dictionary in yard.fleet.lines.values():
		if span(at,yard.fleet.pose(t).origin)<PERSONNEL:
			return "Wait for Tern %02d to clear the %d m safety zone."%[t.id,int(PERSONNEL)]
	return ""

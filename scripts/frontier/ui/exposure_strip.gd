extends RefCounted
## A single live warning above the field instruments. Suit readings come
## from the simulation, so a cleared hazard can never replay from the queue.
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const ReturnWalk:=preload("res://scripts/frontier/sim/return_walk.gd")
var showing_protection:=false
var showing_dock_issue:=false
var active:=false
var _protection_time:=0.
var _kit_time:=0.

func tick(dt:float)->void:
	_protection_time=maxf(0.,_protection_time-dt)
	_kit_time=maxf(0.,_kit_time-dt)

func owns(label:String)->bool:
	# Only threshold crossings need a timer. Ongoing exposure, outages
	# and the last minutes of a reserve remain visible until resolved.
	if label in ["Prove your home","Existing colony   ·   Prove Hearth"]:
		_protection_time=10.
		return true
	if label.ends_with("   ·   30 minutes of kits left"):
		_kit_time=10.
		return true
	if label.ends_with("   ·   10 minutes of kits left") or label.ends_with("   ·   Shelter in place") or label.ends_with("   ·   Watch paused"):return true
	return label in ["Oxygen   30%","Oxygen   15%","Oxygen   5%","Oxygen exhausted","Oxygen deprivation","Low return margin","Hot surface","Heat exposure"]

func valve_target(w:Node)->bool:
	return w._target!=0 and w.prompt.ends_with("   Connect suit")

# A safe room stops exposure. Its 100% pressure reading says nothing
# about the suit waiting at the hatch, especially before the first grid.
func _departure(w:Node)->Dictionary:
	var p=w.pilot
	if p.oxygen_fraction()>.30:return {}
	var id:int=w.survival.suit_dock()
	var hatch:bool=w._dock and w.hab.pieces.get(w._dock,{}).get("kind") in ["hearth","airlock"]
	if not id and not hatch:return {}
	var issue:String=w.survival.dock_issue(id)
	if not issue and not hatch:return {}
	var title:="Suit empty" if p.reserve<=0. else "Suit %d%%"%p.oxygen_percent()
	var action:="Stay inside to refill"
	if issue:
		title+="   ·   "+issue
		var step:=""
		if p.reserve_fits():step="Release reserve"
		elif w.survival.can_fit_cartridge():step="Fit cartridge"
		elif w.return_walk.refill:step="Mark valve" if w.return_walk.refill.valve else "Mark refill"
		if p.reserve<=0.:action="Airlock drains health   ·   "+("Pack → "+step if step else "Stay inside")
		else:action="Pack → Equipment   ·   "+step if step else "Restore the dock before EVA"
	return {"mark":"oxygen","title":title,"action":action,"dock_issue":id!=0 and issue!=""}

# Show a bearing, never a refill or a promise about terrain. The foot
# deficit still refers to the valve or lock. No pin or focus is changed.
static func _transport(w:Node)->Vector3:
	var f=w.freight
	if w.work.mast or f.riding or not f.vehicle or not f.rover or not f.rover.parked:return Vector3.ZERO
	if f.swing.active or f.rover.jacked or f.tipped() or f.rover.high_centered or f.energy<=0.:return Vector3.ZERO
	var delta:Vector3=f.rover.global_position-w.actor.position
	var metres:=delta.length()
	if metres>=w.return_walk.point.distance_to(w.actor.position):return Vector3.ZERO
	if ceili(metres/ReturnWalk.EVA.WALK)>=ReturnWalk.walking_seconds(w):return Vector3.ZERO
	return delta

func _suit(w:Node)->Dictionary:
	if w.actor.comfortable:return _departure(w)
	var p=w.pilot
	var route=w.return_walk
	var heat:bool=not w.freight.riding and w.survival._heat_delay>0.
	var margin:bool=route.safe and route.urgent and not w.freight.riding
	var spare:int=route.walk_margin(w) if margin else 0
	var fraction:float=p.oxygen_fraction()
	var low:bool=not w.survival.station and (fraction<=.30 or margin)
	if not low and not heat:return {}
	var empty:bool=low and p.reserve<=0.
	var title:="Hot surface"
	var action:="Move clear"
	var bearing:=Vector2.ZERO
	if low:
		if empty:title="No oxygen"
		else:
			if fraction<=.05:title="O₂ critical"
			elif fraction<=.15:title="Oxygen %d%%"%ceili(fraction*100.)
			elif fraction<=.30:title="Low oxygen"
			else:title="Tank" if spare<0 else "Turn back"
			if w.freight.riding:title="Tank %d%%   ·   Riding"%p.oxygen_percent()
			title+="  "+ReturnWalk.duration(ReturnWalk.reserve_seconds(w))
		# The life panel checks the actual hose reach, ray and valve state.
		# Follow its current Connect action instead of guessing from distance.
		var b=w.book
		if b.visible and b.page=="life" and not b.rows.is_empty() and b.rows[0].id=="couple" and b.rows[0].verb=="Connect" and w.survival.station!=b.subject() and w.survival.at_valve(b.subject()):
			action="Connect suit"
		elif w.work.tool!="" and not w.work.mast and route.valve and w.survival.at_valve(route.id):
			action=w.controls.hint("back")+"   "+w.work.back_action()+" to reach valve"
		elif valve_target(w):
			# The full visor already shows the bound action below the gauge.
			action="Connect suit" if b.visible or w.map.visible or w.wheel.visible or w.visor.minimal else ""
		elif p.reserve_fits() and (fraction<=.15 or margin or not route.safe):
			if spare<0 and not empty:title=ReturnWalk.duration(-spare)+" short on foot"
			action="Release reserve in Pack → Equipment"
		elif margin and p.emergency:
			if spare<0:
				title=ReturnWalk.duration(-spare)+" short on foot"
				action="Return by transport   ·   Save reserve"
			else:action="Return now   ·   Save the reserve"
		elif route.safe:
			action="Reach the valve" if route.valve else "Reach the airlock"
			var delta:Vector3=route.point-w.actor.position
			if margin and not empty:
				if spare<0:
					var place:="Valve" if route.valve else "Airlock"
					var cab:=_transport(w)
					if cab!=Vector3.ZERO:
						action=place+" walk short by "+ReturnWalk.duration(-spare)+"   /   Kestrel"
						delta=cab
						if delta.length()<=12.:action+=" "+Sounding.distance(delta.length())
					else:
						action=ReturnWalk.duration(-spare)+" short on foot   ·   "+place
				elif p.sprinting:
					action="Walk to the valve" if route.valve else "Walk to the airlock"
			if empty and route.seconds>ceili(p.health/w.survival.SUFFOCATION):
				action="%d s left   ·   %s ~%d s"%[ceili(p.health/w.survival.SUFFOCATION),"Valve" if route.valve else "Airlock",route.seconds]
				if delta.length()>12.:action+="   %03d°"%Sounding.bearing(delta)
			elif delta.length()>12.:
				# The emergency bearing never replaces a scan focus or map pin.
				action+="   %03d°   ·   %s"%[Sounding.bearing(delta),Sounding.distance(delta.length())]
			if not heat and not w.freight.riding and not w.work.mast:
				var horizontal:=Vector2(delta.x,delta.z)
				if horizontal.length()>12.:bearing=horizontal.normalized()
		else:action="Reach air now" if empty else "Build an oxygen station on ice"
		if heat:
			title+="  ·  Heat"
			action="Move clear and "+("release reserve" if p.reserve_fits() else "reach air")
	if empty or (heat and w.survival._heat_delay>2.):title+="  ·  Health %d ↓"%p.health_points()
	return {"mark":"temperature" if heat and not empty else "oxygen","title":title,"action":action,"bearing":bearing}

## Freight and the visor must agree on the most urgent staffed home.
## The 30-minute advisory is temporary and never adds a persistent action.
static func watch_alarm(d,include_advisory:=false)->Dictionary:
	if d.roster.is_empty():return {}
	var worst:=0
	var level:=0
	var left:=INF
	var count:=0
	# Only staffed homes draw down kits. A home with a departing crew
	# can still have an old alarm stored in the save.
	for id in d.homes:
		var h:Dictionary=d.homes[id]
		if not h.alarm and not d.paused(id):continue
		if d.members(id).is_empty():continue
		var time:float=d.duration(id)
		var rank:=0
		if d.refuge(id):rank=4
		elif d.air_stop(id):rank=3
		elif time<=600.:rank=2
		elif include_advisory and time<=1800.:rank=1
		if not rank:continue
		count+=1
		if rank<level or (rank==level and time>=left):continue
		worst=id
		level=rank
		left=time
	if not worst:return {}
	return {"home":worst,"level":level,"left":left,"count":count}

func _district(w:Node)->Dictionary:
	var d=w.districts
	var watch:=watch_alarm(d,_kit_time>0.)
	if watch.is_empty():return {}
	var worst:int=watch.home
	var level:int=watch.level
	var count:int=watch.count
	var left:float=watch.left
	var where:String=d.name(worst)
	if where.length()>22:where="Hearth %03d"%worst
	if count>1:where+=" +%d"%(count-1)
	var state:="Kits "+ReturnWalk.duration(ceili(left))
	var action:=""
	if level==4:
		state="Shelter"
		action=d.kit_instruction(d.kit_balance(worst))
		if action=="":action=d.restart_shortage(worst)
		if action=="":action="Kits ready   ·   Restart at Hearth"
	elif level==3:
		state="No air"
		action="Restore water and power"
	else:action=d.watch_instruction(worst,level==1)
	return {"mark":"crew","title":where+"  ·  "+state,"action":action,"brief":"H%03d  "%worst+state}

func read(w:Node)->Dictionary:
	showing_protection=false
	if w.unlimited or w.pilot.health<=0.:return {}
	var alarm:=_suit(w)
	var district:=_district(w)
	if alarm.is_empty():alarm=district
	elif not district.is_empty():alarm.title+="    /    "+district.brief
	var s=w.survival
	if not w.sandbox and not s.protected_home and (_protection_time>0. or (s.grace>0. and s.grace<=120.)):
		showing_protection=true
		# A simultaneous shelter or suit alert also replaces the vitals notice.
		var state:="Protection  "+ReturnWalk.duration(ceili(s.grace)) if s.grace>0. else "No respawn"
		if not alarm.is_empty():
			alarm.action+=("    /    " if alarm.action else "")+state
			return alarm
		if s.grace<=0.:return {"mark":"home","title":"Protection ended  ·  No respawn","action":"Prove Hearth"}
		var rack:int=w.districts.migration_rack()
		if rack:
			return {"mark":"home","title":state,"action":"Supply kits at Hearth %03d before proof"%rack}
		return {"mark":"home","title":"Migration protection  "+ReturnWalk.duration(ceili(s.grace)),"action":"Prove Hearth with water, solar and a battery"}
	return alarm

## The amber plate belongs to the warning. Turning it with the compass
## leaves the two independent survey and atlas pointers untouched.
static func return_needle(alert:Dictionary,azimuth:float)->Vector2:
	var axis:Vector2=alert.get("bearing",Vector2.ZERO)
	return axis.rotated(-deg_to_rad(azimuth))

func _dial(v,at:Vector2,side:float,dir:Vector2)->void:
	var radius:=side*.42
	var tip:=dir*radius
	var beam:=tip.orthogonal()
	v.draw_arc(at,radius,0.,TAU,40,Color(v.INK,.48),maxf(1.3,side*.04),true)
	# Split the dart so the swept trailing edge stays clean on small panels.
	var nose:=at+tip*.91
	var tail:=at-tip*.63
	var notch:=at-tip*.28
	for sign_value in [-1.,1.]:
		v.draw_colored_polygon(PackedVector2Array([nose,tail+beam*(.55*sign_value),notch]),v.INK)

func draw(v,menu:=false)->void:
	showing_dock_issue=false
	var alert:=read(v.w)
	active=not alert.is_empty()
	if not active:return
	var box:=Rect2()
	var px:=24
	var pair:=false
	var offset:=17.
	if v.w.map.visible:
		# Replace the atlas title plate only. Journal, New marker and Back
		# start at span.x - 640 on both atlas and journal leaves.
		v.layout(Vector2(1450,950))
		box=Rect2(101.,14.,v.span.x-755.,82.)
		pair=true
		px=27
	else:
		var fixed:=false
		if v.w.book.visible:
			var b=v.w.book
			fixed=b.page in ["grid","station","orders"]
			v.layout(Vector2(1920,1080) if fixed else Vector2(1456,864))
			px=22 if fixed else 24
		var height:=29. if fixed else 34. if v.w.book.visible else 43.
		var limit:float=v.span.x-(300. if v.w.book.visible else 68. if menu else v._header_left()+34.)
		var width:float=v.measure(alert.title,px,v.strong)+v.measure(alert.action,px)+height+48.
		if width>limit and not menu:
			pair=true
			height=76.
			# At 648 virtual pixels leave 120 px for both bearings and
			# an 8 px gap above them, outside the reticle clearance.
			if alert.get("dock_issue",false) and v.span.y<676.:
				height=58.
				offset=14.
				px=22
			width=maxf(v.measure(alert.title,px,v.strong),v.measure(alert.action,px))+height+32.
		width=minf(width,limit)
		if menu:
			box=Rect2(v.center.x-width*.5,0. if v.w.book.visible else 12.,width,height)
		else:box=v._upper_slot(Vector2(width,height))
	if not box.has_area():return
	showing_dock_issue=alert.get("dock_issue",false)
	v._windows.append(box)
	var side:=box.size.y
	var x:=box.position.x+side+15.
	var y:=box.get_center().y
	var room:=box.end.x-x-13.
	while px>15 and maxf(v.measure(alert.title,px,v.strong),v.measure(alert.action,px))>room:px-=1
	while not pair and px>15 and v.measure(alert.title,px,v.strong)+v.measure(alert.action,px)+20.>room:px-=1
	v.draw_rect(box,v.ENAMEL)
	v.draw_rect(Rect2(box.position,Vector2.ONE*side),v.warn)
	var face:=box.position+Vector2.ONE*side*.5
	# A menu or accelerated shift has no live compass. Never reuse its
	# last heading for the small instrument above a page.
	var needle:=Vector2.ZERO if menu or v.w.fast>0 else return_needle(alert,v._az)
	if needle==Vector2.ZERO:v._mark(alert.mark,face,side*.77,v.INK)
	else:_dial(v,face,side,needle)
	v.copy(Vector2(x,y-offset if pair else y),alert.title,px,v.warn,v.strong)
	var action_x:float=x if pair else x+v.measure(alert.title,px,v.strong)+20.
	v.copy(Vector2(action_x,y+offset if pair else y),alert.action,px,v.CERAMIC)

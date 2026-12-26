class_name SiteFabricator
extends Node3D
## Projection, contact selection and survey-mast camera. It never mutates a
## construction plan. FieldYard receives a fresh request for each confirmation.
const Yard := preload("res://scripts/sim/yard.gd")
const Works := preload("res://scripts/structures/field_works.gd")
const Foundation := preload("res://scripts/sim/foundation.gd")
const Book := preload("res://scripts/ui/construction.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Grid := preload("res://scripts/sim/grid.gd")
const Line := preload("res://scripts/sim/production.gd")
const ControlDeck := preload("res://scripts/input/bindings.gd")
const Spall:=preload("res://scripts/world/spall.gd")
const RECLAIM_TIME := .67
const SETTLEMENT := Vector3(17.,0.,-8.)
const SNAP := 9.
const MAST_RANGE := 86.
const HOVER := 1.56
const ANGLE := PI/12.
const REACH_STEP := .8
const REACH_LIMIT := 12.
const VALID := Color("6ef4de")
const INVALID := Color("ff6044")
signal placed(id: int)
signal changed

var game: Node
var controls: ControlDeck
var yard: Yard
var camp: Works
var camera: Camera3D
var mode := ""
var selected := 0
var target := 0
var plan := {}
var approach:={}
var yaw := 0.
var _turned:=false
var heading := 0.
var ghost: Node3D
var material: ShaderMaterial
var auto_wire := true
var nearest := 0
var snapped := ""
var link_path := PackedVector3Array()
var next_rail:={}
var site_hints: Array[Dictionary]=[]
var next_hints: Array[Dictionary]=[]
var note := ""
var detail := ""
var valid := false
var hold := 0.
var hold_duration:=RECLAIM_TIME
var boulder:Dictionary={}
var _last_cut:=Vector3i.MAX
var last_built := 0
var previous := ""
var aerial := 0
var pivot := Vector3.ZERO
var height := 27.
var _tilt := -.99
var reach_offset := 0.
var _confirm := false
var _repeat_confirm := false
var _reclaiming := false
var _adjusting := ""
var _adjust_delay := 0.
var _held_target := 0
var _time := 0.
var _guide_ticket := ""
var _history: Array[int]=[]


func setup(field: Node) -> void:
	name="Survey tools"
	game=field
	controls=field.inputs
	controls.navigation_reset.connect(_cancel_input)
	yard=field.yard
	camp=field.camp
	camera=field.camera


func operating() -> bool:
	return not mode.is_empty() or aerial!=0


func can_repeat() -> bool:
	return mode not in ["","reclaim","hearth","crew_wing","workshop","launch","gallery"]


func _exit_tree() -> void:
	if controls: controls.build_context(false)


func _cancel_input() -> void:
	_confirm=false
	_repeat_confirm=false
	_reclaiming=false
	_adjusting=""
	hold=0.


func _release() -> void:
	if is_instance_valid(ghost):
		remove_child(ghost)
		ghost.queue_free()
		ghost=null
	material=null
	selected=0
	target=0
	mode=""
	_cancel_input()
	_held_target=0
	_last_cut=Vector3i.MAX
	boulder={}
	hold_duration=RECLAIM_TIME
	controls.build_context(false)
	reach_offset=0.
	valid=false
	plan={}
	approach={}
	site_hints.clear()
	next_hints.clear()
	next_rail.clear()
	note=""
	detail=""
	nearest=0
	link_path.clear()
	_guide_ticket=""


func cancel(all := false) -> void:
	if not all and selected!=0:
		selected=0
		plan={}
		link_path.clear()
		changed.emit()
		return
	var was_empty:=mode.is_empty()
	_release()
	if all or was_empty: leave_mast()
	changed.emit()


func equip(kind: String, from := 0) -> void:
	if not Book.available(kind): return
	_release()
	mode=kind
	controls.build_context(can_repeat())
	_turned=false
	selected=from
	previous=kind
	if not Book.TOOLS.has(kind):
		_make_ghost(kind)
		yaw=Grid.face_sun(yard.time) if mode=="solar" else 0.
		if kind=="digger":
			for mineral: String in Catalog.SEAMS:
				if not yard.sandbox and Catalog.Book.RULES[mineral][1]>yard.phase: continue
				for seam in Catalog.deposits(yard.field,mineral):
					site_hints.append({"position":seam,"name":Catalog.noun(mineral)})
		elif kind=="launch":
			site_hints.append({"position":yard.field.site(Yard.RangeSite.SITE),"name":"Departure Terrace"})
		elif kind=="gallery":site_hints=Yard.RangeSite.hints(yard,yard.closest("launch",Vector3.ZERO))
		elif kind=="hearth" and yard.closest("hearth",SETTLEMENT,60.)==0:
			site_hints.append({"position":yard.field.ground(Foundation.xz(SETTLEMENT)),"name":"Landing Bench"})
		elif kind=="solar": site_hints.append({"position":yard.field.site("Sun Saddle"),"name":"Sun Saddle"})
		elif Catalog.CARDS[kind].has("collar"):
			var parent: String=Catalog.CARDS[kind].collar
			for u: Dictionary in yard.units.values():
				if u.kind==parent and yard.collar(u.id)==0:
					site_hints.append({"position":u.position+Vector3.BACK.rotated(Vector3.UP,u.yaw)*9.,"name":"Rear collar"})
	changed.emit()


func _make_ghost(kind: String) -> void:
	# Use only the visible geometry of the posed rig. Omitting the live
	# door lights, collision, label and glass overrides keeps the projection
	# independent of an actual commissioned object using the same meshes.
	var rig:=Works.assembly(kind,"ore",false)
	if kind=="iris":rig.sample(1.,Vector3.FORWARD,false,0.,0.,yard.time)
	ghost=Node3D.new()
	ghost.name="Projection"
	ghost.hide()
	add_child(ghost)
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/site_preview.gdshader")
	material.set_shader_parameter("height",Catalog.CARDS[kind].height)
	for item: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		var xform:=item.transform
		var include:=item.visible
		var ancestor:=item.get_parent()
		while ancestor!=rig:
			if ancestor is Node3D:
				xform=ancestor.transform*xform
				include=include and ancestor.visible
			ancestor=ancestor.get_parent()
		if not include: continue
		var part:=MeshInstance3D.new()
		if kind=="iris":part.name=item.name
		part.mesh=item.mesh
		part.transform=xform
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if DisplayServer.get_name()!="headless": part.material_override=material
		ghost.add_child(part)
	rig.free()


func use_mast(mast := 0) -> bool:
	if aerial!=0:
		leave_mast()
		return true
	if mast==0: mast=yard.closest("mast",game.actor.position,36.,true)
	if mast==0 or not yard.units.has(mast) or not yard.units[mast].powered:
		game.report("Survey view","Move within 36 m of a powered survey relay.")
		return false
	aerial=mast
	heading=game.actor.yaw
	pivot=yard.units[aerial].position
	_tilt=-1.05
	height=26.
	game.lamp.visible=false
	controls.clear()
	camera.reset_physics_interpolation()
	changed.emit()
	return true


func leave_mast() -> void:
	if aerial==0: return
	aerial=0
	camera.transform=game.actor.eye_transform()
	camera.fov=game.fov
	controls.clear()
	camera.reset_physics_interpolation()
	changed.emit()


func survey_camera(dt: float, move: bool) -> void:
	if not yard.units.has(aerial) or not yard.units[aerial].powered:
		leave_mast()
		game.report("Survey signal lost","Restore power to the relay.")
		return
	var base: Vector3=yard.units[aerial].position
	if move:
		var delta:=controls.look(dt,.82)
		heading=wrapf(heading-delta.x,-PI,PI)
		_tilt=clampf(_tilt-delta.y,-1.515,-.46)
		var axis:=controls.walk()
		var rate:=height*.64*(1.92 if controls.sprint() else (.32 if controls.held("slow") else 1.))
		pivot+=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,heading)*dt*rate
		var mounted: Vector2=Foundation.xz(pivot-base).limit_length(MAST_RANGE)
		pivot=yard.field.ground(Foundation.xz(base)+mounted)
		if controls.held("jump"): height=clampf(height+( -1. if controls.held("slow") else 1.)*dt*27.,9.,68.)
	camera.fov=54.
	var aim:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,_tilt)
	var eye:=pivot+aim.z*height
	eye.y=maxf(yard.field.height(eye.x,eye.z)+2.7,eye.y)
	camera.transform=Transform3D(aim,eye)


func _adjust(op: String) -> void:
	if op=="map" or op=="camera":
		reach_offset=clampf(reach_offset+(REACH_STEP if op=="map" else -REACH_STEP),-REACH_LIMIT,REACH_LIMIT)
		return
	var sign_turn:=1 if op=="left" else -1
	if not _turned and plan.has("yaw"): yaw=plan.yaw
	_turned=true
	yaw=wrapf(yaw+sign_turn*(deg_to_rad(2.) if controls.held("slow") else ANGLE),-PI,PI)
	game.audio.one("select","Interface",-3.,1.08)


func _repeat_adjustment(dt: float) -> void:
	if _adjusting=="": return
	if not controls.held(_adjusting) or not ghost:
		_adjusting=""
		return
	if _adjusting in ["map","camera"] and (aerial!=0 or not controls.held("slow")):
		_adjusting=""
		return
	_adjust_delay-=dt
	if _adjust_delay<=0.:
		_adjust(_adjusting)
		_adjust_delay=.105


func input(event: InputEvent) -> bool:
	if not operating(): return false
	if controls.pressed(event,"back"):
		cancel()
		game.audio.one("select","Interface")
		return true
	if ghost:
		for op: String in ["left","right","map","camera"]:
			if op in ["map","camera"] and (aerial!=0 or not controls.held("slow")): continue
			if not controls.pressed(event,op,true): continue
			_adjust(op)
			# Digital pads don't send keyboard echo. Hold for a continuous
			# adjustment, but never repeat a placement or a dismantle.
			if event is InputEventJoypadButton:
				_adjusting=op
				_adjust_delay=.37
			return true
	if controls.pressed(event,"camera"):
		use_mast()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var direction:=1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
		if aerial!=0: height=clampf(height-3.*direction,9.,68.)
		elif ghost: _adjust("map" if direction>0. else "camera")
		return true
	if mode=="":
		if controls.pressed(event,"use") or controls.tool_pressed(event):
			_confirm=true
			return true
		return false
	if controls.pressed(event,"survey") and ghost:
		auto_wire=not auto_wire
		game.audio.one("select","Interface")
		return true
	if controls.pressed(event,"use") or controls.tool_pressed(event):
		_confirm=true
		_repeat_confirm=can_repeat() and controls.held("run")
		return true
	return event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT


func _avoid() -> Array:
	var rover=game.pilot.rover
	return [
		{"position":game.actor.position,"size":Vector2(1.1,1.1),"yaw":0.,"reason":"Suit","id":-4},
		{"position":rover.position,"size":Vector2(3.35,5.65),"yaw":rover.rotation.y,"reason":"Kestrel","id":-5}]


func floor_point() -> Vector3:
	if aerial!=0: return pivot
	var eye:=camera.position
	var ray: Vector3 = -camera.basis.z
	var flat:=Vector3(ray.x,0.,ray.z).normalized()
	var reach:=Yard.MAX_REACH
	var dz:=ray.y/maxf(.0001,Vector2(ray.x,ray.z).length())
	# Solve the first terrain intersection. It remains stable when the
	# projected mesh spans an existing collider or a pressure collar.
	const STEP:=.25
	var i:=1.
	var previous:=INF
	var least:=INF
	var close:=0.
	while i<=reach+.00001:
		var p:=eye+flat*i
		var delta:=p.y+dz*i-yard.field.height(p.x,p.z)
		if delta<=0.:
			var low:=maxf(0.,i-STEP)
			for n in 7:
				var mid: float=(i+low)*.5
				p=eye+flat*mid
				if p.y+dz*mid<=yard.field.height(p.x,p.z): i=mid
				else: low=mid
			reach=i
			break
		# Hold a grazing ray at a crest instead of projecting it across
		# the whole valley when its sampled height misses by millimetres.
		if delta>previous and least<.012:
			reach=close
			break
		if delta<least:
			least=delta
			close=i
		previous=delta
		i+=STEP
	return yard.field.ground(Foundation.xz(eye+flat*clampf(reach+reach_offset,2.25,Yard.MAX_REACH)))


func _row_snap(point: Vector3) -> Dictionary:
	var result:={}
	if mode=="overpass" or not Catalog.CARDS[mode].get("rail",false): return result
	var best:=2.62
	for u: Dictionary in yard.units.values():
		if not Catalog.CARDS[u.kind].get("rail",false): continue
		var distance:=point.distance_to(u.position)
		if distance>72.: continue
		var local: Vector3=(point-u.position).rotated(Vector3.UP,-u.yaw)
		if u.kind=="overpass":
			if absf(local.z)>best or absf(local.x)<26.5:continue
			var extension:Vector3=u.position+Vector3.RIGHT.rotated(Vector3.UP,u.yaw)*signf(local.x)*maxf(31.,snappedf(absf(local.x),1.))
			var separation:=Foundation.xz(point-extension).length()
			if separation<best:
				result={"position":extension,"yaw":u.yaw,"machine":u.id}
				best=separation
			continue
		if u.kind=="junction" and local.z>6.5 and absf(local.x)<best:
			best=absf(local.x)
			var branch: Vector3=u.position+Vector3.BACK.rotated(Vector3.UP,u.yaw)*maxf(SNAP,snappedf(local.z,1.))
			var merging:=mode=="digger" or cos(yaw-u.yaw-PI*.5)>.71
			result={"position":branch,"yaw":u.yaw+(PI*.5 if merging else -PI*.5),"machine":u.id}
			continue
		var nearest_x:=signf(local.x)*maxf(SNAP,snappedf(absf(local.x),1.))
		if mode=="digger" and nearest_x>0: continue
		if absf(nearest_x)<=SNAP+1.1: nearest_x=signf(nearest_x)*SNAP
		var snap: Vector3=u.position+Vector3.RIGHT.rotated(Vector3.UP,u.yaw)*nearest_x
		var gap:=Foundation.xz(snap-point).length()
		if gap<best-.001 or (not result.is_empty() and absf(gap-best)<.001 and distance<point.distance_to(yard.units[result.machine].position)):
			best=gap
			result={"position":snap,"yaw":u.yaw,"machine":u.id}
	return result


func _site() -> void:
	var point:=floor_point()
	var angle:=yaw
	snapped=""
	next_rail={}
	if not controls.held("slow"):
		point=point.snapped(Vector3(.5,0,.5))
		if mode=="hearth" and not site_hints.is_empty() and Foundation.xz(point-SETTLEMENT).length()<4.75:
			point=SETTLEMENT
			snapped="Landing Bench"
		if mode in ["digger","launch","gallery"]:
			for hint: Dictionary in site_hints:
				var gap:=6. if mode!="digger" else 2.5
				if Foundation.xz(point-hint.position).length()<gap and (aerial!=0 or game.actor.position.distance_to(hint.position)<=Yard.MAX_REACH):
					point=hint.position
					snapped=hint.name
					break
		var lane:=_row_snap(point)
		if not lane.is_empty() and (not _turned or absf(angle_difference(yaw,lane.yaw))<.001):
			point=lane.position
			angle=lane.yaw
			snapped="Aligned with "+tag(lane.machine)
	plan=yard.preview(mode,point,angle,_avoid())
	approach={}
	if mode in ["depot","dispatch"] and (yard.phase>=2 or yard.sandbox):
		approach=yard.fleet.planner.approach(plan)
	if plan.parent!=0:
		snapped="Rear collar"
		if aerial==0 and game.actor.position.distance_to(plan.position)>Yard.MAX_REACH:
			plan.ok=false
			plan.message="Move closer to the rear collar."
	valid=plan.ok
	note=plan.message
	if valid and snapped!="": note=snapped
	if valid and not approach.is_empty() and approach.open==0:
		note="Rotate or move to clear the Tern lane."
		if mode=="depot":note="Storage available. Clear a side for truck access."
	ghost.position=plan.position
	ghost.rotation.y=plan.yaw
	ghost.show()
	material.set_shader_parameter("signal_color",VALID if valid else INVALID)
	material.set_shader_parameter("elevation",plan.position.y)
	detail=""
	if mode=="hearth": _growth()
	elif mode=="solar":
		var s:=yard.grid.panel_at(plan.position,plan.yaw,yard.time)
		var later:=yard.grid.panel_at(plan.position,plan.yaw,yard.time+300.)
		detail="Now  %.2f kW      +5 min  %.2f kW"%[s.kw,later.kw]
		if valid and s.reason!="": note=s.reason
	elif mode=="iris":
		var read:=yard.grid.dish_at(plan.position,yard.time)
		var later:=yard.grid.dish_at(plan.position,yard.time+300.)
		detail="Mirror light   %.0f%%    /    +5 min  %.0f%%"%[read.aperture*100.,later.aperture*100.]
		if valid and read.reason!="":note=read.reason
		# These two surveyed pivots are independent in the projection.
		# Keep the bearing on both. Only the crown follows elevation.
		var ray:=ghost.basis.inverse()*Grid.sun(yard.time)
		var bearing:=Basis(Vector3.UP,atan2(-ray.x,-ray.z))
		ghost.get_node("Azimuth").basis=bearing
		ghost.get_node("Elevation").basis=bearing*Basis(Vector3.RIGHT,asin(clampf(ray.y,0.,1.)))
	elif mode=="helios":
		detail="350 W continuous   /   %s"%("Sandbox" if yard.sandbox else "Spares left  %d"%yard.field_spares())
	elif mode=="receiver":
		var window:=Grid.Meridian.window(plan.position,yard.time)
		var ray:=Grid.Meridian.from_head(plan.position,window.peak).normalized()
		var issue:=yard.grid._blocker(plan.position+Grid.Meridian.HEAD,ray,-1)
		detail="Current pass   /   %.0f s left"%window.remaining if window.open else "Next pass in %.0f s   /   %.0f s link"%[window.until,window.duration]
		if issue!="":note="Peak blocked   /   "+issue
	elif mode=="digger" and plan.mineral!="":
		var time: float=Catalog.Book.RULES[plan.mineral][2]
		detail="%s    /    %.1f per min"%[Catalog.noun(plan.mineral),60./time]
	if mode=="launch" and yard.parked.is_finite() and not yard.unlimited:
		var distance:float=game.orders.dock_distance(yard.parked.distance_to(plan.receiving))
		detail="Kestrel to stand    %.1f / 12 m"%distance
	if mode=="gallery" and valid:
		var apron:int=yard.closest("launch",point)
		if apron and Yard.RangeSite.tower_side(yard.units[apron],plan.position):
			detail="Partial view until liftoff   /   Service tower"
	if mode=="overpass" and valid:detail="48 m rack    /    11.6 m road opening    /    4.8 m clearance"
	if not valid and note.begins_with("Boulder") and (yard.phase>=2 or yard.sandbox):
		detail="Use Dismantle on foot to split the rock."
	if valid and Catalog.CARDS[mode].get("rail",false) and mode!="digger":
		_rail_guide()
	if valid:
		var supplied:=yard.from_rover(mode,plan.position,plan.yaw)
		if not supplied.is_empty():
			var warning:="From Kestrel   %.0f kg"%Line.mass(supplied)
			detail=warning if detail.is_empty() else detail+"    /    "+warning
	nearest=0
	var best:=24.
	if auto_wire and not plan.parent:
		for u: Dictionary in yard.units.values():
			var d:=Catalog.span(plan,u)
			if d<best:
				nearest=u.id
				best=d


func _rail_guide() -> void:
	var end:Dictionary=plan.duplicate()
	end.id=-100
	if mode=="cold":end.recipe="oxygen_liquid"
	var closest:=29.
	var sender:=0
	for u:Dictionary in yard.units.values():
		if not Catalog.CARDS[u.kind].get("rail",false):continue
		var offset:Vector3=end.position-u.position
		var d:=offset.length()
		if d>=closest or d<5.:continue
		var forward:=Catalog.axis(u,"B",false)
		if forward.dot(offset)<d*.59 or Catalog.axis(end,"A",true).dot(offset)<d*.59:continue
		if Yard.Turnout.sockets(u,yard.lines,false).is_empty():continue
		if not ((yard.phase>=2 or yard.sandbox) and Yard.Work.follows(u,end)) and not Line.can_connect(u,end):continue
		closest=d
		sender=u.id
	if not sender:return
	next_rail=yard.between(yard.units[sender],end)
	if next_rail.ok:
		detail="Possible conveyor from %s   /   %.1f m"%[tag(sender),next_rail.length]
	else:
		detail="Conveyor from "+tag(sender)+"    /    "+next_rail.message


func _growth() -> void:
	var ticket:="%v/%f/%d"%[plan.position,plan.yaw,yard.revision]
	if ticket!=_guide_ticket:
		next_hints.clear()
		for extension in ["crew_wing","workshop"]:
			var pos: Vector3=plan.position+Vector3.BACK.rotated(Vector3.UP,plan.yaw)*10.*(1+next_hints.size())
			var hint:=yard.survey.plan(extension,pos,plan.yaw,yard.obstacles(),true)
			next_hints.append(hint)
		_guide_ticket=ticket
	detail="Room for both wings"
	for hint in next_hints:
		if not hint.ok:
			detail="Future "+Catalog.noun(hint.kind).to_lower()+" blocked"
			break


func tag(id: int) -> String:
	if yard.units.has(id): return "%s / %02d"%[Catalog.CARDS[yard.units[id].kind].code,id]
	if yard.lines.has(id): return "Conveyor %02d"%id
	if yard.leads.has(id): return "Lead %02d"%id
	return "Site %02d"%id


func _links() -> void:
	next_rail={}
	valid=false
	detail=""
	link_path.clear()
	if selected and not yard.units.has(selected): selected=0
	var span:=67. if aerial!=0 else 21.
	if mode=="wire": span=198.
	if mode=="rail": span=119.
	if mode=="wire" and selected>0 and yard.units[selected].kind=="pylon": span=1410.
	if mode=="reclaim":
		boulder={}
		hold_duration=RECLAIM_TIME
		if not aerial and (yard.phase>=2 or yard.sandbox):
			boulder=game.valley.geology.target(camera.global_position,-camera.global_basis.z,game.actor.get_rid())
			if not boulder.is_empty():
				target=0
				hold_duration=.59+.255*boulder.cost
				valid=game.energy>=.05+.01*boulder.cost
				note="Hold to split boulder" if valid else "Recharge the suit to use the splitter."
				detail="%d%% suit charge    /    Loose rock only"%boulder.cost
				return
	target=camp.aim(camera,game.actor,span,mode=="reclaim")
	if mode=="reclaim":
		note="Aim at an installation or track to reclaim."
		if not aerial and (yard.phase>=2 or yard.sandbox):note="Aim at equipment or a boulder to clear."
		valid=yard.units.has(target) or yard.lines.has(target)
		if valid:
			note="Hold to reclaim "+(Catalog.noun(yard.units[target].kind)+"  ·  "+tag(target) if yard.units.has(target) else tag(target))
			var obj: Dictionary=yard.units.get(target,yard.lines.get(target,{}))
			detail=("%d frame"%obj.cost if obj.cost==1 else "%d frames"%obj.cost)+"     /     Stores remain on site"
			if yard.collar(target)!=0:
				note="Detach the rear wing first."
				valid=false
		return
	var rail:=mode=="rail"
	if not selected:
		note="Select an output machine." if rail else "Select a power socket."
		if not yard.units.has(target): return
		var u: Dictionary=yard.units[target]
		if rail and not Catalog.CARDS[u.kind].get("rail",false):
			note="This installation has no sled port."
			return
		note="From "+tag(target)
		detail=Catalog.noun(u.kind)
		valid=true
		return
	var src: Dictionary=yard.units[selected]
	var start:=Catalog.power_point(src)+Vector3.UP*HOVER
	if rail: start=Catalog.port(src,"B")
	link_path.append(start)
	if target==selected or not yard.units.has(target):
		note="Select a receiving machine." if rail else "Select the second socket."
		var point:=floor_point()
		detail="From "+tag(selected)+"    /    %.1f m"%start.distance_to(point)
		link_path.append(point+Vector3.UP*.34)
		return
	var dest: Dictionary=yard.units[target]
	link_path.append(Catalog.power_point(dest)+Vector3.UP*HOVER)
	var distance:=Catalog.span(src,dest)
	if rail:
		var path:=yard.rail_check(selected,target)
		note=path.message
		valid=path.ok
		if valid:
			link_path=path.points
			distance=path.length
		elif path.has("points"):
			link_path=path.points
			next_rail=path
	else:
		note=yard.link_check(selected,target)
		valid=note.is_empty()
		if valid: note="Connect power"
	detail="%s    to    %s    /    %.1f m"%[tag(selected),tag(target),distance]


func step(dt: float) -> void:
	_time+=dt
	if not operating() or not game.free_look:
		_cancel_input()
		return
	if mode=="":
		if _confirm:
			var id:=camp.aim(camera,game.actor,110.)
			if yard.units.has(id): game.inspect(id)
			else: game.screen_requested.emit("build")
		_confirm=false
		return
	_repeat_adjustment(dt)
	if ghost: _site()
	else: _links()
	var commit:=_confirm
	_confirm=false
	if mode=="reclaim":
		# A resting finger, or a trigger held through a menu, cannot arm a
		# destructive action. Use the same deliberate press as placement.
		_reclaiming=(commit or _reclaiming) and controls.tool_held()
		var cut:Vector3i=boulder.get("id",Vector3i.MAX)
		if _held_target!=target or _last_cut!=cut:
			hold=0.
			_held_target=target
			_last_cut=cut
		if valid and _reclaiming: hold+=dt
		else: hold=0.
		if hold<hold_duration:return
		hold=0.
		_reclaiming=false
	elif not commit: return
	if not valid:
		game.audio.one("select","Interface",-2.,.57)
		controls.rumble(.14,.25,.13)
		return
	if mode=="reclaim":
		if not boulder.is_empty():_split()
		else:recover(target)
		return
	if not ghost and not selected:
		selected=target
		game.audio.one("select","Interface")
		return
	var id:=0
	if ghost:
		id=yard.construct(mode,plan.position,plan.yaw,_avoid(),auto_wire)
	elif mode=="wire": id=yard.wire(selected,target)
	else: id=yard.rail(selected,target)
	if id<1:
		game.report("Cannot install",yard.last_error)
		return
	last_built=id
	_history.append(id)
	game.audio.one("lock","Machinery",-2.,1.22)
	controls.rumble(.28,.32,.12)
	var label: String=Book.spec(mode).name
	var line: String=tag(id)
	if ghost:
		var connected:=yard.adjacent(id,yard.leads)
		if not connected.is_empty():
			var edge:Dictionary=yard.leads[connected[0]]
			line+="    /    Linked to "+tag(edge.b if edge.a==id else edge.a)
		elif mode=="hearth" and auto_wire:
			line+="    /    Place an array within 24 m."
		else:line+="    /    Connect a power lead."
	if not ghost: line+="    /    "+tag(selected)+" to "+tag(target)
	game.report(("Deploying "+label.to_lower()) if ghost else (label+" installed"),line)
	placed.emit(id)
	if _repeat_confirm:
		if not ghost: selected=target
	else: _release()
	changed.emit()


func _split() -> void:
	if not game.valley.geology.clear_rock(boulder.id):return
	game.energy=maxf(0.,game.energy-.01*boulder.cost)
	var chips:=Spall.new()
	game.valley.add_child(chips)
	chips.begin(game.valley.geology,boulder,game.quality)
	game.hands.event(&"place")
	game.audio.one("lock","Suit",-1.,.64)
	controls.rumble(.66,.41,.26)
	game.report("Boulder split","Cleared the site. Suit charge   %d%%"%roundi(100.*game.energy))
	_release()
	changed.emit()


func recover(id: int) -> bool:
	var label:=tag(id)
	var amount:=yard.dismantle(id,game.actor.position,game.pilot.rover.position)
	if amount<0:
		game.report("Cannot reclaim",yard.last_error)
		return false
	game.audio.one("latch","Machinery",-1.,.8)
	game.report(label+" reclaimed","One build frame returned." if amount==1 else "%d build frames returned."%amount)
	_history.erase(id)
	if aerial==id: leave_mast()
	if mode=="reclaim": _release()
	changed.emit()
	return true


func undo() -> void:
	while not _history.is_empty():
		var id:=_history[-1]
		if yard.units.has(id) or yard.leads.has(id) or yard.lines.has(id):
			recover(id)
			return
		_history.pop_back()
	game.report("Nothing to undo","Use Dismantle to reclaim an existing installation.")

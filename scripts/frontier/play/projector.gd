extends Node3D
## Building, excavation and routing use the same world-space ray and pivot.
## Geometry displayed in the visor is exactly the transaction committed on use.
const Miniature:=preload("res://scripts/frontier/play/miniature.gd")
const BrushTrace:=preload("res://scripts/frontier/play/brush_trace.gd")
const Operator:=preload("res://scripts/frontier/dig/operator.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
var _budget:=preload("res://scripts/frontier/industry/order_budget.gd").new()
var shared_parts:={}
var skid:=0
var course:={}
var w:Node
const Change:=preload("res://scripts/frontier/ui/change_review.gd")
const Guides:=preload("res://scripts/frontier/sim/alignment.gd")
var guides:=[]
var access:={}
var moving:=0
var repeat_build:=false
var outlines:=preload("res://scripts/frontier/play/site_outlines.gd").new()
var tool:=""
var kind:=""
var recipes:Array[String]=[]
var first_recipe:=""
var first_runs:=0
var yaw:=0
var paint:=0
var style:="single"
var far_corner:=Vector3.ZERO
var nudge:=Vector3.ZERO
var locked:=false
var fixed:=Vector3.ZERO
var anchor:={}
const FirstLine:=preload("res://scripts/frontier/sim/first_line.gd")
var _port_grace:=0.
var _held_terminal:=0
var _port_aim:=Vector3.ZERO
var _source_hits:=0
var linked_hose:=false
var power_receipt:=false
var _paid_line:=0
var _paid_until:=0.
var start:=0
var via:=[]
var _support:=Vector3.INF
var tier:=1
var filter:=""
var plan_index:=-1
const CopyArea:=preload("res://scripts/frontier/play/copy_area.gd")
var selection_mode:="piece"
var selection:=[]
var size_m:=Vector3(4.,4.,6.)
var slope:=0.
var title:=""
var subtitle:=""
var solar_outlook:={}
var problem:=""
var target:=0
var mast:=0
var remote:=0
var focus:=Vector3.ZERO
var tilt:=-.84
var direction:=0.
var altitude:=17.
var _point:=Vector3.ZERO
var _stroke:=ImmediateMesh.new()
var _glow:=ImmediateMesh.new()
var _active:=[]
var _wires:=[]
var _op:={}
var _route:={}
var _review_line:={}
var _timer:=0.
var _repeat:=0.
var _cooldown:=0.
var _offset:=0.
var _fine:=false
var _previous:={}
var _proposal:={}
var _boxes:=[]
var _paths:=[]
var terminals:=[]
var _last_ray:={}
var _built:Array=[]
var installed:=false
var _ghost:Node3D
var _repeats:Array[Node3D]=[]
var _ghost_kind:=""
var _signal:=ShaderMaterial.new()
const READY:=Color("6af1d2")
const FAIL:=Color("ff8058")
const PALE:=Color("ffcf77")

func setup(owner:Node)->void:
	w=owner
	add_child(outlines)
	_signal.shader=preload("res://shaders/field_projection.gdshader")
	for mesh in [_stroke,_glow]:
		var part:=MeshInstance3D.new()
		add_child(part)
		part.mesh=mesh
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo=true
		m.no_depth_test=mesh==_stroke
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.render_priority=30 if mesh==_stroke else 25
		part.material_override=m

func select(mode:String,key:="",plan:=-1)->void:
	cancel(false)
	tool=mode
	kind=key
	if mode=="stamp":plan_index=plan
	if mode=="link":
		w.net_view.ports(key)
		filter="water" if key=="pipe" and w.era()<3 else ""
		if filter=="water":tier=1 # Field hoses cannot inherit an industrial belt tier.
	if mode=="place":
		if key in w.net.cards and key not in ["digger","bore","oxy_station"]:
			recipes=w.net.processes_for(key,"",w.era(),w.sandbox)
			if not recipes.is_empty():first_recipe=recipes.front()
		var forward:Vector3=-w.camera.global_basis.z
		yaw=posmod(roundi(atan2(-forward.x,-forward.z)/(PI*.5))+2,4)
		if key=="roadheader":yaw=posmod(yaw+2,4)
	if mode=="earth":
		size_m=Vector3.ONE*2. if key in ["dig","fill"] else Vector3(6,5,8)
		yaw=posmod(roundi(w.actor.yaw/(PI*.5)),4)
		if key=="tunnel":_offset=-.5
	w.controls.build_context(true)
	_timer=0.

func survey_drive(id:int)->void:
	select("drive","roadheader")
	skid=id
	var m:Dictionary=w.net.machines[id]
	course=m.get("drive",{}).get("plan",Operator.Course.STANDARD).duplicate()

func cancel(exit_mast:=true)->void:
	w.marking_home=false
	moving=0
	repeat_build=false
	if mast and w.visor.headline==_survey_label():w.visor.duration=0.
	_built=[]
	installed=false
	shared_parts={}
	tool=""
	skid=0
	course={}
	terminals=[]
	_clear_ghost()
	kind=""
	recipes.clear()
	first_recipe=""
	first_runs=0
	title=""
	subtitle=""
	problem=""
	nudge=Vector3.ZERO
	locked=false
	anchor.clear()
	start=0
	linked_hose=false
	power_receipt=false
	_paid_line=0
	_held_terminal=0
	_source_hits=0
	_port_grace=0.
	via=[]
	_review_line={}
	_support=Vector3.INF
	selection=[]
	selection_mode="piece"
	_offset=0.
	_previous={}
	# Selecting a different tool and drawing can precede its first aim tick.
	# Never display the previous footprint or receipt against the new tool.
	_proposal={}
	_active=[]
	_wires=[]
	_boxes=[]
	_paths=[]
	guides=[]
	access={}
	plan_index=-1
	_stroke.clear_surfaces()
	_glow.clear_surfaces()
	w.net_view.ports("")
	w.controls.build_context(false)
	if exit_mast:
		# A second input can arrive before the next physics tick restores
		# the eye. Retire the survey ray along with the camera controls.
		if mast:w.camera.transform=w.actor.eye_transform()
		mast=0
		remote=0
		w.hab_view.isolate()

func back_action()->String:
	if reviewing_route():return "Restore points"
	if not via.is_empty():return "Undo waypoint"
	if start:return "Clear source"
	if not anchor.is_empty():return "Reset anchor"
	if locked:return "Unlock aim"
	return "Put away"

func _panel_series()->bool:
	return kind in w.hab.catalog and w.hab.catalog[kind].shape in ["floor","roof","wall","rail"]

func repeat_option()->bool:
	return tool=="place" and not moving and kind not in ["hearth","kestrel","pad","roadheader"] and not _panel_series()

func undo_step()->bool:
	if reviewing_route():_review_line={}
	elif not via.is_empty():via.pop_back()
	elif start:
		start=0
		_source_hits=0
	elif not anchor.is_empty():anchor.clear()
	elif locked:
		locked=false
		nudge=Vector3.ZERO
	elif tool!="":cancel(false)
	elif mast:cancel()
	else:return false
	# Retire the old quote with the step it described. The next physics
	# frame immediately picks the new terminal or placement.
	shared_parts={}
	_timer=0.
	_cooldown=0.
	return true

func _survey_label()->String:
	return ("Remote" if remote else "Local")+" relay %03d"%mast

func survey(id:int=0)->bool:
	if mast and not id:
		cancel()
		return true
	if not id:id=Relay.nearby(w)
	if not id:
		w.report("Survey mast","Stand within 36 m of a powered relay")
		return false
	var q:=Relay.report(w,id)
	if not q or q.issue:
		w.report("Survey mast",Relay.reason(q.get("issue","gone"),id))
		return false
	remote=id if q.remote else 0
	mast=id
	focus=w.works.sites[id].pos
	direction=w.actor.yaw
	altitude=17.
	tilt=-.96
	_timer=0.
	w.report(_survey_label(),"Move to pan · look to orbit · jump and precision to elevate")
	return true

func orbit(dt:float,active:bool)->void:
	if not mast:return
	var issue:=Relay.issue(w,mast,remote!=0)
	if issue:
		w.report("Survey link lost",Relay.reason(issue,mast))
		cancel()
		return
	if active:
		var change:Vector2=w.controls.look(dt)
		direction-=change.x
		tilt=clampf(tilt-change.y,-1.54,-.38)
		var axis:Vector2=w.controls.walk()
		focus+=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,direction)*dt*maxf(8.,altitude*.65)
		var base:Vector3=w.works.sites[mast].pos
		focus=base+(focus-base).limit_length(Relay.REACH)
		altitude=clampf(altitude+dt*12.*(float(w.controls.held("jump"))-float(w.controls.held("slow"))),4.,65.)
	var pose:=Basis(Vector3.UP,direction)*Basis(Vector3.RIGHT,tilt)
	w.camera.transform=Transform3D(pose,focus+pose.z*altitude)

func waypoint_height()->float:
	return maxf(.6,(4.45 if kind=="power" else 1.)+_offset)

func terminal_name(id:int)->String:
	var transit=w.freight.transit
	return transit.label(id) if id in transit.stops else w.works.site_name(id)

func pipe_label(port:Dictionary)->String:
	# The ice station refills suits at its front valve. The pipe on its
	# side carries water, even if the player has not set a filter.
	var source:int=start if tool=="link" and start else int(port.get("id",0))
	var tap:bool=w.net.machines.get(source,{}).get("kind")=="oxy_station"
	return "WATER" if tap or (tool=="link" and kind=="pipe" and (filter=="water" or w.era()<3)) else "PIPE"

func port_label(id:int)->String:
	var role:String=w.net.machines.get(id,{}).get("kind","")
	var short:String={"digger":"Miner","press":"Press","depot":"Depot","solar":"Array","station":"Station",
		"assembler":"Cell","smelter":"Furnace","battery":"Battery","junction":"Junction","oxy_station":"Ice station"}.get(role,"")
	if short=="":short=terminal_name(id).get_slice(" ",0).left(12)
	return "%s %03d"%[short,id]

# A rejected support can lie inside a machine. Show a second quote only
# if the same two ports accept a route without the hand-placed supports.
# Keep the original array intact until Connect actually buys the line.
func _wire_key()->Dictionary:
	return {"kind":kind,"a":start,"b":target,"tier":tier,"filter":filter,"via":via.duplicate()}

func path_blocked()->bool:
	# Affordability can change after the path has already passed validation.
	return target!=0 and problem!="" and _proposal.get("error","")!=""

func preview_path()->PackedVector3Array:
	if tool!="link" or not start or installed or power_receipt or linked_hose or _paths.is_empty():
		return PackedVector3Array()
	return PackedVector3Array(_paths[0])

func reviewing_route()->bool:
	return not _review_line.is_empty()

func route_option()->bool:
	return tool=="link" and not linked_hose and not reviewing_route() and problem!="" and _proposal.get("alternative",false) and _previous==_wire_key()

func _offer_route(key:Dictionary)->bool:
	if key.via.is_empty() or kind not in ["belt","lift","pipe"]:return false
	var auto_line:=key.duplicate()
	auto_line.via=[]
	return w.works.validate_wire(auto_line)==""

func can_add_support()->bool:
	# The network ignores coincident bends. Don't add an invisible undo
	# step if a second press lands on the support we just marked.
	return not reviewing_route() and not linked_hose and not power_receipt and start!=0 and _support.is_finite() and (via.is_empty() or _support.distance_to(via.back())>.05)

func input(event:InputEvent)->bool:
	if tool=="":return false
	if w.controls.pressed(event,"back"):return undo_step()
	if tool=="drive":return Operator.input(self,event)
	if w.controls.pressed(event,"survey"):
		if tool=="selection":
			w.book.open("selection")
			return true
		if tool=="link":
			# Survey marks a support even near a terminal, where the main
			# action would connect. It still needs a source and a surface.
			if start:
				_aim()
				if can_add_support():via.append(_support)
				_timer=0.
			return true
		locked=not locked
		fixed=_point
		if not locked:nudge=Vector3.ZERO
		return true
	if w.controls.pressed(event,"wheel"):
		w.book.open("tools")
		return true
	if w.controls.pressed(event,"left") or w.controls.pressed(event,"right"):
		var sign_turn:=1 if w.controls.pressed(event,"right") else -1
		if w.controls.held("slow"):_offset+=sign_turn*.25
		else:yaw=posmod(yaw+sign_turn,4)
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_offset+=(1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)*(.25 if w.controls.held("slow") else 1.)
		return true
	var key:Key=w.controls.shortcut_key(event)
	if key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var change:=Vector3(int(key==KEY_RIGHT)-int(key==KEY_LEFT),0,int(key==KEY_DOWN)-int(key==KEY_UP))
		nudge+=change.rotated(Vector3.UP,roundf(w.actor.yaw/(PI*.5))*PI*.5)*.25
		return true
	if w.controls.tool_pressed(event) or w.controls.pressed(event,"use"):
		apply()
		return true
	return false

func _aim()->void:
	# A missing ray can return before _wire_preview. Never keep a
	# previous terminal's action on an empty patch of sky.
	linked_hose=false
	power_receipt=false
	shared_parts={}
	_support=Vector3.INF
	if tool=="earth":_op={}
	installed=false
	var p:Vector3=w.camera.position
	var d:Vector3=-w.camera.global_basis.z
	var reach:=95. if mast else 26.
	_last_ray=w.cast_ray(p,p+d*reach)
	if _last_ray.is_empty() and tool in ["place","stamp","earth"]:
		# A direct ray through a shared triangle edge can miss both faces.
		# Accept only coincident ground on both sides, never a nearby site.
		var step:Vector3=w.camera.global_basis.x*.005
		var left:Dictionary=w.cast_ray(p-step,p+d*reach-step)
		if not left.is_empty() and not w.hit_id(left):
			var right:Dictionary=w.cast_ray(p+step,p+d*reach+step)
			if not right.is_empty() and not w.hit_id(right) and left.position.distance_to(right.position)<.03:
				_last_ray=left
				_last_ray.position=left.position.lerp(right.position,.5)
	target=w.hit_id(_last_ray)
	var at:Vector3=_last_ray.get("position",p+d*reach)
	var bay:=false
	if not target and tool=="link" and kind=="power" and not w.port.stations.is_empty():
		var opening:Dictionary=w.port_target(p,at)
		if not opening.is_empty():
			bay=true
			target=opening.id
			at=opening.position
	if not target and tool in ["link","selection","dismantle","sample","relocate"]:
		target=w.nearest_terminal(at,3.5,tool=="link")
	_fine=w.controls.held("slow")
	if tool=="link":
		if target and target!=start and w.net.has_port(target,kind,not start):
			_held_terminal=target
			_port_aim=d
			_port_grace=.24
		elif not target and not _fine and _port_grace>0. and _held_terminal!=start and _held_terminal in w.net.machines and _port_aim.dot(d)>.996:
			target=_held_terminal
			bay=true
		else:_port_grace=0.
	if reviewing_route() and _review_line!=_wire_key():
		_review_line={}
		_cooldown=0.
	var apron:=false
	if locked:at=fixed
	elif tool=="place" and kind=="hearth" and not mast and not _fine and not target and (not _last_ray.is_empty() or d.y<.12):
		# An 18 m shell and its projecting ramp cannot straddle the
		# player's boots. Aim at a shallow apron even on a rising slope.
		var across:=Vector3(d.x,0.,d.z)
		if across.length()>.4 and (_last_ray.is_empty() or Vector2(at.x-p.x,at.z-p.z).length()<16.):
			var proposal:=p+across.normalized()*18.
			proposal.y=w.geo.floor_at(proposal)
			if absf(proposal.y-p.y)<5. and not w.geo.covers_ray(p,proposal+Vector3.UP*1.6,.5):
				at=proposal
				apron=true
	_point=at
	guides=[]
	access={}
	_active=[]
	_wires=[]
	_boxes=[]
	_paths=[]
	terminals=[]
	solar_outlook={}
	title=""
	problem=""
	subtitle=""
	if remote and tool!="stamp":
		problem="Remote survey · use the Design library"
		title=problem
		return
	if tool=="drive":
		Operator.project(self)
		return
	if not locked and ((_last_ray.is_empty() and not bay and not apron) or (mast and at.distance_to(w.works.sites[mast].pos)>42.)):
		_source_hits=0
		problem="Aim at a reachable surface"
		title=problem
		return
	match tool:
		"place","stamp":
			_place_preview()
			if _active.size()==1:
				if _active[0].kind in ["solar","tracking","iris"]:solar_outlook=w.daylight.prospect(w,_active[0])
				access=Guides.access(w.works,_active.front(),[],moving,true)
				if problem==w.works.Approach.KEEP and access.has("name"):problem+="   "+access.name
			if not _built.is_empty():
				installed=_looking_at_build()
				if not installed:_built=[]
			if apron:title+="    /    Ramp clearance    ·    "+w.controls.hint("slow")+"   Precision"
		"earth":_earth_preview()
		"link":_wire_preview()
		"selection","dismantle","sample","relocate":_pick_preview()
	if problem!="":subtitle=problem

func _looking_at_build()->bool:
	# Keep the installed model visible until the operator aims away. A
	# neighbouring snap point, including a stacked floor, remains buildable.
	if problem=="" or locked or _fine or not anchor.is_empty() or nudge!=Vector3.ZERO:return false
	if target in _built and target in w.works.sites:return true
	# A miner snaps back to the seam even when the reticle hits the ground
	# through its frame. Newly installed collision shapes can also take a tick.
	if _active.is_empty():return false
	var first:Dictionary=_active[0]
	var site:Dictionary=w.works.sites.get(_built[0],{})
	return not site.is_empty() and site.kind==first.kind and site.pos.distance_squared_to(first.pos)<.04

func move_machine(id:int)->void:
	var issue:String=w.works.can_relocate(id)
	if issue!="":
		w.report("Cannot move",issue)
		return
	var p:Dictionary=w.works.sites[id]
	select("place",p.kind)
	moving=id
	locked=true
	fixed=p.pos
	yaw=p.yaw
	paint=p.get("color",0)
	recipes.clear()
	first_recipe=""
	_timer=0.

func _move_preview()->void:
	var origin:Dictionary=w.works.sites.get(moving,{})
	if not origin:
		problem="Original machine removed"
		return
	var piece:Dictionary=w.works.snap(kind,_point,yaw,_fine,paint)
	if locked:piece.pos=fixed
	elif not _fine:guides=Guides.align(w,piece,_point,moving)
	piece.pos+=nudge+Vector3.UP*_offset
	_active=[piece]
	_boxes.append(w.works.box(piece))
	title="Move   /   "+w.works.site_name(moving)
	_proposal=w.works.move_quote(moving,piece)
	_paths.append_array(_proposal.paths)
	problem=_proposal.error
	if problem!="":
		if piece.pos.is_equal_approx(origin.pos) and piece.yaw==origin.yaw:
			problem="Rotate or "+w.controls.hint("survey")+"   Unlock to reposition"
		return
	subtitle="%d rerouted    /    %d disconnected"%[_proposal.rerouted.size(),_proposal.disconnected.size()]
	if _proposal.cost:subtitle+="    ·    "+w.goods(_proposal.cost)

func _place_preview()->void:
	if moving:
		_move_preview()
		return
	var at:=_point
	var outside:=[]
	if tool=="stamp":
		at=w.works.anchor_at(plan_index,at,yaw,_fine)
		var plan:Dictionary=w.works.stamp(plan_index,at+nudge+Vector3.UP*_offset,yaw)
		_active=plan.parts
		_wires=plan.links
		outside=plan.outside
		title=plan.name
	else:
		var piece:Dictionary=w.works.snap(kind,at,yaw,_fine,paint)
		if not locked and not _fine:guides=Guides.align(w,piece,at)
		if first_recipe!="" and (first_recipe!=recipes.front() or first_runs>0):piece.recipe=first_recipe
		if first_runs>0:piece.start_runs=first_runs
		piece.pos+=nudge+Vector3.UP*_offset
		far_corner=piece.pos
		if anchor.is_empty():_active=[piece]
		else:_active=w.hab.cell_range(anchor,piece.pos,style)
		title=w.works.cards[kind].name
		if recipes.size()>1:title+="   /   "+w.net.recipes[first_recipe].name
		if first_runs>0:title+="   ×%d"%first_runs
		if style!="single" and w.hab.catalog.has(kind):
			title+="   /   "+style+"   ×%d"%_active.size()
	for p in _active:
		_boxes.append(w.works.box(p))
		if p.kind=="hearth":
			var dir:=Vector3.FORWARD.rotated(Vector3.UP,p.yaw*PI*.5)
			var toe:Vector3=p.pos+w.hab.turn(Approach.threshold(p),p.yaw)
			var foot:=Approach.end(w.hab,p)
			var point:Vector3=p.pos+w.hab.turn(foot,p.yaw) if foot.is_finite() else toe
			var side:=dir.cross(Vector3.UP)*Approach.LIP_WIDTH*.5
			# Trace the paid or standard tread at its true height and width.
			var sill:Vector3=p.pos+dir*8.6
			_paths.append([sill-side,toe-side,point-side,point+side,toe+side,sill+side])
			point.y+=.18
			_paths.append([point+dir*2.,point,point+dir+dir.cross(Vector3.UP)*.6,point,point+dir-dir.cross(Vector3.UP)*.6])
		if p.kind=="roadheader":Operator.launch(self,p)
		elif p.kind in w.net.cards:
			var dir:=Vector3.RIGHT.rotated(Vector3.UP,p.yaw*PI*.5)
			var mid:Vector3=w.works.box(p).get_center()
			_paths.append([mid,mid+dir*1.6,mid+dir+Vector3.UP*.35,mid+dir*1.6,mid+dir-Vector3.UP*.35])
	var key:={"first":_active.front(),"end":_active.back(),"count":_active.size(),"revision":w.works.revision,"geo":w.geo.revision,"plan":plan_index,"remote":remote}
	if key!=_previous or _cooldown<=0.:
		var still:bool=key==_previous
		_previous=key
		_proposal=w.works.proposal(_active,remote,_wires,outside)
		# A passing preview should not disturb a shift. Only ask someone
		# to step aside after holding the projection in the same place.
		if still and _proposal.error==w.works.CREW_CLEARANCE:
			w.crew.make_room(_boxes)
		_cooldown=.4
	_paths.append_array(_proposal.paths)
	terminals=_proposal.ports
	problem=_proposal.error
	if _active.size()==1 and problem!="":
		problem=_height_advice(_active[0],problem)
	if not _proposal.has("receipt"):return
	if w.marking_home and kind=="hearth":
		title="Hearth site    /    Free preview"
		subtitle="Mark this site   ·   No materials spent"
		if not _proposal.landing.is_empty():subtitle+="   ·   Landing +"+w.goods(_proposal.landing)
		return
	if not _proposal.landing.is_empty() and not w.unlimited:
		title+="   /   Ramp extension +"+w.goods(_proposal.landing)
	var receipt:Dictionary=_proposal.receipt
	if problem=="" and not receipt.missing.is_empty():problem=_proposal.get("shortage","Need "+w.goods(receipt.missing))
	if problem=="":
		shared_parts=_budget.inspect(w.net,receipt)
		var names:PackedStringArray=[]
		for line in receipt.lines:names.append(w.works.source_names[line.id])
		subtitle="Unlimited materials" if w.unlimited else " + ".join(names)+"    /    "+w.goods(_proposal.cost)
	if not terminals.is_empty() and tool=="place":
		title+="    /    %s  %s   Rotate"%[w.controls.hint("left"),w.controls.hint("right")]
	if tool=="stamp" and not outside.is_empty():
		title+="    /    %d external"%outside.size()
	if locked:title+="    ·    Locked"
	if _offset!=0.:title+="    %+.2f m"%_offset

func _height_advice(piece:Dictionary,issue:String)->String:
	# Keep the structural verdict intact. An invalid support is deferred
	# when quoting a group that includes its own foundations.
	if not issue.begins_with("Needs support") and issue not in [
		"Place on solid ground or a deck","Grade the ground or raise the deck.","Excavate the site first"
	]:return issue
	if piece.kind in w.hab.catalog and w.hab.shape(piece) not in ["module","floor","lock","column","lift","slope"]:
		return issue
	var pos:Vector3=piece.pos
	var depth:float=w.geo.floor_at(pos)-pos.y
	var controls=w.controls
	if depth>.1 and w.geo.solid(pos+Vector3.UP*.1):
		if depth>6.:return "Inside rock. Clear the site or aim at an exposed surface."
		return "Buried %.2f m. Raise with %s + %s or grade the site."%[depth,controls.hint("slow"),controls.hint("right")]
	if _offset>0. and depth<-.5:
		return "No support below. Lower with %s + %s or build a foundation."%[controls.hint("slow"),controls.hint("left")]
	return issue

func _earth_preview()->void:
	var at:=_point+nudge+Vector3.UP*_offset
	var turn:=yaw*PI*.5
	if kind=="tunnel":at+=Vector3.FORWARD.rotated(Vector3.UP,turn)*(size_m.z*.5-.75)
	_op={"mode":kind,"pos":at,"size":size_m,"yaw":turn,"slope":slope}
	if _previous!=_op or _cooldown<=0.:
		_previous=_op.duplicate()
		_proposal=w.ops.terrain(_op,false)
		_cooldown=.3
	var grade:="   %+.0f%%"%(slope*100.) if kind in ["grade","tunnel"] else ""
	title=kind.capitalize()+"    /    %.1f m wide%s   %+.2f m"%[size_m.x,grade,_offset]
	if _proposal.ok:subtitle="Cut %.1f m³    Fill %.1f m³    Spoil %.1f m³"%[_proposal.cut,_proposal.fill,w.ops.spoil]
	else:problem=_proposal.reason

func hose_inside()->bool:
	return tool=="link" and kind=="pipe" and not start and not mast and not w.sandbox and w.career.era==0 and w.actor.comfortable

func _power_aim_hint()->String:
	var hint:="Walk around for a clear angle. Your start stays selected."
	var pin:Variant=w.pilot.pin.get("site",w.pilot.pin.get("id"))
	if not pin is int or pin==start or pin not in w.works.sites or pin not in w.net.machines:return hint
	# The pin is a landmark only. Validate a separate span without changing
	# the ray hit, held port or the route that Connect would submit.
	var span:={"kind":"power","a":start,"b":pin,"tier":tier,"filter":filter,"via":via.duplicate()}
	if w.works.validate_wire(span)=="":hint+=" Look for the pinned "+port_label(pin)+"."
	return hint

# A physical connection and a running water supply are different states.
# Inspect the actual intake while the reticle rests on the receiving end.
func _show_hose()->bool:
	# Hearth is a consumer on the grid. Its site owns its building type.
	if w.works.sites.get(target,{}).get("kind")!="hearth":return false
	var line:Dictionary={}
	if start:
		for incoming:Dictionary in w.net._receivers.get(target,[]):
			if incoming.kind=="pipe" and incoming.a==start and incoming.filter==filter:
				line=incoming
				break
	else:
		var feed:Dictionary=w.book.LifePanel.feed(w,target)
		line=w.net.links.get(feed.get("hose",0),{})
	if line.is_empty() or line.filter not in ["","water"] or w.net.machines[line.a].kind!="oxy_station":return false
	linked_hose=true
	problem=""
	title="Hose linked   /   "+port_label(line.a)+" → "+port_label(target)
	subtitle=w.book.LifePanel.hose_state(w,line)
	if line.enabled and line.get("water_share",-1)!=0 and line.head>=0.:
		var station_off:bool=not w.net.machines[line.a].powered
		var home_off:bool=not w.net.machines[target].powered
		if station_off and home_off:subtitle="Check power at both ends"
		elif station_off or home_off:subtitle="Check power at "+port_label(line.a if station_off else target)
	terminals.append({"pos":w.net.port(target,kind,false),"kind":kind,"out":false,"id":target})
	_paths.append(line.path)
	return true

# A cable is bought before the next power dispatch. Confirm only the
# physical link here. A new terminal remains selectable immediately.
func _show_cable()->bool:
	if start or not _paid_line or w.elapsed>=_paid_until:return false
	var line:Dictionary=w.net.links.get(_paid_line,{})
	if line.is_empty() or target not in [0,line.a,line.b]:return false
	power_receipt=true
	title="Power linked"
	subtitle=port_label(line.a)+" ↔ "+port_label(line.b)+"   ·   %.1f m"%line.length
	problem=""
	_paths.append(line.path)
	if target:terminals.append({"pos":w.net.port(target,kind,true),"kind":kind,"out":true,"id":target})
	return true

func _wire_preview()->void:
	linked_hose=false
	power_receipt=false
	if start and not w.net.machines.has(start):start=0
	if target not in w.net.machines:target=0
	# The reticle normally stays on the source immediately after picking it.
	# Wait for several projection samples before offering early-game help.
	if kind=="power" and start and target==start and not mast and not w.sandbox and w.career.era<=1:
		_source_hits+=1
	else:_source_hits=0
	if hose_inside():
		title="Water hose   /   Station outlet"
		problem="Start outside at the oxygen station."
		w.net_view.focus_ports(0,0)
		return
	var power:=kind=="power"
	var source:=start if start else target
	var hose:bool=kind=="pipe" and (w.era()<3 or w.net.machines.get(source,{}).get("kind")=="oxy_station")
	var lead:=("Water hose" if hose else kind.capitalize())+"   /   "
	if not start:
		title=lead+("Choose source" if not target else ("Start at " if power else "From ")+port_label(target))
	elif not target or target==start:
		title=lead+"From "+port_label(start)
	else:
		title=lead+port_label(start)+(" ↔ " if power else " → ")+port_label(target)
	w.net_view.focus_ports(start,target)
	if power and _show_cable():return
	if hose and target and _show_hose():return
	var suggested:=FirstLine.suggest(w,kind,start,95. if mast else 26.)
	if not suggested.is_empty() and suggested.id!=target:terminals.append(suggested)
	var depot_source:bool=not w.sandbox and w.career.era==1 and kind in ["belt","lift"] and w.career.counts.get("stored",0)==0 and w.net.machines.get(source,{}).get("kind")=="depot"
	for id in [start] if start==target else [start,target]:
		if not id:continue
		var out:bool=not start or id==start
		if w.net.has_port(id,kind,out):
			terminals.append({"pos":w.net.port(id,kind,out),"kind":kind,"out":out,"id":id})
		elif out:
			# Reject a missing outlet before the operator lays a route.
			# Switchback loads from nearby storage.
			title=lead+terminal_name(id)
			problem="No compatible output port here"
			if id in w.works.sites:
				var site:Dictionary=w.works.sites[id]
				_boxes.append(w.works.box(site))
				if hose and site.kind=="hearth":
					problem="Hearth is the inlet. Start at the oxygen station outlet."
				if site.kind=="station":
					var store:="reservoir" if kind=="pipe" else "depot"
					problem="Route through a powered %s within 22 m of the station."%store
			return
	if start:
		if target==start:
			if start in w.works.sites:_boxes.append(w.works.box(w.works.sites[start]))
			problem="Aim at another power terminal." if power else "Aim at the receiving machine’s input."
			if depot_source:problem="For frames, clear this source. Start at the press output and finish at the depot input."
			if _source_hits>=8:problem=_power_aim_hint()
			return
		_support=_point+Vector3.UP*waypoint_height()
		if target:
			var key:=_wire_key()
			if key!=_previous or _cooldown<=0. or _proposal.get("world")!=w.works.revision or _proposal.get("terrain")!=w.geo.revision:
				_previous=key
				_route=key.duplicate()
				if reviewing_route():_route.via=[]
				var issue:String=w.works.validate_wire(_route)
				_proposal={"world":w.works.revision,"terrain":w.geo.revision,"error":issue,
					"path":w.net.path(kind,start,target,_route.via)}
				if issue and not reviewing_route() and _offer_route(key):_proposal.alternative=true
				_cooldown=.35
			problem=_proposal.error
			_paths.append(_proposal.path)
			if power and problem in ["Power line already present","Link already present"]:
				title="Already linked"
				subtitle=port_label(start)+" ↔ "+port_label(target)+"   ·   Choose another terminal"
				power_receipt=true
				problem=""
				_paths.pop_back()
				return
			if power and problem.begins_with("Span exceeds"):
				var limit:float=w.net.span_limit(kind,start,target)
				var advice:="Shorten the route or use a local array."
				if w.era()>=w.works.cards.pylon.era:advice="Use a step-up substation or a local array."
				problem="%.1f m / %d m limit   ·   "%[w.net.distance(_proposal.path),floori(limit)]+advice
			if problem=="":
				var bill:Dictionary=w.works.line_cost(_route)
				var offer:Dictionary=w.works.bill(w.net.machines[target].pos,bill)
				subtitle="%.1f m    /    "%w.net.distance(_paths[-1])+w.goods(bill)
				if not w.sandbox and w.career.era==1 and kind in ["belt","lift"] and w.net.machines[start].kind=="depot" and FirstLine.accepts(w.net.machines[target],"press"):
					subtitle+="    ·    This feeds the press. To collect frames, start at the press."
				if _route.has("detour"):title+="    /    Bypass %03d"%_route.detour
				if not offer.missing.is_empty():problem="Need "+w.goods(offer.missing)
				else:shared_parts=_budget.inspect(w.net,offer)
		else:
			_paths.append([w.net.port(start,kind,true)]+via+[_support])
			var length:float=w.net.distance(PackedVector3Array(_paths[-1]))
			subtitle="~ %.1f m    /    "%length+w.goods(w.net.material_cost(kind,length,tier,hose))+"    ·    Support +%.2f m"%waypoint_height()
			# A plumb line ties the floating end of the route to the actual
			# hit. Keep this dimension out of the measured cable path.
			_paths.append([_point,_support])
			var tick:Vector3=w.camera.global_basis.x*.25
			_paths.append([_support-tick,_support+tick])
		if w.works.sites.has(start):_boxes.append(w.works.box(w.works.sites[start]))
	else:
		var step:=60 if kind=="power" else 24
		subtitle="First %d m    /    "%step+w.goods(w.net.material_cost(kind,step,tier,hose))
		if depot_source:subtitle+="    ·    For frames, start at the press output."
	if target and w.works.sites.has(target):
		_boxes.append(w.works.box(w.works.sites[target]))
	elif not start:problem="Aim at a machine or terminal"

func _pick_preview()->void:
	if tool=="selection" and selection_mode!="piece":
		CopyArea.preview(self)
		return
	title=tool.capitalize()
	if tool=="selection":title+="    /    %d selected"%selection.size()
	for id in selection:
		if w.works.sites.has(id):_boxes.append(w.works.box(w.works.sites[id]))
	if w.works.sites.has(target):
		var p:Dictionary=w.works.sites[target]
		title+=" · "+w.works.cards[p.kind].name
		_boxes.append(w.works.box(p))
	elif w.net.links.has(target) and tool=="dismantle":
		title+=" · "+w.net.links[target].kind
		_paths.append(w.net.links[target].path)
	else:
		problem="Aim at an installed piece"
		return
	if tool=="relocate":
		problem=w.works.can_relocate(target)
		subtitle="Rotate in place or unlock to reposition"
	if tool=="dismantle":
		var plan:Dictionary=w.works.salvage_plan([target])
		problem=plan.error
		subtitle="Recover "+w.goods(plan.cost)
		if Change.air_loss(plan):title+="    /    "+Change.air_note(w,plan,true)
		if not plan.links.is_empty():
			title+="    /    Disconnect %d"%plan.links.size()
			for id in plan.links:
				if id!=target:_paths.append(w.net.links[id].path)
		if not plan.stock.is_empty():subtitle+="    +    "+w.goods(plan.stock)
	if tool=="selection":subtitle="Select pieces, then "+w.controls.hint("survey")+" to review"

func crossing_line()->int:
	if tool!="place" or moving or installed or style!="single" or _active.size()!=1:return 0
	if problem=="" or problem!=_proposal.get("error",""):return 0
	return _proposal.get("crossing",{}).get("id",0)

func apply()->void:
	if _repeat>0.:return
	var shown:Dictionary=_proposal
	var crossing:=crossing_line()
	var option:=route_option()
	var review:=reviewing_route()
	var previous:=_previous
	var blocked:=problem!=""
	_aim()
	if installed:return
	if option:
		if previous==_previous and route_option():
			_review_line=_previous
			_cooldown=0.
			_timer=0.
			_repeat=.18
			_aim()
		return
	# A changed aim or a new obstruction cannot turn a preview click
	# into a purchase at a different terminal or at a different price.
	if review and (not reviewing_route() or blocked or shown.get("path")!=_proposal.get("path")):return
	if crossing:
		# Do not turn a click on Review into a purchase if the aim moved.
		# Open just this detour. Back returns to the live room projection.
		if crossing!=crossing_line() or shown.crossing!=_proposal.crossing:
			w.report("Preview changed","Check the new location")
			return
		w.book.open("line",{"id":crossing,"clear_room":shown.crossing.hull})
		return
	if w.marking_home and kind=="hearth":
		if _active.is_empty() or problem!="":return
		w.home_site=_active[0].duplicate()
		cancel()
		w.report("Hearth site marked","No materials spent    ·    "+w.controls.hint("log")+"   Parts list")
		return
	# The link strip already shows the live obstruction. A notification
	# here would surface on top of the next valid terminal instead.
	if tool=="link" and (linked_hose or (power_receipt and start) or problem!=""):return
	if tool=="place" and not moving and style!="single" and kind in w.hab.catalog and kind!="hearth" and _active:
		if anchor.is_empty():anchor=_active.front().duplicate()
		else:w.book.SitePlans.Survey.pattern(w.book)
		return
	# The field strip names the current obstruction or missing parts.
	# A timed copy would follow the reticle onto a valid site and could
	# even hide the receipt from the next successful placement.
	if problem!="":return
	var err:=""
	match tool:
		"relocate":
			move_machine(target)
			return
		"place","stamp":
			if moving:
				w.book.open("change",{"operation":"move","quote":_proposal.duplicate(true)})
				return
			if not w.unlimited and (_proposal.get("landing",{}) or shown.get("landing",{})):
				# The placement action accepts the itemised extension. A moving
				# projection cannot silently add or change the extra debit.
				var fresh:Dictionary=w.works.proposal(_active,remote,_wires)
				if shown.get("landing")!=fresh.landing or shown.get("receipt")!=fresh.get("receipt"):
					_cooldown=0.
					w.report("Ramp estimate changed","Check the cost or reposition Hearth")
					return
			err=w.works.place(_active,remote,_wires)
			if err=="":
				_built=w.works.history.back().slice(0,_active.size())
				installed=true
				_stroke.clear_surfaces()
				_glow.clear_surfaces()
				if _ghost:_ghost.hide()
				for mesh in _repeats:mesh.hide()
				if tool=="stamp" and w.pilot.checklist.get("template",-1)==plan_index:
					w.pilot.checklist.n-=1
					if w.pilot.checklist.n<=0:w.pilot.checklist={}
				if tool=="stamp" and w.works.Service.ports(w,_built):
					w.book.SitePlans.Service.begin(w.book,_built,"services")
				anchor.clear()
				nudge=Vector3.ZERO
				locked=false
				if tool=="place" and not _panel_series() and not repeat_build:cancel(false)
		"drive":
			err=w.ops.mole.start(skid,course)
			if err=="":
				if not w.works.power(skid):w.report("Mole queued","Connect 18 kW to the skid to start the pass")
				else:w.report("Mole engaged","18 kW   ·   Inspect the skid to pause or check the pass")
				cancel(false)
		"earth":
			var result:Dictionary=w.ops.terrain(_op,true)
			if not result.ok:err=result.reason
			_repeat=.18
		"link":
			if not start:
				if not target:return
				_paid_line=0
				power_receipt=false
				start=target
			elif target:
				var receipt:={}
				err=w.works.connect_line(_route,receipt)
				if err=="":
					if kind=="power":
						_paid_line=receipt.id
						_paid_until=w.elapsed+5.
					start=0
					via=[]
					_review_line={}
			else:return
		"sample":
			var recipe:String=w.net.machines.get(target,{}).get("recipe","")
			select("place",w.works.sites[target].kind)
			if recipe in recipes:first_recipe=recipe
		"dismantle":
			if Change.open_remove(w,[target]):return
			err=w.works.dismantle(target)
		"selection":
			if selection_mode!="piece":CopyArea.apply(self)
			elif target in selection:selection.erase(target)
			else:selection.append(target)
	if err!="":w.report("Field kit",err)
	else:
		w.audio.one("lock","Suit",-.5,1.12)
		w.controls.rumble(.12,.19,.09)
	_previous={}
	_timer=0.

func footer()->String:
	var ctl=w.controls
	if tool=="drive":return Operator.footer(ctl)
	if tool=="link":return "%s   Connect    %s   Waypoint    %s   Undo point    %s   Options"%[ctl.hint("action"),ctl.hint("survey"),ctl.hint("back"),ctl.hint("wheel")]
	if tool in ["selection","sample","dismantle"]:return "%s   Apply    %s   Finish    %s   Options"%[ctl.hint("action"),ctl.hint("back"),ctl.hint("wheel")]
	return "%s  Place    %s / %s  %s    %s  Lock    %s  Adjust    %s  Cancel"%[ctl.hint("action"),ctl.hint("left"),ctl.hint("right"),"Lower / Raise" if _fine else "Rotate",ctl.hint("survey"),ctl.hint("wheel"),ctl.hint("back")]

func shortage()->Dictionary:
	if installed or tool not in ["place","stamp"] or _active.is_empty():return {}
	if moving:return _proposal.get("missing",{})
	return _proposal.get("receipt",{}).get("missing",{})

func preview(dt:float)->void:
	outlines.update(w.works,w.camera.global_position)
	_repeat-=dt
	if _port_grace>0.:
		_port_grace=maxf(0.,_port_grace-dt)
		# Connect casts immediately. Retire the displayed fitting at
		# the same instant instead of waiting for the next preview tick.
		if is_zero_approx(_port_grace):
			_port_grace=0.
			_timer=0.
	_cooldown-=dt
	if tool=="":return
	_timer-=dt
	if _timer>0.:return
	_timer=.055 if tool!="earth" else .12
	_aim()
	_stroke.clear_surfaces()
	_glow.clear_surfaces()
	if _ghost:_ghost.hide()
	if tool=="earth":
		if not _op.is_empty():BrushTrace.draw(self,READY if problem=="" else FAIL)
		return
	for mesh in _repeats:mesh.hide()
	if installed or (_boxes.is_empty() and _paths.is_empty()):return
	var tint:=READY if problem=="" else FAIL
	if tool=="dismantle" or not shortage().is_empty():tint=PALE
	var model:=false
	if _active.size()==1 and tool in ["place","stamp"]:model=_hologram(_active[0],tint)
	elif tool=="stamp" and not _active.is_empty():model=_assembly(tint)
	elif tool=="place" and _active.size()>1:model=_repeat_models(tint)
	_stroke.surface_begin(Mesh.PRIMITIVE_LINES)
	if not model and not _boxes.is_empty():_glow.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bounds:AABB in _boxes:
		if model:
			if _active.size()>1 or bounds.size.y<.65:
				for edge in [[2,3],[3,7],[7,6],[6,2]]:
					_segment(bounds.get_endpoint(edge[0]),bounds.get_endpoint(edge[1]),tint)
			for idx in [0,1,4,5]:
				var pt:=bounds.get_endpoint(idx)
				for axis in [1,2,4]:
					var delta:=bounds.get_endpoint(idx^axis)-pt
					_segment(pt,pt+delta.limit_length(.75),tint)
			continue
		for i in 8:
			for bit in [1,2,4]:
				if i&bit:continue
				_segment(bounds.get_endpoint(i),bounds.get_endpoint(i|bit),tint)
		for face in [[0,1,3,2],[4,5,7,6],[0,1,5,4],[2,3,7,6],[0,2,6,4],[1,3,7,5]]:
			for i in [0,1,2,2,3,0]:
				_glow.surface_set_color(Color(tint,.13))
				_glow.surface_add_vertex(bounds.get_endpoint(face[i]))
	if not model and not _boxes.is_empty():_glow.surface_end()
	for guide in guides:
		var a:Vector3=guide[0]
		var d:Vector3=guide[1]-a
		var ticks:=maxi(1,ceili(d.length()*1.8))
		for tick in ticks:
			_segment(a+d*float(tick)/ticks,a+d*(tick+.62)/ticks,Color("8de5ff"))
		for end in guide:
			_segment(end+Vector3.UP*.33,end-Vector3.UP*.33,Color("fff7cc"))
	for obstruction:AABB in access.get("blocking",[]):
		for i in 8:
			for bit in [1,2,4]:
				if not i&bit:_segment(obstruction.get_endpoint(i),obstruction.get_endpoint(i|bit),Color("ff5443"))
		for edge in [[0,3],[2,1],[4,7],[6,5],[0,6],[2,4],[1,7],[3,5]]:
			_segment(obstruction.get_endpoint(edge[0]),obstruction.get_endpoint(edge[1]),Color("ff7653"))
	for path in _paths:
		for i in range(1,path.size()):_segment(path[i-1],path[i],tint)
	if tool in ["place","stamp"] and _proposal.has("crossing"):
		_mark_crossing(_proposal.crossing)
	_stroke.surface_end()

func _mark_crossing(hit:Dictionary)->void:
	# Clip the warning to the obstructed section, even on a long hose.
	# Bracket it at the two faces so a player can see which line to move.
	var path:PackedVector3Array=hit.path
	var box:AABB=hit.box
	var ink:=Color("ffcc60")
	for i in range(1,path.size()):
		var a:Variant=box.intersects_segment(path[i-1],path[i])
		if a==null:continue
		var b:Variant=box.intersects_segment(path[i],path[i-1])
		if b==null:continue
		_segment(a,b,ink)
		for point in [a,b]:
			for dir in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
				_segment(point-dir*.24,point+dir*.24,ink)

func _segment(a:Vector3,b:Vector3,tint:Color)->void:
	_stroke.surface_set_color(tint)
	_stroke.surface_add_vertex(a)
	_stroke.surface_set_color(tint)
	_stroke.surface_add_vertex(b)

func _clear_ghost()->void:
	for mesh in _repeats:
		mesh.hide()
		mesh.queue_free()
	_repeats.clear()
	if _ghost:
		_ghost.hide()
		_ghost.queue_free()
		_ghost=null
	_ghost_kind=""

func _hologram(piece:Dictionary,tint:Color)->bool:
	if piece.kind!=_ghost_kind:
		_clear_ghost()
		_ghost=Miniature.meshes(w,piece,_signal)
		if not _ghost:return false
		add_child(_ghost)
		_ghost_kind=piece.kind
	_signal.set_shader_parameter("signal_color",tint)
	_ghost.position=piece.pos
	_ghost.rotation.y=piece.yaw*PI*.5
	_ghost.show()
	return true

func _repeat_models(tint:Color)->bool:
	# A short run uses the actual kit model at every projected transform.
	# Large floors retain the cheap volume preview. Share meshes and shader
	# state while the endpoint moves instead of spawning nodes each frame.
	var count:=_active.size()
	if count>(12 if w.quality==0 else 32):return false
	if not _hologram(_active[0],tint):return false
	if count*_ghost.get_child_count()>(230 if w.quality==0 else 850):
		_ghost.hide()
		return false
	for i in range(1,count):
		if _repeats.size()<i:
			var model:Node3D=_ghost.duplicate(0)
			add_child(model)
			_repeats.append(model)
		var image:=_repeats[i-1]
		image.position=_active[i].pos
		image.rotation.y=_active[i].yaw*PI*.5
		image.show()
	return true

func _assembly(tint:Color)->bool:
	# Build one set of meshes when the pilot selects a drawing. Translation
	# and quarter turns then only move the root, including any repeated bays.
	if _ghost_kind=="":
		var parts:Array=w.works.templates[plan_index].parts
		_ghost_kind="outline"
		var complexity:=0
		for p in parts:
			complexity+=3 if p.kind in w.net.cards or (p.kind in w.hab.catalog and w.hab.shape(p)=="module") else 1
		if complexity>(16 if w.quality==0 else 48):return false
		var group:=Node3D.new()
		var pieces:={}
		for p in parts:
			var mesh:Node3D
			if p.kind in pieces:mesh=pieces[p.kind].duplicate(0)
			else:
				mesh=Miniature.meshes(w,p,_signal)
				if not mesh:
					group.free()
					return false
				pieces[p.kind]=mesh
			mesh.position=p.pos
			mesh.rotation.y=p.yaw*PI*.5
			group.add_child(mesh)
		_ghost=group
		add_child(_ghost)
		_ghost_kind="assembly"
	if not _ghost:return false
	_signal.set_shader_parameter("signal_color",tint)
	_ghost.position=_active[0].pos
	_ghost.rotation.y=yaw*PI*.5
	_ghost.show()
	return true

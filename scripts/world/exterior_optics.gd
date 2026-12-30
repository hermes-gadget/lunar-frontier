extends RefCounted
## One local, exterior-only reflection volume. The atlas retains a second
## slot for a cabin handoff. This lens never follows an eye or a moving rig.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
# Bits 11..14 are allocated dynamically by the four cabinet downlights.
# Bit 15 belongs to static cabin geometry, 16..19 to body, shade and mirrors.
const SOURCE:=1<<10
const RECEIVER:=1<<9
const PLATING:=[&"HabShell",&"LockShell",&"LockRamp",&"CrewShell",&"WorkshopShell",
		&"Detail_Jacket",&"Detail_AnnexJacket",&"Detail_Drives"]
const KESTREL:=[&"Windshield",&"Port_Pane",&"Starboard_Pane",&"PaneFittings",&"CanopySeal",
		&"VacuumInterfaces",&"Sunshield",&"Photovoltaics",&"LoadRails",&"TowCoupler",
		&"Port_PressureHatch",&"Starboard_PressureHatch",&"AftService",&"PressurePan"]
const REACH:=30.
const MIN_INTERVAL:=2.5
const MAX_AGE:=18.
var _enabled:=false
var _probe:ReflectionProbe
var _marked:Array[MeshInstance3D]=[]
var _sample:=0.
var _age:=0.
var _wait:=0.
var _last_frame:=-100
var _anchor:=Vector3.INF
var _sun:=Vector3.ZERO
var _source_id:=0
var _signature:Array=[]
var _refreshes:=0


func configure(enabled:bool)->void:
	_enabled=enabled
	# A live quality change may have rebuilt all the outer fittings.
	_retire()
	_sample=0.


func _unmark()->void:
	for part:MeshInstance3D in _marked:
		if is_instance_valid(part):part.layers&=~(SOURCE|RECEIVER)
	_marked.clear()


func _retire()->void:
	if is_instance_valid(_probe):
		_probe.hide()
		_probe.queue_free()
	_probe=null
	_unmark()
	_anchor=Vector3.INF
	_source_id=0
	_signature.clear()


func _tag(part:MeshInstance3D,bits:int)->void:
	if not part or not part.mesh or part.skin or part.is_queued_for_deletion():return
	part.layers|=bits
	_marked.append(part)


func _collect(w:Node,at:Vector3,rover:Node3D)->void:
	_unmark()
	# At this radius the streamed tiles always use physical-resolution
	# geometry. Their live mesh also contains every published excavation.
	var tiles:Dictionary=w.geo._surface._tiles
	var cell:=Bed.key(at.x,at.z)
	for x in range(-1,2):
		for z in range(-1,2):
			var id:=Vector3i(cell.x+x*Bed.TILE,Bed.TILE,cell.y+z*Bed.TILE)
			_tag(tiles.get(id),SOURCE)
	if w.pod.position.distance_squared_to(at)<REACH*REACH:
		# Only the fixed Nadir mesh, never landing particles or payloads.
		for part:Node in w.pod.get_children():
			if part is MeshInstance3D and part.mesh==w._mesh.Nadir:_tag(part,SOURCE|RECEIVER)
	for p:Dictionary in w.hab.near(at,REACH):
		if p.kind not in ["hearth","workshop","crew_wing"]:continue
		var base:Node3D=w.hab_view.models.get(p.id)
		if not base or not base.visible:continue
		for part:MeshInstance3D in base.find_children("*","MeshInstance3D",true,false):
			if part.name in PLATING:_tag(part,SOURCE|RECEIVER)
	# FixedServices is the bolted pipe and cabinet drawing. Articulated
	# tools, labels, cargo and station power indicators are separate nodes.
	for station:Dictionary in w.net_view.stations.values():
		if at.distance_squared_to(station.model.pos)>REACH*REACH:continue
		_tag(station.rig.get_node_or_null(^"FixedServices") as MeshInstance3D,SOURCE|RECEIVER)
	if rover and rover.art and rover.art.model:
		for part:MeshInstance3D in rover.art.model.find_children("*","MeshInstance3D",true,false):
			if part.name in KESTREL:_tag(part,RECEIVER)


func _capture(w:Node,at:Vector3,rover:Node3D,site:int,signature:Array)->void:
	if not _probe or _signature!=signature or _anchor!=at or _age>=MAX_AGE:_collect(w,at,rover)
	_sun=w.lighting.direction
	_anchor=at
	_source_id=site
	_signature=signature
	_age=0.
	_wait=MIN_INTERVAL
	_last_frame=Engine.get_frames_drawn()
	_refreshes+=1
	# A sub-centimetre transform change dirties UPDATE_ONCE without freeing
	# a populated atlas slot or accumulating offsets across a long session.
	var pose:=at+Vector3.UP*(.004 if _refreshes%2 else 0.)
	if _probe:
		_probe.position=pose
		return
	_probe=ReflectionProbe.new()
	_probe.name="ApronReflection"
	_probe.update_mode=ReflectionProbe.UPDATE_ONCE
	_probe.cull_mask=SOURCE
	_probe.reflection_mask=RECEIVER
	_probe.interior=false
	_probe.box_projection=false
	_probe.enable_shadows=false
	_probe.size=Vector3(34.,10.,34.)
	_probe.blend_distance=3.
	_probe.max_distance=REACH
	_probe.mesh_lod_threshold=4.
	_probe.intensity=.83
	_probe.position=pose
	w.add_child(_probe)


func tick(w:Node,dt:float)->void:
	if not _enabled:return
	_wait=maxf(0.,_wait-dt)
	_age+=dt
	if w.actor.comfortable or w.port.in_flight() or w.work.mast or w.descent>0. or w.fast:
		if _probe:_retire()
		return
	_sample-=dt
	if _sample>0.:return
	_sample=.32
	var eye:Vector3=w.camera.position
	var rover:Node3D=w.freight.rover
	var point:=Vector3.INF
	var id:=0
	var power:=false
	var shade:=false
	# A fixed apron takes precedence over a vehicle visiting the same
	# deck. Bias the current berth to avoid flipping at adjacent airlocks.
	var nearest:=23.
	for p:Dictionary in w.hab.near(eye,38.):
		if p.kind!="hearth" or not w.hab_view.animate.has(p.id):continue
		var room:Dictionary=w.hab_view.animate[p.id]
		var base:Node3D=room.base
		if not base.visible:continue
		var apron:=base.position+base.basis*Vector3(0.,1.28,-11.7)
		var distance:=eye.distance_to(apron)-(3. if p.id==_source_id else 0.)
		if distance>=nearest:continue
		nearest=distance
		point=apron
		id=p.id
		power=room.get("powered",false)==true
		shade=base.get_meta("in_terrain_shadow",false)
	if not point.is_finite() and rover and eye.distance_squared_to(rover.position)<400. and absf(rover.speed_mps)<3.:
		id=-1
		point=rover.position+Vector3.UP*1.6
		if _source_id==id and point.distance_squared_to(_anchor)<49.:point=_anchor
	if not point.is_finite() and eye.distance_squared_to(w.pod.position)<361.:
		id=-2
		point=w.pod.position+Vector3(0.,1.7,-4.8)
	if not point.is_finite() or w.geo.height(point.x,point.z)>point.y-.12:
		if _probe:_retire()
		return
	if _probe and (_source_id!=id or point.distance_squared_to(_anchor)>18.*18.):_retire()
	# Forward+ schedules six faces and filtering over successive frames.
	# Even accelerated time or a flurry of builds cannot restart that pass.
	if _wait>0. or (RenderingServer.render_loop_enabled and Engine.get_frames_drawn()-_last_frame<16):return
	var beam:bool=rover!=null and rover.art!=null and not rover.art.lights.is_empty() and rover.art.lights[0].visible
	var signature:=[w.geo.revision,w.hab.revision,w.net.revision,power,shade,w.lamp.visible,beam,
			rover.get_instance_id() if rover else 0,w.lighting.sun.visible,w.lighting.sun.light_energy>0.]
	if point==_anchor and signature==_signature and _age<MAX_AGE and _sun.dot(w.lighting.direction)>.99939:return
	_capture(w,point,rover,id,signature)

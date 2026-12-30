extends RefCounted
## H01 and its integral L01. The auxiliary kit lock has different geometry.
## Only one set near the viewer. No simulation ticks, pressure changes or
## independent clocks on the buildings.
const Hearth:=preload("res://scripts/structures/hearth.gd")
const READOUT:=preload("res://scripts/frontier/hab/lock_readout.gdshader")
const AIR:=preload("res://scripts/frontier/hab/lock_mist.gdshader")
const FILM:=preload("res://scripts/frontier/hab/lock_beads.gdshader")
var _revision:=-1
var _eye:=Vector3.INF
var _id:=0
var _root:Node3D
var _faces:MeshInstance3D
var _plenum:MeshInstance3D
var _glass:Array[Dictionary]=[]
var _coating:ShaderMaterial
var _previous:=-1.
var _flow:=0.
var _wet:=0.
var _display:=Vector4i(-1,-1,-1,-1)


func update(w:Node,dt:float)->void:
	if w.quality<1 or not w.hab_view._homes:
		if _id:_release()
		_revision=-1
		return
	var eye:Vector3=w.camera.position
	if _revision!=w.hab.revision or _eye.distance_squared_to(eye)>2.25 or (_id and not is_instance_valid(_root)):
		_revision=w.hab.revision
		_eye=eye
		var best:=11.*11.
		var chosen:=0
		for p:Dictionary in w.hab.near(eye,18.):
			if p.kind!="hearth" or not w.hab_view.models.has(p.id):continue
			var d:=eye.distance_squared_to(w.hab.lock_center(p.id)+Vector3.UP*1.45)
			if d>=best:continue
			best=d
			chosen=p.id
		if _id!=chosen or (_id and w.hab_view.models.get(_id)!=_root):
			_release()
			if chosen:_mount(w.hab_view.models[chosen],chosen)
	if not _id or not w.hab.zones.has(_id):return
	var zone:Dictionary=w.hab.zones[_id]
	var state:Dictionary=w.hab.state[_id]
	var online:bool=w.hab._circuit(_id).get("active",false)
	_sample(state,zone.air/zone.volume,state.chamber/w.hab.LOCK_VOLUME,online,
		w.quality>=2 and w.particles>=2,dt)


func _mount(base:Node3D,id:int)->void:
	_root=base
	_id=id
	# Four existing hatch instruments. The button and guard stay exposed.
	# The authored leaf centres are 4.748 m and 6.800 + 1.551 m from H01.
	# Facing skin + display stack + lettering end 304.8 mm from each leaf.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z:float in [-4.748,-8.351]:
		for side:float in [-1.,1.]:
			for uv:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				st.set_uv(uv)
				st.set_color(Color(1. if z< -6. else 0.,0.,0.))
				st.add_vertex(Vector3(side*(1.516+(uv.x-.5)*.211),1.34+(.5-uv.y)*.229,z+side*.308))
	_faces=MeshInstance3D.new()
	_faces.name="PressureRepeater"
	_faces.mesh=st.commit()
	_faces.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_faces.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var panel:=ShaderMaterial.new()
	panel.shader=READOUT
	_faces.material_override=panel
	base.add_child(_faces)


func _release()->void:
	_dry()
	if is_instance_valid(_faces):_faces.free()
	if is_instance_valid(_plenum):_plenum.free()
	_faces=null
	_plenum=null
	_coating=null
	_root=null
	_id=0
	_flow=0.
	_previous=-1.
	_display=Vector4i(-1,-1,-1,-1)


func _dry()->void:
	_wet=0.
	for pane in _glass:
		if is_instance_valid(pane.leaf) and pane.leaf.get_surface_override_material(pane.slot)==_coating:
			pane.leaf.set_surface_override_material(pane.slot,pane.original)
	_glass.clear()


func _beads()->void:
	# Keep the original alpha ordering. Temporarily shade the actual single
	# glazing surface rather than stacking another pane over the leaf.
	var room:=_root.get_node_or_null(^"Hearth") as Hearth
	if not room:return
	for leaf:MeshInstance3D in room.leaves.LockOuter:
		for i in leaf.mesh.get_surface_count():
			var original:=leaf.get_surface_override_material(i)
			var source:=leaf.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or source.resource_name!="Hearth_pane":continue
			if not _coating:
				_coating=ShaderMaterial.new()
				_coating.shader=FILM
				_coating.set_shader_parameter("glass",source.albedo_color)
			_glass.append({"leaf":leaf,"slot":i,"original":original})
			leaf.set_surface_override_material(i,_coating)


func _diffuser()->void:
	# LockVentilation in art/habitat/cabin.py. The two 333 mm grilles
	# face down at 2.5535 m above the walking floor, Z -5.991 and -7.384.
	_plenum=MeshInstance3D.new()
	_plenum.name="LockDiffusers"
	var volume:=BoxMesh.new()
	volume.size=Vector3(1.18,.88,2.50)
	_plenum.mesh=volume
	_plenum.position=Vector3(0.,2.11,-6.6875)
	_plenum.layers=Hearth.LIGHT_MASK
	_plenum.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	_plenum.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air:=ShaderMaterial.new()
	air.shader=AIR
	_plenum.material_override=air
	_root.add_child(_plenum)


static func _pressure_percent(ratio:float)->int:
	# The repeater changes tint at 92%. Compare the unrounded pressure
	# first, preserving ordinary rounding elsewhere on the scale.
	return clampi(roundi(100.*ratio),0,91 if ratio<.92 else 100)


func _sample(state:Dictionary,cabin:float,chamber:float,online:bool,detail:bool,dt:float)->void:
	var change:=0. if _previous<0. else chamber-_previous
	_previous=chamber
	var closed:bool=state.inner<=.001 and state.outer<=.001
	# Observe actual mass transfer. A target with a starved reservoir
	# or a vacuum crossing cannot start a pulse. Suppress time skips.
	if not closed or dt<=0. or dt>.2 or absf(change)>.2:_flow=0.
	elif absf(change)>.00001:_flow=signf(change)
	else:_flow=move_toward(_flow,0.,dt*8.)
	var display:=Vector4i(_pressure_percent(cabin),_pressure_percent(chamber),int(signf(_flow)),int(online))
	if display!=_display:
		_display=display
		(_faces.material_override as ShaderMaterial).set_shader_parameter("reading",Vector4(display))
	var intake:bool=detail and online and closed and not state.manual and state.target==1 and chamber>.065 and chamber<.999 and _flow>0.
	if intake:
		if not _plenum:_diffuser()
		_plenum.show()
		(_plenum.material_override as ShaderMaterial).set_shader_parameter("charge",Vector2(chamber,_flow))
	elif _plenum:_plenum.hide()
	# The model has no humidity gauge. Infer a short-lived cold edge film
	# only on an observed fill, then let it clear as the air circulates.
	if not detail or chamber<.065 or state.outer>.001 or not online:
		if _wet>0.:_dry()
		return
	if intake and _wet<=0.:_beads()
	if intake or _wet>0.:
		_wet=move_toward(_wet,1. if intake else 0.,dt*(2.3 if intake else .33))
		if _wet<=0.:_dry()
		elif _coating:_coating.set_shader_parameter("dew",_wet)

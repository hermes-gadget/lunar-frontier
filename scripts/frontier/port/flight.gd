extends Node3D
## Surface coverage is filmed at the player's apron. The orbital viewport
## stages metre-scale docking over the live survey, then cuts back to Hearth.
const Loading=preload("res://scripts/structures/flight_loading.gd")
const Space=preload("res://scripts/frontier/port/orbital_camera.gd")
const FlightMix=preload("res://scripts/audio/flight_mix.gd")
const Vehicle=preload("res://scripts/vehicles/flight_art.gd")
const Plume=preload("res://scripts/vehicles/plume.gd")
const Views=preload("res://scripts/frontier/port/flight_views.gd")
const IGNITION:=21.79
const PREPARE_BY:=15.5
const CALLS:=[[16.,"noor_start"],[58.24,"noor_dock"],[85.1,"sam_burn"],[97.02,"noor_farewell"]]
var w:Node
var site:Node3D
var valley:Dictionary
var field:Node3D
var quality:=0
var orders:={"delivered":Vehicle.HOLD}
var number:=0
var modern:=false
var ticket:=0
var views:=Views.new()
var loader:=Loading.new()
var plume:Node3D
var orbit:SubViewport
var mix:Node
var saved:Dictionary
var _call:=0
var _elapsed:=0.
var _leg:=""
var _detail:=""
var _insert:=false
var _star:MeshInstance3D
var _before:=Transform3D.IDENTITY
var _side:=1.


## Freeze the assignment before orbital assets begin loading. A replay
## can be much later than dispatch, and archived numbers need not be 1–3.
static func ticket_for(world:Node,index:int,replay:bool)->int:
	var control=world.get("orbit")
	if not control or not control.get("voyage"):return 0
	var record=control.voyage
	if record.sections!=5:return 0
	if replay:return record.tickets.find(index)+1
	if record.departed or record.fills()>=3:return 0
	var port=world.port
	var pad:int=port._voyage.get("id",0)
	if port.manifests.get(pad,{}).get("paid",{})!=port.PARTS:return 0
	return record.fills()+1


func legacy_departure()->bool:
	return number==3 and not modern


func duration()->float:
	return 106. if legacy_departure() else 78.


func begin(owner:Node,surface:Node3D,index:int,start:float,view:=0,replay:=false)->bool:
	w=owner
	site=surface
	number=index
	var control=w.get("orbit")
	modern=control!=null and control.get("voyage")!=null
	ticket=ticket_for(w,index,replay)
	if modern:start=minf(start,duration())
	valley={"lighting":w.lighting}
	field=w.geo
	quality=w.quality
	_before=site.tanker.transform
	saved={"view":w.camera.global_transform,"fov":w.camera.fov,"near":w.camera.near,
			"far":w.camera.far,"environment":w.camera.environment,"mask":w.camera.cull_mask}
	site.show_load(Vehicle.HOLD,true,false,true)
	site.sequence=true
	if not loader.setup(site,quality):return false
	plume=Plume.new()
	add_child(plume)
	if not plume.setup(site.tanker,maxi(0,w.particles-1),site.model,field.height):return false
	orbit=Space.new()
	add_child(orbit)
	orbit.prepare(self,site.global_position)
	views.setup(self,view,replay)
	# Don't roll the recorder while loading a late checkpoint's orbital art.
	if start>=PREPARE_BY and not orbit.finish_preparing(self,true):return false
	mix=FlightMix.new()
	add_child(mix)
	w.audio.mute_field()
	# A restored channel reconnects at its saved sample on the next tick.
	if start<=0.:w.channel.clear_channel()
	mix.start(start)
	_side=1. if (site.global_basis.inverse()*w.lighting.direction).x>0. else -1.
	while _call<CALLS.size() and CALLS[_call][0]<=start:_call+=1
	w.camera.far=maxf(8500.,w.camera.far)
	return advance(start)


func refresh_graphics()->void:
	# Preserve the current shot, radio cue and flight clock even if Apply
	# is pressed during a burn. Pending orbital assets read quality later.
	quality=w.quality
	views.refresh_graphics()
	plume.set_detail(maxi(0,w.particles-1))
	if orbit.ready_for_flight:orbit.quality(self)


func advance(t:float)->bool:
	if modern:t=minf(t,duration())
	_elapsed=t
	if t>=2. and not orbit.ready_for_flight:
		var required:=t>=PREPARE_BY
		if not orbit.finish_preparing(self,required) and required:return false
	while _call<CALLS.size() and t>=CALLS[_call][0]:
		w.channel.priority(CALLS[_call][1])
		_call+=1
	mix.sample(t,w.channel.current!="")
	if t<Space.INSERT:
		_surface(t)
	else:
		if loader.active:loader.finish()
		site.tanker.hide()
		site.hull.collision_layer=0
		site.parts.LaunchHold.hide()
		plume.hide()
		_insert=t<Space.HOME or views.mode==Views.ORBITAL
		orbit.render_target_update_mode=(SubViewport.UPDATE_ALWAYS if _insert
				else SubViewport.UPDATE_DISABLED)
		if _insert:
			orbit.tracking=views.mode==Views.ORBITAL
			orbit.sample(t)
			_leg=orbit.leg
			_detail=orbit.display
		if legacy_departure():
			# Bring the active surface camera over the yard before the cut, so
			# distant terrain and machinery can stream in behind the downlink.
			if t>=Space.HOME-4.:_home(maxf(0.,t-Space.HOME))
			if t>=Space.BURN:_burn(t-Space.HOME)
	views.present(t,_insert)
	return true


func delivered()->bool:
	if not orbit.ready_for_flight and not orbit.finish_preparing(self,true):return false
	orbit.sample(69.81)
	if not orbit.link.engaged or orbit.oxygen!=24. or orbit.hydrogen!=24.:return false
	orbit.sample(87. if legacy_departure() else 76.)
	return true


func _look(key:String,eye:Vector3,target:Vector3,angle:float)->void:
	eye=views.exterior(eye)
	views.direct(key,Transform3D(Basis.looking_at(target-eye),eye),angle)


func _surface(t:float)->void:
	if t<16.:
		loader.sample(t)
		var key:=loader.current_view()
		var aspect:=get_viewport().get_visible_rect().size.aspect()
		views.direct(key,loader.view(key),loader.field_of_view(key,aspect),
				loader.camera_mounts[key].near_m)
		_leg="FINAL LOAD"
		_detail=("F07 delivery" if key=="lift"
				else "Secure payload" if key=="delivery" else "Isolate umbilicals")
		return
	if loader.active:loader.finish()
	var age:=maxf(t-IGNITION,0.)
	var throttle:=smoothstep(0.,.57,age)
	# 6.32 m/s² engine acceleration less 1.62 m/s² lunar gravity.
	var run:=maxf(0.,age-.47)
	var climb:=2.35*run*run
	var pitch:=maxf(0.,run-5.8)
	site.tanker.position=_before.origin+Vector3(0,climb,-.077*pitch*pitch*pitch)
	site.tanker.rotation.x=-deg_to_rad(14.)*smoothstep(5.8,12.,run)
	site.tanker.command(0.,smoothstep(16.54,19.93,t),0.,throttle)
	plume.sample(t,throttle,Vector4.ZERO,age if t>=IGNITION and w.particles>0 else -1.)
	if t>=IGNITION:
		site.hull.collision_layer=0
		site.parts.LaunchHold.hide()
	var target:Vector3=site.tanker.global_position+site.tanker.global_basis.y*7.13
	if t<18.76:
		_look("tower",site.to_global(Vector3(_side*31.,14.-(t-16.)*.6,-27.)),target,31.)
	elif age<2.47:
		var dolly:=clampf((t-18.76)*.19,0.,1.)
		_look("deck",site.to_global(Vector3(_side*(19.5-dolly*2.4),4.67+dolly*2.15,22.)),
				target-Vector3.UP*1.73,45.+age*4.)
	elif age<5.93:
		if number==2:
			var u:=smoothstep(2.47,5.93,age)
			var eye:=site.to_global(Vector3(_side*(34.+9.*u),19.3+11.*u,31.))
			_look("gantry",eye,target-Vector3.UP,29.)
		else:_look("track",site.to_global(Vector3(_side*59.,5.,47.)),target,19.)
	elif age<8.03:
		# Keep the works that fed this flight beneath the rising tanker.
		var u:=smoothstep(5.93,8.03,age)
		var side:=views.settlement.departure.rotated(Vector3.UP,-.4+.45*u)
		var eye:=target+side*(18.+4.*u)+Vector3.UP*(30.+3.*u)
		_look("yard",eye,target-Vector3.UP*3.8,43.)
	else:
		# The final chase picks up the sunward side at any launch hour.
		var u:=smoothstep(8.03,Space.INSERT-IGNITION,age)
		var sun:Vector3=w.lighting.direction
		var flank:=Vector3(sun.x,0.,sun.z).normalized().rotated(Vector3.UP,-.53+.49*u)
		var eye:=target+flank*(39.+6.*u)+Vector3.UP*(23.-13.*u)
		_look("climb",eye,target-Vector3.UP*2.4,34.)
	_leg="ASCENT" if age>0. else "COUNTDOWN"
	_detail="%d m    /    %.1f m/s"%[roundi(climb),4.7*run] if age>0. else "T − %.1f s"%(IGNITION-t)


func _home(t:float)->void:
	views.settlement.return_view(views,t)
	if not _insert:
		_leg="SURFACE OPERATIONS"
		_detail="Mars injection confirmed"


func _burn(t:float)->void:
	if not _star:
		_star=MeshInstance3D.new()
		var glow:=QuadMesh.new()
		glow.size=Vector2(246.,94.)
		glow.center_offset=Vector3(-61.5,0.,0.)
		var shader:=ShaderMaterial.new()
		shader.shader=preload("res://shaders/frontier_departure.gdshader")
		glow.material=shader
		_star.mesh=glow
		_star.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_star)
	# The distant burn must not parallax across a cut to a different
	# district. Place it relative to the actual camera at the same bearing.
	var origin:=views.sky_origin()
	var ray:=views.settlement.burn_ray(t)
	_star.global_position=origin+ray*3600.
	_star.look_at(origin,Vector3.UP,true)
	_star.rotate_object_local(Vector3.BACK,.28)
	var ignition:=smoothstep(0.,.76,t+Space.HOME-Space.BURN)
	var distance:=1.-.22*smoothstep(1.,12.,t)
	_star.scale=Vector3.ONE*lerpf(.04,1.42,ignition)*distance


func draw(canvas:Control)->void:
	views.draw(canvas,_leg,_detail,_elapsed,_insert)


func stop()->void:
	# queue_free is deferred. A retry or restore can already own the
	# screen by the time this node actually leaves the tree.
	if orbit:orbit.render_target_update_mode=SubViewport.UPDATE_DISABLED
	views.suspend()
	if mix:mix.finish()
	if loader.active:loader.reset()
	if is_instance_valid(site):
		site.tanker.transform=_before
		site.tanker.command(0.,0.,0.,0.)
		site.tanker.show()
		site.hull.collision_layer=1
		site.sequence=false
		site.show_load({},false,true)
	if not saved.is_empty() and is_instance_valid(w.camera):
		w.camera.global_transform=saved.view
		w.camera.fov=saved.fov
		w.camera.near=saved.near
		w.camera.far=saved.far
		w.camera.environment=saved.environment
		w.camera.cull_mask=saved.mask
		w.camera.reset_physics_interpolation()
	w.channel.clear_channel()

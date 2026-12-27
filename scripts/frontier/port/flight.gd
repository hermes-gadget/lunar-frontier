extends Node3D
## Surface coverage is filmed at the player's apron. The orbital viewport
## stages metre-scale docking over the live survey, then cuts back to Hearth.
const Loading=preload("res://scripts/structures/flight_loading.gd")
const Space=preload("res://scripts/world/rendezvous.gd")
const FlightMix=preload("res://scripts/audio/flight_mix.gd")
const Vehicle=preload("res://scripts/vehicles/flight_art.gd")
const Plume=preload("res://scripts/vehicles/plume.gd")
const IGNITION:=21.79
const CALLS:=[[16.,"noor_start"],[58.24,"noor_dock"],[85.1,"sam_burn"],[97.02,"noor_farewell"]]
var w:Node
var site:Node3D
var valley:Dictionary
var field:Node3D
var quality:=0
var orders:={"delivered":Vehicle.HOLD}
var number:=0
var loader:=Loading.new()
var plume:Node3D
var orbit:SubViewport
var mix:Node
var saved:Dictionary
var _call:=0
var _elapsed:=0.
var _cut:=""
var _leg:=""
var _detail:=""
var _insert:=false
var _star:MeshInstance3D
var _before:=Transform3D.IDENTITY
var _side:=1.


func begin(owner:Node,surface:Node3D,index:int,start:float)->bool:
	w=owner
	site=surface
	number=index
	valley={"lighting":w.lighting}
	field=w.geo
	quality=w.quality
	_before=site.tanker.transform
	saved={"view":w.camera.global_transform,"fov":w.camera.fov,"near":w.camera.near,"far":w.camera.far}
	site.show_load(Vehicle.HOLD,true,false,true)
	site.sequence=true
	if not loader.setup(site,quality):return false
	plume=Plume.new()
	add_child(plume)
	if not plume.setup(site.tanker,maxi(0,w.particles-1),site.model,field.height):return false
	orbit=Space.new()
	add_child(orbit)
	orbit.prepare(self,site.global_position)
	mix=FlightMix.new()
	add_child(mix)
	w.audio.mute_field()
	w.channel.clear_channel()
	mix.start()
	_side=1. if (site.global_basis.inverse()*w.lighting.direction).x>0. else -1.
	while _call<CALLS.size() and CALLS[_call][0]<start-.25:_call+=1
	w.camera.far=maxf(8500.,w.camera.far)
	return advance(start)


func advance(t:float)->bool:
	_elapsed=t
	if t>=2. and not orbit.ready_for_flight:
		var required:=t>=15.5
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
		_insert=t<Space.HOME
		orbit.render_target_update_mode=SubViewport.UPDATE_ALWAYS if _insert else SubViewport.UPDATE_DISABLED
		if _insert:
			orbit.sample(t)
			_leg=orbit.leg
			_detail=orbit.display
		else:_home(t-Space.HOME)
	return true


func delivered()->bool:
	if not orbit.ready_for_flight and not orbit.finish_preparing(self,true):return false
	orbit.sample(69.81)
	if not orbit.link.engaged or orbit.oxygen!=24. or orbit.hydrogen!=24.:return false
	orbit.sample(87. if number==3 else 76.)
	return true


func _pose(key:String,pose:Transform3D,fov:float,near:=.085)->void:
	w.camera.global_transform=pose
	w.camera.near=near
	w.camera.fov=fov
	if _cut!=key:w.camera.reset_physics_interpolation()
	_cut=key


func _look(key:String,eye:Vector3,target:Vector3,angle:float)->void:
	eye.y=maxf(eye.y,field.height(eye.x,eye.z)+2.)
	_pose(key,Transform3D(Basis.looking_at(target-eye),eye),angle)


func _surface(t:float)->void:
	if t<16.:
		loader.sample(t)
		var key:=loader.current_view()
		var aspect:=get_viewport().get_visible_rect().size.aspect()
		_pose(key,loader.view(key),loader.field_of_view(key,aspect),loader.camera_mounts[key].near_m)
		_leg="FINAL LOAD"
		_detail="F07 delivery" if key=="lift" else "Secure payload" if key=="delivery" else "Isolate umbilicals"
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
		_look("deck",site.to_global(Vector3(_side*(19.5-dolly*2.4),4.67+dolly*2.15,22.)),target-Vector3.UP*1.73,45.+age*4.)
	elif age<5.93:
		_look("track",site.to_global(Vector3(_side*59.,5.,47.)),target,19.)
	else:
		_look("climb",site.to_global(Vector3(-45.+(age-6.)*5.9,climb+25.,39.)),target-Vector3.UP*4.,34.)
	_leg="ASCENT" if age>0. else "COUNTDOWN"
	_detail="%d m    /    %.1f m/s"%[roundi(climb),4.7*run] if age>0. else "T − %.1f s"%(IGNITION-t)


func _home(t:float)->void:
	var id:int=w.works.nearest("hearth",site.global_position)
	var home:Vector3=w.works.sites[id].pos if id else site.global_position
	var eye:=home+Vector3(27.-t*1.23,17.-t*.46,73.-t*1.32)
	eye.y=maxf(eye.y,field.height(eye.x,eye.z)+10.)
	_look("colony",eye,home+Vector3(-7.+t*.19,6.5+t*.31,-13.),44.)
	_leg="SURFACE OPERATIONS"
	_detail="Mars injection confirmed"
	if not _star:
		_star=MeshInstance3D.new()
		var glow:=QuadMesh.new()
		glow.size=Vector2(24.,24.)
		var shader:=ShaderMaterial.new()
		shader.shader=preload("res://shaders/distant_burn.gdshader")
		glow.material=shader
		_star.mesh=glow
		_star.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_star)
	var ray:=Vector3(-.61+t*.019,.175+t*.004,-1.).normalized()
	_star.global_position=home+ray*3600.
	_star.look_at(eye,Vector3.UP,true)


func draw(canvas:Control)->void:
	var span:Vector2=canvas.span
	if _insert:canvas.draw_texture_rect(orbit.get_texture(),Rect2(Vector2.ZERO,span),false)
	var ink:=Color("07141de8")
	canvas.draw_rect(Rect2(0,0,span.x,60),ink)
	canvas.draw_rect(Rect2(0,span.y-78,span.x,78),ink)
	canvas.copy(Vector2(44,39),"HARRIER   /   %02d     ·     %s"%[number,_leg],22,Color("9ce8ee"))
	canvas.copy(Vector2(span.x-44,39),_detail,21,Color.WHITE,null,1.)
	var caption:String=w.channel.current
	if caption!="" and canvas.subtitles:caption=w.channel.title()+"   ·   "+w.channel.LINES[caption]
	else:caption="HALCYON    /    Mars transfer" if number==3 else "POLAR ORBIT    /    Tanker service"
	canvas.copy(Vector2(44,span.y-31),caption,20,Color.WHITE)
	canvas.copy(Vector2(span.x-44,span.y-31),w.controls.hint("use")+"    Skip flight",20,Color("feb767"),null,1.)


func stop()->void:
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
		w.camera.reset_physics_interpolation()
	w.channel.clear_channel()

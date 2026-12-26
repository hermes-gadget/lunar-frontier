extends Node
## The range owns one live ship until ignition. The orbital view uses the
## actual signed manifest and returns to the same running surface session.
const Site:=preload("res://scripts/structures/launch_site.gd")
const Loading:=preload("res://scripts/structures/flight_loading.gd")
const SPACE:=preload("res://scripts/world/rendezvous.gd")
const FlightMix:=preload("res://scripts/audio/flight_mix.gd")
const Monitor:=preload("res://scripts/ui/flight_monitor.gd")
const Plume:=preload("res://scripts/vehicles/plume.gd")
const IGNITION:=21.79
const END:=106.
const CALLS:=[[16.,"noor_start"],[58.24,"noor_dock"],[85.1,"sam_burn"],[97.02,"noor_farewell"]]

var game:Node
var site:Site
var gallery:Site
var pad_id:=0
var seat_id:=0
var seconds:=0.
var hold:=0.
var ignited:=false
var received:=false
var active:=false
var before:Dictionary
var loader:=Loading.new()
var orbit:SPACE
var monitor:Monitor
var mix:FlightMix
var _video:TextureRect
var _flame:Plume
var _release:=false
var _call:=0
var _deck_side:=Vector3.ZERO
var _planet:=false
var _origin:=Vector3.ZERO
var _home:=Vector3.ZERO
var _lamp:=false
var _flood:=0.
var _tower_basis:=Basis.IDENTITY
var _beams:=0.
var _cut:=""
var _pass:MeshInstance3D


func start(field:Node,backup:Dictionary) -> bool:
	game=field
	before=backup
	pad_id=game.orders.station()
	seat_id=game.camp.cabin
	if not pad_id or not seat_id or game.camp.zone!="gallery" or game.pilot.driving:return false
	if game.orders.underway or game.orders.block_reason()!="":return false
	site=game.camp.rigs[pad_id]
	gallery=game.camp.rigs[seat_id]
	site.show_load(game.orders.delivered,true,false,true)
	site.sequence=true
	if not loader.setup(site,game.quality):
		site.sequence=false
		return false
	_origin=site.tanker.position
	_flame=Plume.new()
	add_child(_flame)
	if not _flame.setup(site.tanker,maxi(0,game.particles-1),site.model,game.field.height):
		loader.reset()
		site.sequence=false
		return false
	_home=game.yard.units[game.yard.closest("hearth",Vector3.ZERO)].position
	game.orders.underway=true
	game.close_panel()
	game.audio.mute_field()
	game.channel.clear_channel()
	game.visor.hide()
	game.overlay.hide()
	game.hands.sample(0.,game.actor,false,false)
	_lamp=game.lamp.visible
	game.lamp.hide()
	_flood=site.lights.TowerLight.light_energy
	_tower_basis=site.lights.TowerLight.basis
	_beams=64. if not game.field.sun_visible(site.socket("TankerAim"),game.valley.lighting.direction) else 28.
	# Pick the sunlit side of the apron but stay away from the
	# tower and lift axes. The choice stays fixed during the cut.
	var sun:Vector3=site.global_basis.inverse()*game.valley.lighting.direction
	_deck_side=Vector3(1. if sun.x>0. else -1.,1.,1. if sun.z>0. else -1.)
	gallery.cutoff(1.,0.)
	game.scope_view=0.
	game.scope_ready=false
	game._lens=0.
	game._operate=false
	game._jump=false
	game._scan=false
	game._tool_trigger=true
	var layer:=CanvasLayer.new()
	layer.layer=20
	add_child(layer)
	orbit=SPACE.new()
	add_child(orbit)
	orbit.prepare(game,site.global_position)
	_video=TextureRect.new()
	_video.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_video.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_video.texture=orbit.get_texture()
	_video.hide()
	layer.add_child(_video)
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	monitor=Monitor.new()
	monitor.mission=self
	layer.add_child(monitor)
	mix=FlightMix.new()
	add_child(mix)
	mix.start()
	active=true
	_ground()
	return true


func quality() -> void:
	if not active:return
	orbit.quality(game)
	_flame.set_detail(maxi(0,game.particles-1))
	game.hands.sample(0.,game.actor,false,false)


func _block() -> String:
	if game.camp.cabin!=seat_id or game.camp.zone!="gallery":return "Return to the observation gallery."
	return game.orders.block_reason()


func tick(dt:float) -> void:
	if not active:return
	seconds+=dt
	if not game.inputs.held("use"):
		_release=true
		hold=0.
	elif _release:
		hold+=dt/(1.65 if ignited else .62)
	if not ignited:
		var message:=_block()
		if message!="" or hold>=1.:
			close(message if message!="" else "Manual cutoff. The shipment is secure.")
			return
		gallery.cutoff(1.,hold)
		if seconds>=2. and not orbit.ready_for_flight:
			var required:=seconds>=15.5
			if not orbit.finish_preparing(game,required) and required:
				close("Flight instruments offline. The shipment is secure.")
				return
		if seconds>=IGNITION:
			ignited=true
			_release=false
			hold=0.
			site.hull.collision_layer=0
			site.parts.LaunchHold.hide()
			game.orders.disconnect_ground()
			gallery.cutoff(0.,0.)
			game.inputs.rumble(.44,.3,.62)
	elif hold>=1. or seconds>=END:
		close()
		return
	while _call<CALLS.size() and seconds>=CALLS[_call][0]:
		game.channel.priority(CALLS[_call][1])
		_call+=1
	game.channel.tick(dt,true)
	mix.sample(seconds,game.channel.current!="")
	if seconds<SPACE.INSERT:
		_ground()
	elif seconds<SPACE.HOME:
		if not _planet:
			_screen(true)
			site.tanker.hide()
			_flame.hide()
			# The sequence reservation prevents routine field updates.
			site.parts.LaunchFuelGauge.hide()
			site.parts.LaunchCargoGauge.hide()
		orbit.sample(seconds)
		monitor.stage=orbit.leg
		monitor.status=orbit.display
		if orbit.link.engaged and orbit.oxygen==24. and orbit.hydrogen==24.:received=true
	else:
		if _planet:_screen(false)
		_return_home()
	monitor.empty=1.-smoothstep(0.,.38,seconds)+smoothstep(END-.61,END,seconds)
	monitor.queue_redraw()


func _screen(enabled:bool) -> void:
	_planet=enabled
	_video.visible=enabled
	orbit.render_target_update_mode=SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	# Keep the root canvas alive for the controls and the pause menu.
	get_viewport().disable_3d=enabled


func _pose(id:String,pose:Transform3D,fov:float,near:=.085) -> void:
	var eye:Camera3D=game.camera
	eye.global_transform=pose
	eye.fov=fov
	eye.near=near
	if id!=_cut:
		eye.reset_physics_interpolation()
		_cut=id


func _look(id:String,position:Vector3,target:Vector3,fov:float) -> void:
	_pose(id,Transform3D(Basis.looking_at(target-position),position),fov)


func _ground() -> void:
	var t:=seconds
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	if t<16.:
		loader.sample(t)
		var key:=loader.current_view()
		_pose(key,loader.view(key),loader.field_of_view(key,aspect),loader.camera_mounts[key].near_m)
		monitor.stage="FINAL LOAD"
		match key:
			"lift":monitor.status="L01    /    F07 transfer case"
			"delivery":monitor.status="Harrier    /    Secure cargo"
			"booms":monitor.status="Feed arms    /    Isolate lines"
		return
	if loader.active:loader.finish()
	var age:=maxf(t-IGNITION,0.)
	var throttle:=smoothstep(0.,.57,age)
	# The rocket is restrained during ignition. Engine acceleration
	# 6.32 m/s² less lunar gravity 1.62 m/s², followed by a pitch-over.
	var run:=maxf(age-.47,0.)
	var climb:=2.35*run*run
	var turn:=maxf(run-5.8,0.)
	var track:=turn*turn*turn*.077
	site.tanker.position=_origin+Vector3(0.,climb,-track)
	site.tanker.rotation.x=-deg_to_rad(14.)*smoothstep(5.8,12.,run)
	site.tanker.command(0.,smoothstep(16.54,19.93,t),0.,throttle)
	_flame.sample(t,throttle,Vector4.ZERO,age if ignited and game.particles>0 else -1.)
	# Switch the pair of physical tower lights from work to tracking
	# intensity once the transfer arms are clear. Slue through the
	# first 8 m of travel and return to the inspection position.
	var lamp:SpotLight3D=site.lights.TowerLight
	var beam:=smoothstep(16.,18.65,t)*(1.-smoothstep(2.65,4.18,age))
	lamp.light_energy=lerpf(_flood,_beams,beam)
	var aim:=Vector3(0.,8.6+minf(8.,climb),0.)-lamp.position
	lamp.basis=_tower_basis.slerp(Basis.looking_at(aim),beam)
	var target:=site.tanker.global_position+site.global_basis*(site.tanker.basis*Vector3.UP)*7.13
	if t<18.76:
		_look("scope",gallery.sight_camera.origin,target,gallery.sight_fov*1.11)
	elif age>=2.47 and age<5.93:
		# Track from the moving eyepiece. Rotating just the camera lets
		# the static front rim sweep over Harrier as elevation increases.
		gallery.aim_scope(target)
		_pose("scope",gallery.sight_camera,gallery.sight_fov*1.11)
	elif age<2.47:
		var dolly:=clampf((t-18.76)*.19,0.,1.)
		var at:=site.to_global(_deck_side*Vector3(19.5-dolly*2.4,4.67+dolly*2.15,22.))
		_look("deck",at,target-Vector3.UP*1.73,45.+age*4.)
	else:
		if _cut=="scope":gallery.aim_scope(site.socket("TankerAim"))
		var camera:=site.to_global(Vector3(-45.+(age-6.)*5.9,climb+25.,39.))
		_look("lift",camera,target-Vector3.UP*4.,34.)
	monitor.stage="ASCENT" if ignited else "COUNTDOWN"
	if ignited:
		monitor.status="%d m    /    %.1f m/s"%[roundi(climb),4.70*run]
	else:monitor.status=("G01" if _cut=="scope" else "L01")+"    /    Cleared for ignition"


func _return_home() -> void:
	var age:=seconds-SPACE.HOME
	var at:=_home+Vector3(27.-age*1.23,17.-age*.46,73.-age*1.32)
	at.y=maxf(at.y,game.field.height(at.x,at.z)+10.)
	var aim:=_home+Vector3(-7.+age*.19,6.5+age*.31,-13.)
	_look("hearth",at,aim,44.)
	game.camp.luminaires.observe(at)
	monitor.stage="SURFACE OPERATIONS"
	monitor.status="Hearth    /    Three on watch"
	_beacon(age)


func rocks_at() -> Vector3:
	if seconds>=SPACE.HOME:return _home
	if seconds<SPACE.INSERT:return site.global_position
	return game.actor.position


func _beacon(age:float) -> void:
	# At a hundred kilometres the ship itself is below a pixel on most
	# screens. Only the luminous exhaust is resolved on the surface.
	if not _pass:
		_pass=MeshInstance3D.new()
		var target:=QuadMesh.new()
		target.size=Vector2(24.,24.)
		var material:=ShaderMaterial.new()
		material.shader=preload("res://shaders/distant_burn.gdshader")
		target.material=material
		_pass.mesh=target
		_pass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pass)
	var dir:=Vector3(-.61+age*.019,.175+age*.004,-1.).normalized()
	_pass.position=_home+dir*3600.
	_pass.look_at(game.camera.global_position,Vector3.UP,true)


func close(reason:="") -> void:
	if not active:return
	active=false
	mix.finish()
	game.channel.clear_channel()
	if _planet:_screen(false)
	if loader.active:loader.reset()
	site.tanker.position=_origin
	site.tanker.rotation=Vector3.ZERO
	site.tanker.command(0.,0.,0.,0.)
	gallery.cutoff(0.,0.)
	gallery.aim_scope(site.socket("TankerAim"))
	site.sequence=false
	site.lights.TowerLight.light_energy=_flood
	site.lights.TowerLight.basis=_tower_basis
	if ignited:
		# The player may skip the recording after ignition. Complete the
		# mechanical handoff at its normal final pose before signing.
		if not received:
			orbit.sample(69.81)
			received=orbit.link.engaged and orbit.oxygen==24. and orbit.hydrogen==24.
		if received:
			orbit.sample(79.)
			received=game.orders.complete_flight()
	if not received:
		game.orders.underway=false
		game.orders.set_conditioning(false)
		if reason=="":reason="Transfer not confirmed. Shipment restored."
	var apron:Dictionary=game.yard.units[pad_id]
	site.show_load(game.orders.delivered,apron.powered,received,false)
	game.camera.near=.043
	game.camera.far=8500.
	game.camera.global_transform=game.actor.eye_transform()
	game.camera.fov=game.fov
	game.camera.reset_physics_interpolation()
	game.lamp.visible=_lamp
	game.inputs.clear()
	game.visor.show()
	game._tool_trigger=true
	game.flight=null
	if received:
		game.channel.played["noor_farewell"]=true
		game.report("Halcyon is bound for Mars","Surface operations continue. Open the field desk for new engineering commissions.")
		game.milestone.emit("departure")
	else:
		game.report("Launch held",reason)
		game.audio.one("back","Interface")
	queue_free()


func _exit_tree() -> void:
	if _planet and is_inside_tree():_screen(false)
	if active and mix:mix.finish()
	if loader.active:loader.reset()

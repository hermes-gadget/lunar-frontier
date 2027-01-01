extends SubViewport
## A local vehicle frame keeps the measured millimetre gaps as the limb
## moves below us. Surface systems remain in their own world throughout.
const Orbit:=preload("res://scripts/world/orbit.gd")
const Lighting:=preload("res://scripts/world/lighting.gd")
const Optics:=preload("res://scripts/world/field_optics.gd")
const Vehicle:=preload("res://scripts/vehicles/flight_art.gd")
const Coupler:=preload("res://scripts/vehicles/coupler.gd")
const Plume:=preload("res://scripts/vehicles/plume.gd")
const INSERT:=34.
const APPROACH:=40.
const CONTACT:=54.
const LOCK:=58.2
const RELEASE:=72.6
const BURN:=82.
const HOME:=94.4

var harrier:Vehicle
var halcyon:Vehicle
var link:Coupler
var _spray:Plume
var _cruise:Plume
var _sky:ShaderMaterial
var _sun:DirectionalLight3D
var _env:Environment
var _loader:Thread
var _feed:Viewport
var _heading:=Vector2.UP
var _origin:=Vector2.ZERO
var _day:=Vector3.UP
var _aspect:=1.
var _shot:=""
var ready_for_flight:=false
var limb:Orbit
var eye:Camera3D
var gap:=0.
var oxygen:=0.
var hydrogen:=0.
var drive:=0.
var leg:=""
var display:=""

func _init() -> void:
	name="Rendezvous"
	own_world_3d=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	gui_disable_input=true


func prepare(game:Node,launch:Vector3) -> void:
	_feed=game.get_viewport()
	_origin=Vector2(launch.x,launch.z)
	_day=game.valley.lighting.direction
	# A sunward ascent gives the near-polar orbit a lit rendezvous.
	_heading=Vector2(_day.x,_day.z).normalized().rotated(.71)
	_loader=Thread.new()
	if _loader.start(Orbit.read_charts)!=OK:_loader=null
	limb=Orbit.new()
	add_child(limb)
	eye=Camera3D.new()
	add_child(eye)
	eye.far=450.
	eye.current=true
	_sun=DirectionalLight3D.new()
	_sun.light_energy=Lighting.SUN_ENERGY
	_sun.light_color=Lighting.SUN_COLOR
	_sun.light_specular=Lighting.SUN_SPECULAR
	_sun.shadow_contact_shadows_allow=false
	_sun.directional_shadow_blend_splits=true
	_sun.directional_shadow_max_distance=220.
	add_child(_sun)
	# Keep one radiance map for this world's repeat flights. Each pass
	# rotates its own lens without allocating another incremental sky.
	var weather:Lighting=game.valley.lighting
	_env=weather.env.duplicate()
	if not weather.rendezvous_sky:
		_sky=ShaderMaterial.new()
		_sky.shader=Lighting.SKY_SHADER
		_sky.set_shader_parameter("earth_map",Lighting.EARTH_MAP)
		_sky.set_shader_parameter("earth_vector",Lighting.HOME)
		weather.rendezvous_sky=Sky.new()
		weather.rendezvous_sky.sky_material=_sky
		weather.rendezvous_sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
		weather.rendezvous_sky.radiance_size=Sky.RADIANCE_SIZE_64
	_env.sky=weather.rendezvous_sky
	_sky=_env.sky.sky_material
	_sky.set_shader_parameter("sun_vector",_day)
	Lighting.copy_sky(weather.sky_surface,_sky)
	var background:=WorldEnvironment.new()
	background.environment=_env
	add_child(background)
	_feed.size_changed.connect(_dimensions)
	_dimensions()


func _dimensions() -> void:
	# Under canvas_items the visible rect is in interface units. The
	# full-screen orbital lens must occupy the actual game framebuffer
	# before its own 3D resolution scale is applied.
	var pixels:Vector2i=(_feed as Window).size if _feed is Window else Vector2i(_feed.get_visible_rect().size)
	size=pixels.max(Vector2i(8,8))
	_aspect=float(size.x)/size.y


func finish_preparing(game:Node,wait:bool) -> bool:
	if ready_for_flight:return true
	if _loader and _loader.is_alive() and not wait:return false
	var charts:Dictionary=_loader.wait_to_finish() if _loader else Orbit.read_charts()
	_loader=null
	var q:int=game.quality
	if charts.is_empty() or not limb.setup(q,game.field,charts):return false
	harrier=Vehicle.make("tanker")
	halcyon=Vehicle.make("halcyon")
	add_child(harrier)
	add_child(halcyon)
	harrier.assemble(game.orders.delivered)
	link=Coupler.new()
	add_child(link)
	if not link.setup(harrier,halcyon,q):return false
	_spray=Plume.new()
	_cruise=Plume.new()
	add_child(_spray)
	add_child(_cruise)
	if not _spray.setup(harrier,q) or not _cruise.setup(halcyon,q):return false
	ready_for_flight=true
	quality(game)
	return true


func quality(game:Node) -> void:
	if not ready_for_flight:return
	var q:int=game.quality
	var weather:Lighting=game.valley.lighting
	var renderer:=RenderingServer.get_current_rendering_method()
	var scaling:=_feed.scaling_3d_mode
	if renderer=="forward_plus":use_hdr_2d=_feed.use_hdr_2d
	# Streamline operates on the presenting window. A second DLSS pass
	# on a subviewport could reset Reflex and frame generation each draw.
	if ClassDB.class_has_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS") and scaling==ClassDB.class_get_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS"):
		scaling=Viewport.SCALING_3D_MODE_FSR2
	if renderer=="forward_plus" and scaling_3d_mode!=scaling:
		scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	msaa_3d=_feed.msaa_3d
	if renderer!="gl_compatibility":
		screen_space_aa=_feed.screen_space_aa
		use_debanding=_feed.use_debanding
		texture_mipmap_bias=_feed.texture_mipmap_bias
	if renderer=="forward_plus":
		use_taa=_feed.use_taa
		scaling_3d_mode=scaling
		fsr_sharpness=_feed.fsr_sharpness
	scaling_3d_scale=_feed.scaling_3d_scale
	mesh_lod_threshold=_feed.mesh_lod_threshold
	anisotropic_filtering_level=_feed.anisotropic_filtering_level
	_sun.shadow_enabled=weather.sun.shadow_enabled
	_sun.shadow_contact_shadows_allow=weather.sun.shadow_contact_shadows_allow and _sun.shadow_enabled and renderer=="forward_plus"
	_sun.shadow_contact_shadows_blur=weather.sun.shadow_contact_shadows_blur
	_sun.light_angular_distance=weather.sun.light_angular_distance
	_sun.shadow_blur=weather.sun.shadow_blur
	_sun.shadow_bias=weather.sun.shadow_bias
	_sun.shadow_normal_bias=weather.sun.shadow_normal_bias
	_sun.directional_shadow_mode=weather.sun.directional_shadow_mode
	Optics.copy_lens(weather.env,_env)
	limb.set_detail(q)
	link.set_quality(q)
	_spray.set_detail(q)
	_cruise.set_detail(q)


func _exit_tree() -> void:
	if _loader and _loader.is_started():_loader.wait_to_finish()
	_loader=null


func _camera(shot:String,pose:Transform3D,angle:float,clip:=.05,framed:=false) -> void:
	eye.transform=pose
	eye.near=clip
	if not framed and _aspect<16./9.:
		angle=rad_to_deg(2.*atan(tan(deg_to_rad(angle)*.5)*16./(9.*maxf(_aspect,.75))))
	eye.fov=angle
	if shot!=_shot:
		eye.reset_physics_interpolation()
		_shot=shot


func _portrait(key:String,p:Vector3,target:Vector3,fov:float,roll:=0.) -> void:
	var basis:=Basis.looking_at(target-p)*Basis(Vector3.BACK,deg_to_rad(roll))
	_camera(key,Transform3D(basis,p),fov)


func _port(key:String) -> void:
	_camera(key,link.view(key),link.field_of_view(key,_aspect),link.camera_mounts[key].near_m,true)


func _onboard(key:String) -> void:
	_camera(key,halcyon.view(key),halcyon.camera_mounts[key].vertical_fov_deg,halcyon.camera_mounts[key].near_m)


func _background(t:float) -> void:
	var dt:=t-INSERT
	var altitude:=19800.+dt*376.
	var downrange:=33940.+dt*768.
	if t>=APPROACH:
		altitude=98000.
		# One orbit later, approach over the sun-facing rim of the region.
		downrange=115000.+(t-APPROACH)*1634.
	var frame:=Orbit._advance(_origin,_origin.length())*Orbit._advance(_heading,downrange)
	var light:=frame.transposed()*_day
	limb.stage(altitude,downrange,_heading,light,_origin)
	_sun.look_at(-light)
	# Transport Earth, Sun and stars as one inertial dome. Rotating the
	# environment keeps the sky radiance map valid for the entire shot.
	_env.sky_rotation=frame.transposed().get_euler()


func _ascent(t:float) -> void:
	var p:=(t-INSERT)/(APPROACH-INSERT)
	var heading:=Vector3(_heading.x,0.,_heading.y)
	var side:=heading.cross(Vector3.UP)
	# The range camera ends at T+00:12 and orbital footage starts near
	# T+02:11. Call out the edit before reverting to the normal stage name.
	leg="ASCENT   /   2 MIN LATER" if t<INSERT+2.75 else "ASCENT"
	display="%.1f km    /    Pitch programme"%(limb.altitude*.001)
	halcyon.hide()
	harrier.basis=Basis(side,-(heading.cross(side)), -heading).orthonormalized()
	harrier.rotate_object_local(Vector3.RIGHT,deg_to_rad(-61.-p*7.2))
	harrier.position=Vector3.ZERO
	harrier.command(0.,1.,0.,.93)
	link.sample(0.,0.,0.,t)
	_spray.sample(t,.93)
	_cruise.sample(t)
	var position:=side*(35.+p*11.)-heading*(17.-22.*p)+Vector3.UP*(15.-p*14.)
	_portrait("ascent",position,Vector3.ZERO,36.,lerpf(-7.,2.,p))


func _formation(t:float) -> void:
	halcyon.show()
	var closing:=maxf(0.,CONTACT-t)
	var free:=maxf(0.,t-RELEASE)
	# Approach slows to 10 cm/s at the capture plane. Spring separation
	# gives way to a short axial pulse. The cruise burn starts well clear.
	gap=.10*closing+.0038*pow(closing,3.)+.15*free+.23*free*minf(free,7.)
	var burn:=maxf(0.,t-BURN)
	drive=smoothstep(BURN,BURN+.76,t)
	halcyon.position=Vector3.FORWARD*(.43*burn*burn)
	harrier.transform=Transform3D(Basis.IDENTITY,Vector3(0.,-14.60-gap,0.))
	var lock:=smoothstep(54.34,56.25,t)-smoothstep(71.24,72.38,t)
	var travel:=smoothstep(56.40,LOCK,t)-smoothstep(70.03,71.08,t)
	var extend:=1.-smoothstep(73.26,74.85,t)
	var puff:=smoothstep(73.21,73.43,t)-smoothstep(73.81,74.12,t)
	oxygen=24.*smoothstep(59.35,68.25,t)
	hydrogen=24.*smoothstep(60.45,69.61,t)
	harrier.command(0.,0.,extend,0.)
	halcyon.command(0.,0.,lock,drive)
	link.sample(travel,oxygen,hydrogen,t)
	_cruise.sample(t,drive)
	_spray.sample(t,0.,Vector4.ONE*puff*.78)


func sample(t:float) -> void:
	_background(t)
	if t<APPROACH:
		_ascent(t)
		return
	_formation(t)
	leg="RENDEZVOUS   /   NEXT ORBIT" if t<APPROACH+3. else "RENDEZVOUS"
	display="98 km    /    %.2f m to contact"%gap
	if t<44.8:
		var a:=(t-40.)*.21
		_portrait("meet",Vector3(81.-a*11.,48.-a*16.,-60.),Vector3(0.,-2.1,3.),46.,-10.+a*4.)
	elif t<48.3:
		_onboard("window")
	elif t<51.25:
		_onboard("boom")
	elif t<54.32:
		if link.contact:display="Soft capture"
		_port("approach")
	elif t<56.47:
		leg="PORT  01"
		display="Latches closing" if not link.latched else "Locked"
		_portrait("clasp",Vector3(2.52,-.972,-4.96),Vector3(0.,-.113,0.),42.)
	elif t<71.22:
		leg="PORT  01"
		display="Seating couplings"
		if link.engaged:
			leg="TRANSFER"
			display="LOX  %02d / 24       LH₂  %02d / 24"%[floori(oxygen),floori(hydrogen)]
		elif t>70.:display="Feed lines closed"
		if t<60.4:_port("ports")
		elif t<63.96:
			_portrait("tanks",Vector3(1.37,-8.05,-6.53),Vector3(0.,-8.48,-2.271),41.)
		elif t<66.28:_port("oxygen")
		elif t<68.3:_port("hydrogen")
		else:_port("ports")
	elif t<77.2:
		leg="RELEASE"
		display="Port clear    /    %.2f m"%gap if t>RELEASE else "Releasing Harrier"
		_portrait("free",Vector3(19.+(t-71.)*2.,-3.,-20.),Vector3(0.,-3.21,0.),42.,-9.)
	else:
		leg="HALCYON"
		display="Departure burn" if t>=BURN else "Final checks"
		if t<81.2:
			_portrait("drift",Vector3(59.,35.,-41.+(t-77.)*4.),Vector3(0.,.3,0.),48.,-13.)
		elif t<87.3:
			var age:=t-81.
			_portrait("thrust",Vector3(29.+age*3.,15.+age,61.+age*2.),
				halcyon.position+Vector3(0.,3.8,32.),49.,4.)
		else:
			var age:=t-87.
			_portrait("outbound",Vector3(42.-age*3.,33.-age,91.),
				halcyon.position+Vector3(0.,-4.,-11.),50.-age,13.-age)

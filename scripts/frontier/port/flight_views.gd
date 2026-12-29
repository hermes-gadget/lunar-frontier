extends RefCounted
## The cameras share one flight clock. A cut never replays a command, cue or
## docking sample. Only the cabin needs an extra view of the surface world.
const Space:=preload("res://scripts/world/rendezvous.gd")
const Optics:=preload("res://scripts/world/field_optics.gd")
const Downlink:=preload("res://scripts/frontier/port/downlink.gd")
const Pass:=preload("res://scripts/frontier/port/settlement_pass.gd")
const Scope:=preload("res://scripts/frontier/port/flight_scope.gd")
enum { DIRECTOR, GROUND, CONTROL, ORBITAL }
const NAMES:=["Director","Ground","Control room","Orbital"]
const D:=preload("res://scripts/frontier/ui/draft.gd")
var mode:=DIRECTOR
var home:=Vector3.ZERO
var settlement:=Pass.new()
var _readout:=Downlink.new()
var _flight:Node3D
var _w:Node
var _site:Node3D
var _replay:=false
var _room:Transform3D
var _room_available:=false
var _gallery:=0
var _scope:Scope
var _last_mode:=-1
var _last_cut:=""
var _key:=""
var _pose:Transform3D
var _angle:=40.
var _near:=.085
var _relay:SubViewport
var _relay_eye:Camera3D
var _relay_cut:=""
var _coverage:Environment
var _covered:=false
var _tripod:Vector3
var _range_eye:Vector3
var _roofs:Array[AABB]=[]


func setup(flight:Node3D,requested:int,replay:bool)->void:
	_flight=flight
	_w=flight.w
	_site=flight.site
	_replay=replay
	# Hold shadow detail in the deep craters. This lens shares the live
	# sky and grade, without changing the settlement's sun or exposure.
	_coverage=_w.lighting.env.duplicate()
	_coverage.ambient_light_energy=1.02
	_coverage.ambient_light_color=Color(.52,.57,.68)
	_w.camera.environment=_coverage
	var hub:int=_w.works.nearest("hearth",_site.global_position)
	home=_w.works.sites[hub].pos if hub else _site.global_position
	# A subterranean Hearth can be well below the local skyline. Keep the
	# exterior shot over the operating port in that case.
	if home.y+5.<_w.geo.height(home.x,home.z):
		home=_site.global_position
		hub=0
	if _w.works.has_method("box"):
		for p:Dictionary in _w.works.sites.values():
			if p.pos.distance_squared_to(_site.global_position)>200.*200. and p.pos.distance_squared_to(home)>100.*100.:continue
			var bounds:AABB=_w.works.box(p)
			if bounds.end.y>minf(home.y,_site.global_position.y)+2.:_roofs.append(bounds)
	settlement.setup(_w,_site.global_position,home,hub,_roofs)
	_readout.setup(_flight,replay,home,settlement.name)
	var sun:Vector3=_site.global_basis.inverse()*_w.lighting.direction
	var tripod:=Vector3(11.8 if sun.x>0. else -11.8,2.18,12.1 if sun.z>=0. else -12.1)
	# The power mast at local (10.8, -10.8) would bisect the tanker here.
	if tripod.x>0. and tripod.z<0.:tripod.x=9.2
	_tripod=_site.to_global(tripod)
	_range_eye=exterior(_site.global_position+Vector3(24.,5.75,56.5))
	_find_room()
	if requested>=0 and requested<NAMES.size() and (requested!=CONTROL or _room_available):
		mode=requested


func refresh_graphics()->void:
	# A zero cull mask only excludes geometry. The renderer otherwise
	# shades, filters and reflects the hidden sky behind the orbital feed.
	var source:Environment=_w.lighting.env
	Optics.copy_lens(source,_coverage)
	_coverage.background_mode=Environment.BG_COLOR if _covered else source.background_mode
	_coverage.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED if _covered else source.ambient_light_source
	_coverage.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED if _covered else source.reflected_light_source
	if _covered:
		_coverage.glow_enabled=false
		_coverage.ssao_enabled=false
		_coverage.ssil_enabled=false
		_coverage.ssr_enabled=false


func _find_room()->void:
	# A watch desk built by the player takes precedence over the standalone
	# tracking gallery. Both use their real orientation, including a window
	# facing away from the pad. The instrument feed stays visible either way.
	var desk:int=_w.works.nearest("control",_w.actor.global_position)
	if not desk or _w.works.sites[desk].pos.distance_to(_w.actor.global_position)>7.:
		desk=_w.works.nearest("control",_site.global_position)
	if desk:
		var room:Dictionary=_w.works.sites[desk]
		if room.pos.distance_to(_site.global_position)<=_w.port.RANGE or room.pos.distance_to(_w.actor.global_position)<=7.:
			var frame:=Transform3D(Basis(Vector3.UP,room.yaw*PI*.5),room.pos)
			_room=_look(frame*Vector3(1.21,1.66,.91),frame*Vector3(-.32,1.74,-2.83))
			_room_available=true
			return
	var nearest:=INF
	for p:Dictionary in _w.port.stations.values():
		if p.kind!="telemetry":continue
		var distance:float=p.pos.distance_to(_site.global_position)
		if not _w.works.power(p.id):distance+=_w.port.RANGE
		if distance>=nearest:continue
		nearest=distance
		var gallery:Node3D=_w.port.rigs[p.id]
		# Keep a forward-facing pad clear of the central optic and mullions.
		var pad:=gallery.to_local(_site.global_position)
		var eye:=Vector3(-1.08,2.19,1.13)
		var pan:=.46
		if pad.z>12. and absf(pad.x)<pad.z*.72:
			var crossing:=(4.64-eye.z)/(pad.z-eye.z)
			eye.x=clampf((-1.08-pad.x*crossing)/(1.-crossing),-3.4,3.4)
			pan=atan2(pad.x-eye.x,pad.z-eye.z)+.43
		var ray:=Vector3(sin(pan),-.026,cos(pan))
		_room=_look(gallery.to_global(eye),gallery.to_global(eye+ray))
		_gallery=p.id
		_room_available=true


func cycle()->int:
	mode=(mode+1)%NAMES.size()
	# A replay can outlive a demolished tracking station.
	if mode==CONTROL and not _room_available:mode=ORBITAL
	return mode


func suspend()->void:
	if _relay:_relay.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if _scope:_scope.hide()


func sky_origin()->Vector3:
	if mode==GROUND:return _range_eye
	if _key in ["colony","hearth"]:return _pose.origin
	return _room.origin if mode==CONTROL else _site.global_position


static func _look(eye:Vector3,target:Vector3)->Transform3D:
	return Transform3D(Basis.looking_at(target-eye),eye)


func exterior(eye:Vector3)->Vector3:
	# Lift smoothly over neighbouring buildings as a dolly approaches a roof.
	# The loading cameras and observer's seat intentionally remain indoors.
	eye.y=maxf(eye.y,_w.geo.height(eye.x,eye.z)+2.)
	var floor_y:=eye.y
	for box:AABB in _roofs:
		if box.end.y+.9<=eye.y:continue
		var dx:=maxf(box.position.x-eye.x,eye.x-box.end.x)
		var dz:=maxf(box.position.z-eye.z,eye.z-box.end.z)
		var gap:=maxf(dx,dz)
		if gap<4.:eye.y=maxf(eye.y,lerpf(box.end.y+.9,floor_y,smoothstep(.2,4.,gap)))
	return eye


func direct(key:String,pose:Transform3D,angle:float,near:=.085)->void:
	_key=key
	_pose=pose
	_angle=angle
	_near=near


func _take(key:String,pose:Transform3D,angle:float,near:=.085)->void:
	var camera:Camera3D=_w.camera
	camera.global_transform=pose
	camera.near=near
	camera.fov=angle
	if _last_cut!=key or _last_mode!=mode:camera.reset_physics_interpolation()
	_last_cut=key


func _surface_feed()->void:
	if not _relay:
		_relay=SubViewport.new()
		_relay.name="SurfaceRelay"
		_relay.gui_disable_input=true
		_relay_eye=Camera3D.new()
		_relay_eye.environment=_coverage
		_relay_eye.cull_mask=_flight.saved.mask
		_relay.add_child(_relay_eye)
		_flight.add_child(_relay)
		_relay_eye.current=true
	# A modest monitor resolution even on an ultrawide display. The scene,
	# lights and shadows are shared with the real settlement.
	var size:=_flight.get_viewport().get_visible_rect().size.max(Vector2(8,8))
	var pixels:=Vector2i((size*minf(480./size.y,960./size.x)).round())
	if _relay.size!=pixels:_relay.size=pixels
	_relay.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_relay_eye.global_transform=_pose
	_relay_eye.fov=_angle
	_relay_eye.near=_near
	_relay_eye.far=_w.camera.far
	if _relay_cut!=_key or _last_mode!=mode:_relay_eye.reset_physics_interpolation()
	_relay_cut=_key


func _ground(t:float)->void:
	if t<Space.INSERT:
		# Keep the tripod on the apron inside the pad's clear footprint.
		# A variable focal length follows the departing tanker up to the cut.
		var aim:Vector3=_site.tanker.global_position+_site.tanker.global_basis.y*6.9
		var zoom:=rad_to_deg(2.*atan2(11.55,_tripod.distance_to(aim)))
		_take("apron",_look(_tripod,aim),zoom)
	else:
		# Keep the port and the direction of the departure burn in the clear
		# half of the frame while the operator follows the orbital downlink.
		var focus:=_site.global_position
		var rise:=smoothstep(Space.RELEASE,Space.BURN+6.,t)
		var pan:=smoothstep(Space.HOME-2.,Space.HOME+8.,t)
		_take("range",_look(_range_eye,focus+Vector3(-19.+pan*17.,6.+rise*3.3,1.)),41.)


func _orbital(t:float)->void:
	if t<Space.INSERT:
		# Look down over the real apron until the range hands over to orbit.
		var sweep:=smoothstep(0.,Space.INSERT,t)
		var centre:Vector3=_site.tanker.global_position+Vector3.UP*4.8
		var eye:=centre+_site.global_basis*Vector3(_flight._side*(39.-sweep*26.),58.+sweep*16.,34.+sweep*9.)
		_take("overhead",_look(eye,centre),32.)


func _expose_surface(t:float,insert:bool)->void:
	# The full-screen orbital viewport covers the whole 3D scene. Keep
	# streaming the survey and advancing the shift, but skip the hidden
	# draw until the four-second run-in to the first surface cut.
	var camera:Camera3D=_w.camera
	var mask:int=_flight.saved.mask
	if insert and mode in [DIRECTOR,ORBITAL] and t<Space.HOME-4.:
		# An adapting lens still needs the underlying scene for metering.
		var optics:CameraAttributes=camera.attributes
		if not optics:optics=camera.get_world_3d().camera_attributes
		if not optics or not optics.auto_exposure_enabled:mask=0
	if camera.cull_mask!=mask:camera.cull_mask=mask
	if (mask==0)!=_covered:
		_covered=mask==0
		refresh_graphics()
	if _coverage.tonemap_exposure!=_w.lighting.env.tonemap_exposure:
		_coverage.tonemap_exposure=_w.lighting.env.tonemap_exposure


func present(t:float,insert:bool)->void:
	_expose_surface(t,insert)
	if _relay and (mode!=CONTROL or insert):
		_relay.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if mode==CONTROL and _gallery and not _scope:
		_scope=Scope.new()
		_flight.add_child(_scope)
		_scope.mount(_w.port.rigs[_gallery])
	if _scope:
		_scope.visible=mode==CONTROL and _w.works.power(_gallery)
		if _scope.visible:_scope.sample(_flight,t)
	match mode:
		GROUND:_ground(t)
		CONTROL:
			if not insert:_surface_feed()
			_take("desk",_room,68.,.04)
		ORBITAL:
			if _key=="colony":_take(_key,_pose,_angle,_near)
			_orbital(t)
		_:
			if not insert or _key=="colony":_take(_key,_pose,_angle,_near)
	if insert and _last_mode!=mode:_flight.orbit.eye.reset_physics_interpolation()
	_last_mode=mode


func _monitor(canvas:Control,source:Texture2D,insert:bool,t:float)->void:
	var span:Vector2=canvas.span
	var ratio:=.43 if _last_mode==CONTROL else .37
	var rect:=Rect2(Vector2(clampf(span.x*.024,33.,63.)+5.,144.),span*ratio)
	var frame:=rect.grow_individual(5.,48.,5.,5.)
	canvas.draw_rect(frame,Downlink.INK)
	canvas.draw_texture_rect(source,rect,false)
	var label:="Range camera" if t<Space.INSERT else "Orbital link" if insert else "Surface link"
	var tint:=Downlink.COPPER if _replay else D.MINT
	canvas.draw_circle(frame.position+Vector2(23.,24.),5.,tint)
	canvas.copy(frame.position+Vector2(41.,24.),label,25,D.LIGHT,D.TITLE)
	canvas.copy(Vector2(frame.end.x-16.,frame.position.y+24.),"Replay" if _replay else "Live",22,tint,canvas.strong,1.)


func draw(canvas:Control,leg:String,detail:String,t:float,insert:bool)->void:
	var span:Vector2=canvas.span
	# A key press can arrive between physics and drawing. Display the last
	# composed frame until both the new camera and its texture are ready.
	if insert and _last_mode in [DIRECTOR,ORBITAL]:
		canvas.draw_texture_rect(_flight.orbit.get_texture(),Rect2(Vector2.ZERO,span),false)
	elif _last_mode==CONTROL or (insert and _last_mode==GROUND):
		_monitor(canvas,_flight.orbit.get_texture() if insert else _relay.get_texture(),insert,t)
	_readout.draw(canvas,_flight,NAMES[_last_mode],leg,detail,t,insert)

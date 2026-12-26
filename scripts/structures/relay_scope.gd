extends SubViewport
## Isolated, optically tracked view of the transmitting platform. The
## distant object is rendered in metres in a frame aligned with the
## observer, avoiding loss of precision at orbital distances.
const Meridian:=preload("res://scripts/sim/meridian.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const SOURCE:="res://assets/meridian/relay.glb"
var platform:Node3D
var truss:Array[Node3D]=[]
var gimbal:Node3D
var source:DirectionalLight3D
var visible_link:=false
var ready_frame:=false


func initialise() -> void:
	name="MeridianOptics"
	own_world_3d=true
	size=Vector2i(1024,384)
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	msaa_3d=Viewport.MSAA_4X
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("03080c")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("b6d0e8")
	environment.ambient_light_energy=.48
	environment.tonemap_exposure=1.26
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	var camera:=Camera3D.new()
	camera.environment=environment
	camera.fov=9.9
	camera.near=70.
	camera.far=154.
	add_child(camera)
	camera.position=Vector3(0.,0.,-110.)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	platform=load(SOURCE).instantiate()
	add_child(platform)
	for joint in ["PortWing","StarboardWing"]:
		truss.append(platform.find_child(joint,true,false))
	gimbal=platform.find_child("Steering",true,false)
	source=DirectionalLight3D.new()
	source.light_color=Color("fff4e6")
	source.light_energy=3.25
	source.shadow_enabled=true
	source.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	source.directional_shadow_max_distance=146.
	add_child(source)


func standby() -> void:
	visible_link=false
	render_target_update_mode=SubViewport.UPDATE_DISABLED


func track(site:Vector3,now:float) -> void:
	# The image stabiliser keeps the long axis level in the tracking view.
	# Use the projected velocity for a stable vertical at local culmination.
	var ray:=Meridian.from_head(site,now).normalized()
	var up:=Meridian.position(now+.1)-Meridian.position(now-.1)
	var observer:=Basis.looking_at(-ray,up.normalized()).inverse()
	var nadir:=observer*(-Meridian.position(now)-Vector3.UP*Meridian.RADIUS).normalized()
	var point:=Vector3.FORWARD.slerp(nadir,.31)
	platform.basis=Basis.looking_at(point,Vector3.UP)
	var to_site:=platform.basis.inverse()*Vector3.FORWARD
	gimbal.basis=Basis.looking_at(to_site,Vector3.UP)
	var light:=observer*Grid.sun(now)
	source.basis=Basis.looking_at(-light,Vector3.RIGHT if absf(light.y)>.97 else Vector3.UP)
	var local:=platform.basis.inverse()*light
	if local.y*local.y+local.z*local.z>.0001:
		for hinge:Node3D in truss:hinge.rotation.x=atan2(local.y,-local.z)
	if not visible_link:
		visible_link=true
		ready_frame=false
		if not RenderingServer.frame_post_draw.is_connected(_rendered):
			RenderingServer.frame_post_draw.connect(_rendered,CONNECT_ONE_SHOT)
		render_target_update_mode=SubViewport.UPDATE_ONCE


func _rendered() -> void:
	ready_frame=true
	if visible_link:render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE

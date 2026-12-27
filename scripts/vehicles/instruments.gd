extends Node3D
## Kestrel cockpit retrofit. One clocked aft view serves the physical screen
## and an optional HUD inset. The pilot/controller supplies normalized demand.
const Kestrel := preload("res://scripts/vehicles/kestrel.gd")
const FONT := preload("res://assets/identity/transit.ttf")
const Plot:=preload("res://scripts/vehicles/route_display.gd")
const DISPLAY_MASK := 1 << 18
const HANDS_MASK := 1 << 19
const FEED_WIDTH := [288, 384, 512, 704]
const FEED_HZ := [10, 15, 24, 30]
const READOUT := Color("affaff")
const REVERSE := Color("ffac48")
const BACKING := Color("071620")
const LIGHT := Color("edf9ff")
const GEAR := {"P":"PARK", "N":"NEUTRAL", "D":"DRIVE", "R":"REVERSE"}
const LENS := Vector3(0.0, 1.165, 2.723)
const BUMPER := 2.798 # Extreme aft face of the clevis, beyond the tow pin.
const HALF_BEAM := 1.78
const LOOKBACK := 8.0
const LENS_FOV := 73.0

var rear_active := false
var gear_code := "P"
var _kmh := false
var clearance_m := -1.0

var _vehicle: Kestrel
var _tail:RigidBody3D
var lens_position:=LENS
var _bumper:=BUMPER
var _quality := 2
var _render := false
var _pilot: Node3D
var _screen: MeshInstance3D
var console:Plot
var _plot_face:MeshInstance3D
var _badge: MeshInstance3D
var _gear: Label3D
var _legend: Label3D
var _speed: Label3D
var _stock_speed: Label3D
var _stock_visible := true
var _inset: TextureRect
var _restore := {}
var _feed: SubViewport
var _eye: Camera3D
var _guides: Node2D
var _lens_pose := Transform3D.IDENTITY
var _curvature := 0.0
var _phase := 1.0
var _probe_wait := 0.0
var _probe: PhysicsShapeQueryParameters3D
var _camera_body: Node3D
var _lamp: SpotLight3D
var _lamp_mount:=Transform3D.IDENTITY


func setup(rover: Kestrel, quality := 2, road_units := false) -> bool:
	if _vehicle:
		_detach()
	if not is_inside_tree() or not is_instance_valid(rover) or not rover.is_inside_tree() or not rover.art:
		return false
	var panel := rover.art.model.find_child("PilotDisplay", true, false) as Node3D
	var aft := rover.art.model.find_child("PassengerDisplay", true, false) as Node3D
	if not panel or not aft or not rover.art.speed:
		return false
	_vehicle = rover
	_kmh = road_units
	_render = DisplayServer.get_name() != "headless"
	set_physics_process(false)
	set_detail(quality)
	if _render:
		_mount(panel, aft)
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.collision_mask = Kestrel.ROAD_LAYER
		_probe.exclude = [rover.get_rid()]
		var bar := BoxShape3D.new()
		bar.size = Vector3(HALF_BEAM * 2.0, 1.09, BUMPER - 2.47)
		_probe.shape = bar
	rover.tree_exiting.connect(_detach, CONNECT_ONE_SHOT)
	sample(0., false, 0.)
	return true


func set_detail(quality: int) -> void:
	var next := clampi(quality, 0, 3)
	var w: int = FEED_WIDTH[next]
	var size := Vector2i(w, w >> 1)
	if _quality == next and (not _feed or _feed.size == size):
		return
	_quality = next
	if console:console.detail(_quality)
	if _feed:
		_feed.size = size
		_eye.far = [51., 71., 105., 135.][_quality]
		_feed.mesh_lod_threshold = [3.25, 2.5, 2.0, 1.5][_quality]
		_phase = 1.


func bind_navigation(survey:Plot.Chart) -> void:
	if not _render or console:return
	var plot:=Plot.new()
	plot.build(survey,_quality)
	mount_plot(plot)


func mount_plot(plot:Plot) -> void:
	assert(_render and not console)
	console=plot
	add_child(console)
	_plot_face=_panel(_screen.get_parent(),"TraverseChart",Vector2(.488,.244),_screen.position,Color.WHITE)
	var glass:=_plot_face.material_override as StandardMaterial3D
	glass.albedo_texture=console.get_texture()
	_plot_face.hide()


func speed_in_view(camera: Camera3D, margin := 10.) -> bool:
	# A cropped or tiny pilot display needs the visor repeater. Test the
	# actual digits and unit mark, including changes in seat pose and FOV.
	if not _pilot or not _pilot.is_visible_in_tree():
		return false
	var rect := camera.get_viewport().get_visible_rect().grow(-margin)
	var pose := _pilot.global_transform
	var at := pose.origin
	if camera.is_position_behind(at):
		return false
	for point: Vector3 in [Vector3(-.086, .04, .003), Vector3(.19, .04, .003),
			Vector3(-.086, -.04, .003), Vector3(.19, -.04, .003)]:
		if not rect.has_point(camera.unproject_position(pose * point)):
			return false
	return camera.unproject_position(at).distance_to(camera.unproject_position(at + pose.basis.y * .05)) >= 16.


func bind_inset(rect: TextureRect) -> void:
	## A caller-owned, non-interactive 2:1 TextureRect. Pass null to unbind.
	if is_instance_valid(_inset):
		for key: String in _restore:
			_inset.set(key, _restore[key])
	_inset = null
	_restore.clear()
	if not is_instance_valid(rect) or not _render:
		return
	_inset = rect
	for key in ["texture", "flip_h", "flip_v", "visible", "expand_mode", "stretch_mode", "mouse_filter"]:
		_restore[key] = rect.get(key)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.flip_h = true
	rect.flip_v = false
	rect.texture = _feed.get_texture() if _feed else null
	rect.visible = rear_active


static func transmission(parked: bool, velocity: float, request: float) -> String:
	# Counter-throttle slows the moving chassis before the other direction engages.
	if parked:
		return "P"
	if absf(velocity) >= .05:
		return "R" if velocity < 0. else "D"
	if absf(request) > .06:
		return "R" if request < 0. else "D"
	return "N"


static func signed_speed(velocity: float) -> String:
	if absf(velocity) < .05:
		return "0.0"
	return ("-" if velocity < 0. else "+") + "%.1f" % absf(velocity)


func set_rear_mount(body:RigidBody3D,lens:=LENS,bumper:=BUMPER)->void:
	_tail=body
	lens_position=lens
	_bumper=bumper
	_phase=1.
	_probe_wait=0.
	clearance_m=-1.


func rear_image()->Texture2D:
	return _feed.get_texture() if rear_active and _feed else null


static func near_camera() -> Transform3D:
	# Mount just above the LIFT stencil. Down 34 degrees for hitch manoeuvres.
	return Transform3D(Basis.looking_at(Vector3(0., -.675, 1.)), LENS)


static func far_camera() -> Transform3D:
	# The same nodal point pans up for faster reversing and a manual look back.
	return Transform3D(Basis.looking_at(Vector3(0., -.249, 1.)), LENS)


func sample(delta: float, cockpit_active: bool, drive_request: float, rear_held := false) -> void:
	if not is_instance_valid(_vehicle):
		return
	var velocity := _vehicle.forward_mps
	# Suspension settling under the obstacle brake is not a gear change.
	# Otherwise the dashboard swaps to the rear camera during a forward stop.
	if _vehicle.obstacle_stop and absf(velocity)<.2:velocity=0.
	gear_code = transmission(_vehicle.parked, velocity, drive_request)
	if not _render:
		return
	_dial(velocity)
	var wanted := cockpit_active and (gear_code == "R" or rear_held)
	if wanted != rear_active:
		_switch(wanted)
	if _tail and rear_active:
		_lamp.global_transform=_tail.global_transform.translated_local(lens_position)*_lamp_mount
	if console:
		var live:=cockpit_active and not rear_active
		_plot_face.visible=live or (_plot_face.visible and not rear_active and console.in_cabin())
		console.sample(delta,live)
	if not rear_active or not _due(delta):
		return
	var far_weight := 1. if rear_held and gear_code != "R" else smoothstep(.45, 3.35, absf(velocity))
	_lens_pose = near_camera().interpolate_with(far_camera(), far_weight)
	_lens_pose.origin=lens_position
	_curvature = steering_curvature(_vehicle.wheel_yaw)
	if _tail:
		# A passive trailer can continue turning after the driver centres
		# the wheel. Project its own axle tangent onto the camera guides.
		var travel:=_tail.linear_velocity.dot(_tail.global_basis.z)
		_curvature=clampf(_tail.angular_velocity.dot(_tail.global_basis.y)/travel,-.25,.25) if absf(travel)>.12 else 0.
	_eye.global_transform = (_tail.global_transform if _tail else _vehicle.global_transform) * _lens_pose
	_guides.queue_redraw()
	_feed.render_target_update_mode = SubViewport.UPDATE_ONCE


func _due(delta: float) -> bool:
	# Immediate first image, then a bounded clock. Long frames collapse to
	# one update without accumulating a queue of stale images.
	if _phase >= 1.:
		_phase = 0.
		return true
	_phase += maxf(delta, 0.) * FEED_HZ[_quality]
	if _phase < 1. - 1e-7:
		return false
	_phase = maxf(0., _phase - floorf(_phase + 1e-7))
	return true


func _switch(enabled: bool) -> void:
	if enabled and not _feed:
		_make_feed()
	rear_active = enabled
	_screen.visible = enabled
	_lamp.visible = enabled
	if not enabled:_lamp.transform=_lamp_mount
	if is_instance_valid(_inset):
		_inset.visible = enabled
	_phase = 1.
	_probe_wait = 0.
	clearance_m = -1.
	set_physics_process(enabled)
	if not enabled and _feed:
		_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _physics_process(delta: float) -> void:
	if not rear_active:
		return
	_probe_wait -= delta
	if _probe_wait > 0.:
		return
	_probe_wait = 1. / minf(15., FEED_HZ[_quality])
	clearance_m = _rear_gap()


func _rear_gap() -> float:
	# Sweep one continuous cross-section, so small poles between tyres register.
	# Casts ignore initial penetrations, which the initial intersection catches.
	var pose := _tail.global_transform if _tail else _vehicle.global_transform
	var space := _vehicle.get_world_3d().direct_space_state
	_probe.motion = Vector3.ZERO
	_probe.transform = pose.translated_local(Vector3(0., .945, _bumper-(BUMPER-2.47)*.5))
	if not space.intersect_shape(_probe, 1).is_empty():
		return 0.
	_probe.motion = pose.basis.z * LOOKBACK
	var fractions := space.cast_motion(_probe)
	if fractions.size() != 2 or fractions[0] >= 1.:
		return -1.
	return LOOKBACK * fractions[0]


func _exit_tree() -> void:
	_detach()


func _detach() -> void:
	bind_inset(null)
	if is_instance_valid(_vehicle) and _vehicle.tree_exiting.is_connected(_detach):
		_vehicle.tree_exiting.disconnect(_detach)
	if is_instance_valid(_stock_speed):
		_stock_speed.visible = _stock_visible
	if is_instance_valid(_feed):
		_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# The two panels and barrel live on anchors outside this node's subtree.
	for part in [_pilot, _screen, _camera_body, _feed, _plot_face, console]:
		if is_instance_valid(part):
			part.free()
	_vehicle = null
	set_rear_mount(null)
	_pilot = null
	_screen = null
	_plot_face=null
	console=null
	_stock_speed = null
	_camera_body = null
	_feed = null
	_probe = null
	_render = false
	rear_active = false
	gear_code = "P"
	clearance_m = -1.
	set_physics_process(false)


func _panel(host: Node3D, id: String, size: Vector2, at: Vector3, color: Color) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.name = id
	var sheet := QuadMesh.new()
	sheet.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.material_override = material
	surface.mesh = sheet
	surface.position = at
	surface.layers = DISPLAY_MASK
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(surface)
	return surface


func _type(id: String, at: Vector3, height: float, color: Color) -> Label3D:
	var type := Label3D.new()
	type.name = id
	type.font = FONT
	type.font_size = 94
	type.pixel_size = height / 94.
	type.outline_size = 0
	type.double_sided = false
	type.position = at
	type.layers = DISPLAY_MASK
	type.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	type.modulate = color
	_pilot.add_child(type)
	return type


func _mount(panel: Node3D, aft: Node3D) -> void:
	_stock_speed = _vehicle.art.speed
	_stock_visible = _stock_speed.visible
	_stock_speed.hide()
	_pilot = Node3D.new()
	_pilot.name = "Traction"
	panel.add_child(_pilot)
	# The mounted instrument replaces the fixed direction and chevron.
	# Cover the etched m/s mark only on cabs with a km/h speedometer.
	_panel(_pilot, "Mode", Vector2(.143, .034), Vector3(.157, .099, .001), BACKING)
	_badge = _panel(_pilot, "Badge", Vector2(.092, .094), Vector3(-.142, 0., .001), READOUT)
	_gear = _type("Gear", Vector3(-.142, 0., .002), .093, BACKING)
	_legend = _type("Direction", Vector3(.157, .099, .002), .031, READOUT)
	_speed = _type("Velocity", Vector3(0., 0., .003), .075, LIGHT)
	if _kmh:
		_panel(_pilot, "Scale", Vector2(.111, .061), Vector3(.143, 0., .001), BACKING)
		var units := _type("Units", Vector3(.143, 0., .002), .037, READOUT)
		units.text = "KM/H"
	_screen = _panel(aft, "AftOptics", Vector2(.488, .244), Vector3(0., 0., .001), Color.WHITE)
	_screen.hide()
	_rear_lens()


func _dial(velocity: float) -> void:
	var text:String="LOW" if _vehicle.low_range and gear_code!="P" else GEAR[gear_code]
	if _gear.text != gear_code or _legend.text != text:
		_gear.text = gear_code
		_legend.text = text
		var tint := REVERSE if gear_code == "R" else READOUT
		_legend.modulate = tint
		(_badge.material_override as StandardMaterial3D).albedo_color = tint
	var next := signed_speed(velocity * 3.6 if _kmh and absf(velocity) >= .05 else velocity)
	if _speed.text != next:
		_speed.text = next


func _make_feed() -> void:
	_feed = SubViewport.new()
	_feed.name = "Aft"
	_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_feed.gui_disable_input = true
	_feed.world_3d = _vehicle.get_world_3d()
	_feed.positional_shadow_atlas_size = 0
	add_child(_feed)
	_eye = Camera3D.new()
	_eye.name = "HitchCamera"
	_eye.fov = LENS_FOV
	_eye.near = .04
	_eye.cull_mask &= ~(DISPLAY_MASK | HANDS_MASK)
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_eye.compositor = Compositor.new()
	# Match the world's sky, ambient colour and exposure without incurring
	# the driver's screen-space effects a second time.
	var world_env := _feed.world_3d.environment
	if world_env:
		var env := world_env.duplicate() as Environment
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		env.glow_enabled = false
		env.volumetric_fog_enabled = false
		_eye.environment = env
	_feed.add_child(_eye)
	_eye.current = true
	_guides = Node2D.new()
	_guides.name = "Clearance"
	_guides.draw.connect(_draw_guides)
	_feed.add_child(_guides)
	set_detail(_quality)
	# The unflipped camera has -X on its right when looking aft. Reverse U
	# once at presentation so that the port rear appears on the driver's left.
	var lens := _screen.material_override as StandardMaterial3D
	lens.uv1_scale = Vector3(-1., 1., 1.)
	lens.uv1_offset = Vector3(1., 0., 0.)
	lens.albedo_texture = _feed.get_texture()
	if is_instance_valid(_inset):
		_inset.texture = _feed.get_texture()


static func steering_curvature(yaw: PackedFloat32Array) -> float:
	if yaw.size() < 2:
		return 0.
	# Recover the chassis curvature from the two steered front hubs. Their
	# angles differ substantially near lock due to Ackermann correction.
	var left := tan(yaw[0])
	var right := tan(yaw[1])
	var a := left / (-Kestrel.HALF_BASE - Kestrel.HALF_TRACK * left)
	var b := right / (-Kestrel.HALF_BASE + Kestrel.HALF_TRACK * right)
	return clampf(.5 * (a + b), -Kestrel.MAX_CURVATURE, Kestrel.MAX_CURVATURE)


static func rear_track(travel: float, edge: float, bend: float, bumper:=BUMPER) -> Vector3:
	## Swept rear corners on the tangent plane. This is a steering reference,
	## not terrain prediction. The range above is an independent physical sweep.
	var yaw := travel * bend
	var pivot := Vector3(0., .015, travel)
	if absf(bend) > .0001:
		pivot.x = 2. * sin(.5 * yaw) * sin(.5 * yaw) / bend
		pivot.z = sin(yaw) / bend
	return pivot + Basis(Vector3.UP, yaw) * Vector3(edge * HALF_BEAM, 0., bumper)


static func projected(pose: Transform3D, point: Vector3, span: Vector2) -> Vector2:
	# Mirrored preview coordinates. Keep the sign of the vertical image axis.
	var lens := pose.affine_inverse() * point
	var focal := .5 * span.y / tan(deg_to_rad(LENS_FOV) * .5)
	return .5 * span + Vector2(lens.x, lens.y) * (focal / minf(-.01, lens.z))


func _guide_point(travel: float, edge: float) -> Vector2:
	return projected(_lens_pose, rear_track(travel, edge, _curvature, _bumper), Vector2(_feed.size))


func _stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	_guides.draw_polyline(points, Color(.01, .03, .04, .84), width * 1.82, true)
	_guides.draw_polyline(points, color, width, true)


func _draw_guides() -> void:
	var span := Vector2(_feed.size)
	var pen := maxf(1.8, span.y * .011)
	# Pre-mirror the screen graphics to survive the shared feed's U flip.
	_guides.draw_set_transform(Vector2(span.x, 0.), 0., Vector2(-1., 1.))
	var legs := [.42, 1., 2.5, 5.5]
	for edge in [-1., 1.]:
		for i in 3:
			var tint: Color = [Color("ff6260"), REVERSE, READOUT][i]
			var points := PackedVector2Array()
			for j in 7:
				points.append(_guide_point(lerpf(legs[i], legs[i+1], j / 6.), edge))
			points.append(_guide_point(legs[i+1], .69 * edge))
			_stroke(points, tint, pen)
	# The higher camera setting sees the 2.5 m and 5.5 m marks. The first
	# metre is read separately by the crossbar even below the camera crop.
	var size := roundi(span.y * .112)
	var bar := span.y * .152
	var margin := span.x * .023
	var range_text := "-- M" if clearance_m < 0. else "%.1f M" % clearance_m
	var notice := clearance_m >= 0. and clearance_m < 1.01
	if notice and clearance_m <= .15:
		range_text = "STOP"
	var width := FONT.get_string_size(range_text, HORIZONTAL_ALIGNMENT_LEFT, -1., size).x
	var label := "R2" if _tail else "AFT"
	var lamp := LIGHT if notice else (REVERSE if clearance_m >= 0. and clearance_m <= 2.5 else LIGHT)
	var box := Color(.02, .065, .08, .95)
	_guides.draw_rect(Rect2(0., 0., span.x * .181, bar), box)
	var background := Color(.72, .07, .042) if notice else box
	_guides.draw_rect(Rect2(span.x - width - 2. * margin, 0., width + 2. * margin, bar), background)
	_guides.draw_string(FONT, Vector2(margin, bar * .76), label, HORIZONTAL_ALIGNMENT_LEFT, -1., size, READOUT)
	_guides.draw_string(FONT, Vector2(span.x - width - margin, bar * .76), range_text, HORIZONTAL_ALIGNMENT_LEFT, -1., size, lamp)
	_guides.draw_set_transform(Vector2.ZERO, 0.)


func _rear_lens() -> void:
	# Turned camera barrel, retaining ring and coated glass. One vertex-painted
	# surface registers on the frame immediately above the printed LIFT plate.
	_camera_body = Node3D.new()
	_camera_body.name = "AftPickup"
	_camera_body.position = LENS
	_vehicle.art.model.add_child(_camera_body)
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := Basis(Vector3.RIGHT, deg_to_rad(24.))
	var rings := [
		Vector2(.064, -.148), Vector2(.064, -.074), Vector2(.058, -.069),
		Vector2(.058, -.047), Vector2(.052, -.043), Vector2(.052, -.035),
		Vector2(.046, -.033), Vector2(.046, -.019), Vector2(.041, -.012),
		Vector2(.035, -.012), Vector2(.033, -.017), Vector2(.028, -.018),
		Vector2(.021, -.011), Vector2(.010, -.008), Vector2(0., -.007)]
	var finish := ["26333e", "70808c", "d8cfc0", "bfb9ae", "ec651e", "bf4d12", "242936",
			"414d58", "657583", "171d21", "101820", "153542", "16435c", "2c4e63"]
	for i in finish.size():
		var a: Vector2 = rings[i]
		var b: Vector2 = rings[i+1]
		var shift := b - a
		for j in 24:
			for k in [0, 1, 3, 3, 2, 0]:
				var r := a if k % 2 == 0 else b
				var phi := TAU * (float(j) + floorf(.5 * k)) / 24.
				var radial := Vector3(cos(phi), sin(phi), 0.)
				var normal := (shift.y * radial - Vector3.BACK * shift.x).normalized()
				build.set_color(Color(finish[i]).srgb_to_linear())
				build.set_normal(frame * normal)
				build.add_vertex(frame * (radial * r.x + Vector3.BACK * r.y))
	build.index()
	var barrel := MeshInstance3D.new()
	barrel.name = "Optics"
	barrel.mesh = build.commit()
	barrel.layers = DISPLAY_MASK
	barrel.visibility_range_end = 28.
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var coating := StandardMaterial3D.new()
	coating.vertex_color_use_as_albedo = true
	coating.metallic = .27
	coating.roughness = .32
	barrel.material_override = coating
	_camera_body.add_child(barrel)
	_lamp = SpotLight3D.new()
	_lamp.name = "AftFlood"
	_lamp.position = Vector3(0., -.125, .044)
	_lamp.basis = Basis.looking_at(Vector3(0., -.318, 1.))
	_lamp_mount=_lamp.transform
	_lamp.light_color = Color("e6f6ff")
	_lamp.spot_range = 8.75
	_lamp.spot_angle = 60.
	_lamp.spot_angle_attenuation = 1.8
	_lamp.light_energy = 3.4
	_lamp.light_specular = .16
	_lamp.hide()
	_camera_body.add_child(_lamp)

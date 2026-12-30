extends SceneTree
## Run after importing the two flight models. No campaign save, input or account.
const Orbit := preload("res://scripts/world/orbit.gd")
const Region := preload("res://scripts/world/region.gd")
const Vehicle := preload("res://scripts/vehicles/flight_art.gd")

var checks := 0
var failures := 0
var shell := Orbit.new()
var field := Region.new()


func _initialize() -> void:
	call_deferred("trial")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func geometry() -> void:
	var ring: MeshInstance3D = shell.get_node("LunarLimb")
	check(ring.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No local shadow caster")
	check(ring.ignore_occlusion_culling and ring.custom_aabb.has_point(Vector3.ZERO),"Camera in bounds")
	var material := ring.material_override as ShaderMaterial
	for key: String in Orbit.CHARTS:
		var n: int = Orbit.CHARTS[key]
		var atlas: Texture2D = material.get_shader_parameter(key)
		check(atlas != null and atlas.get_width() == n and atlas.get_height() == n,key+" dimensions")
		if key != "secondaries":
			var altitude: Texture2D = material.get_shader_parameter(key+"_height")
			check(altitude != null and altitude.get_width() == n and altitude.get_height() == n,key+" heights")
	for q in range(-1,5):
		var expected := clampi(q,0,3)
		shell.set_detail(q)
		check(shell.detail == expected,"Detail clamp")
		var dims: Vector2i = Orbit.SAMPLING[expected]
		var mesh := ring.mesh as ArrayMesh
		check(mesh.surface_get_array_len(0) == dims.x*dims.y+1,"One centre and full rings")
		check(mesh.surface_get_array_index_len(0) == 3*dims.x*(2*dims.y-1),"Closed surface")
		check(material.get_shader_parameter("shadow_samples") == Orbit.SHADOW_SAMPLES[expected],"Sun trace budget")
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if not points.is_empty() and not indices.is_empty():
			check(points[0] == Vector3.ZERO and is_equal_approx(points[-1].y,1.),"Nadir and outer radius")
			check(indices[-1] == 1+dims.x*(dims.y-1),"Last wraps to first")
			for ray in [0,dims.x/3,dims.x-1]:
				for row in [0,dims.y/2,dims.y-1]:
					var pt := points[1+ray+row*dims.x]
					check(is_equal_approx(Vector2(pt.x,pt.z).length(),1.),"Unit azimuth")
					check(is_equal_approx(pt.y,float(row+1)/dims.y),"Progress parameter")
		shell.set_detail(q)
		check(ring.mesh == mesh,"Stable quality reuses vertex buffer")


func navigation() -> void:
	var source := field.site("Departure Terrace")
	check(Vector2(source.x,source.z) == Orbit.TERRACE,"Flight pad coordinates")
	for h in [675.,3600.,18500.,110000.]:
		shell.stage(h)
		check(shell.local_point(source).distance_to(Vector3.UP*(source.y-h)) < .018,"Datums share the launch point")
		check(absf(cos(shell.limb_dip())*(h+Orbit.RADIUS)-Orbit.RADIUS)<.0001,"Limb geometry")
		var center := shell.local_point(Vector3.ZERO)
		var sag := Orbit.TERRACE.length_squared()/(2.*Orbit.RADIUS)
		check(absf(center.y+h+sag)<.012,"Spherical drop at the landing bench")
	check(absf(rad_to_deg(shell.limb_dip())-19.871578)<.0001,"110 km reference angle")
	var source_radius := Orbit.RADIUS + source.y
	for direction: Vector2 in [Vector2.UP,Vector2.LEFT,Vector2(.2,.7),Vector2(-.9,.4)]:
		for k in range(-20,21):
			var arc := k*14710.
			shell.stage(110000.,arc,direction,Vector3(-1.,.19,.3))
			var from_dock := shell.local_point(source)
			var displacement := Vector2(from_dock.x,from_dock.z)
			var expected := -direction.normalized() * (source_radius*sin(arc/Orbit.RADIUS))
			check(displacement.distance_to(expected)<.16,"Ground drift follows heading")
			check(absf(from_dock.y-(source_radius*cos(arc/Orbit.RADIUS)-Orbit.RADIUS-110000.))<.05,
					"Height follows great circle")
			check(absf(shell.frame.determinant()-1.)<.00001,"No skew in local frame")
			check(is_equal_approx(shell.sun.length(),1.),"Direction to light is unit length")
	shell.stage(900.,0.,Vector2.ZERO,Vector3.ZERO,Vector2.ZERO)
	check(shell.frame == Basis.IDENTITY and shell.local_point(Vector3.ZERO) == Vector3.DOWN*900.,"No singularity at survey origin")
	check(shell.sun.is_finite() and shell.sun.y>0. and shell.heading == Vector2.UP,"Direction fallbacks")
	var ring := shell.get_node("LunarLimb") as MeshInstance3D
	var material := ring.material_override as ShaderMaterial
	check(not material.get_shader_parameter("live_region"),"Independent distant atlas")
	check(shell.setup(1,field) and shell.get_child_count() == 1,"Can attach the original region")
	check(material.get_shader_parameter("polar") == field.texture(),"Grading follows shared height texture")
	check(material.get_shader_parameter("live_region"),"Live survey enabled")
	check(shell.setup(2) and shell.get_child_count() == 1,"Survey can be detached")
	check(not material.get_shader_parameter("live_region"),"Detached survey disabled")


func capture_plane() -> void:
	var harrier = Vehicle.make("tanker")
	var halcyon = Vehicle.make("halcyon")
	root.add_child(harrier)
	root.add_child(halcyon)
	harrier.position = Vector3(0.,-14.6,0.)
	harrier.assemble(Vehicle.HOLD)
	harrier.command(0.,.76,1.,0.)
	halcyon.command(0.,0.,1.,0.)
	for i in 21:
		shell.stage(110000.,i*13000.,Vector2(.35,-1.))
		check(halcyon.socket("DockRing").distance_to(harrier.socket("CaptureRing")) < .0002,"Capture stays in local metres")
		check(halcyon.view("window").is_finite() and halcyon.view("boom").is_finite(),"Rigid observation mounts")
	harrier.free()
	halcyon.free()


func trial() -> void:
	root.add_child(shell)
	var start := Time.get_ticks_msec()
	var atlas := Orbit.read_charts()
	print("Chart decode on this host, ms ",Time.get_ticks_msec()-start)
	check(atlas.size() == 11,"Authored surveys, two LOLA charts and residual detail")
	for band:String in Orbit.Span.SPANS:
		var side:int = Orbit.Span.SPANS[band]
		var elevation:Image = atlas[band+"_height"]
		var slope:Image = atlas[band]
		check(elevation.get_width()==side and elevation.get_height()==side,band+" extent")
		check(elevation.get_format()==Image.FORMAT_RH and not elevation.has_mipmaps(),band+" metre datum")
		check(slope.get_format()==Image.FORMAT_RG8 and slope.has_mipmaps(),band+" filtered slopes")
	if not field.read() or atlas.is_empty() or not shell.setup(0,null,atlas):
		push_error("Orbit requires all four relief charts and the source field.")
		quit(1)
		return
	atlas.clear()
	geometry()
	navigation()
	capture_plane()
	print("Orbital staging. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))

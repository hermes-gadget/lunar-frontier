extends "res://tests/visual/flight.gd"
## A matte metering patch at the height of a working lamp. The camera
## and meter follow the solar vector to keep incidence constant. Compare
## pixel values with the exact irradiance decision the grid uses.
const Region:=preload("res://scripts/world/region.gd")
const Lighting:=preload("res://scripts/world/lighting.gd")
const Ground:=preload("res://scripts/world/terrain.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const Options:=preload("res://scripts/core/options.gd")
var rim:=preload("res://scripts/world/rim_light.gd").new()
const Instruments:=preload("res://scripts/vehicles/instruments.gd")
var field:=Region.new()
var land:=Ground.new()
var light:=Lighting.new()
var eye:=Camera3D.new()
var card:=MeshInstance3D.new()
var checks:=0


func check(condition:bool,note:String) -> void:
	checks+=1
	if not condition:fail(note)


func read(phase:float,label:String,range_m:=5.,shade:=false) -> float:
	var position:=field.ground(Vector2(17.,-8.))+Vector3.UP*2.
	light.set_phase(phase)
	var d:=light.direction
	check(d.distance_to(Grid.sun(phase*2160.))<.0001,"Sun clock")
	card.position=position
	card.look_at(position+d,Vector3.UP,true)
	eye.position=position+range_m*d
	card.scale=Vector3.ONE*range_m/5.
	rim.set_range(light.sun.directional_shadow_max_distance if shade else INF)
	rim.illuminate(card,position,range_m*range_m,field,d,phase*2160.)
	eye.look_at(position)
	eye.reset_physics_interpolation()
	land.follow(eye.position,Vector3.ZERO)
	var onset:=INF
	var height:=-INF
	for i in range(1,4100):
		var p:=position+d*i
		if maxf(absf(p.x),absf(p.z))>3072.:break
		var depth:=field.height(p.x,p.z)-p.y
		height=maxf(height,depth)
		if depth>0. and not is_finite(onset):onset=i
	var sunlit:=field.sun_visible(position,d)
	check(sunlit!=is_finite(onset),"CPU light "+label)
	if label=="bench":
		var wide:=0
		for tile:Vector3i in land._chunks:
			if tile.y>256:
				wide+=1
				check(land._chunks[tile].cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Distant terrain casts shadows")
		check(wide>0,"Survey reaches the rim")
	await tick(2)
	var value:=0.
	if captures:
		capture(label)
		var frame:=root.get_texture().get_image()
		var c:=frame.get_size()/2
		for x in range(c.x-12,c.x+13):
			for y in range(c.y-12,c.y+13):
				value+=frame.get_pixel(x,y).get_luminance()/625.
	print("Meter ",label,"  peak ",height,"  contact ",onset,"  forecast ",sunlit,"  measured ",value)
	return value


func _run() -> void:
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			out=arg.trim_prefix("--frames=")
			captures=DisplayServer.get_name()!="headless"
	if not field.read():
		quit(1)
		return
	if captures:RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	var prefs:=Options.new()
	prefs.load_player()
	prefs.render(root)
	root.use_taa=false
	root.add_child(land)
	land.setup(field,prefs.data.relief)
	root.add_child(light)
	light.setup(land.material,maxi(0,prefs.data.shadow-1))
	root.add_child(eye)
	eye.current=true
	eye.far=8200.
	eye.fov=48.
	root.add_child(card)
	card.mesh=QuadMesh.new()
	var surface:=StandardMaterial3D.new()
	surface.albedo_color=Color(.66,.66,.66)
	surface.roughness=1.
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED
	card.material_override=surface
	card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("Meter ",prefs.data.relief," ",prefs.data.shadow)
	var noon:=await read(.0,"bench")
	var valley:=await read(.73,"rim")
	var ridge:=await read(.84,"pass")
	var light_again:=await read(.22,"clear")
	if captures:
		check(noon>.44 and light_again>.44,"Plate receives direct sunlight when exposed")
		check(valley<noon*.72 and ridge<noon*.72,"Both ridges obscure direct light")
	check((rim.INDIRECT&(Instruments.DISPLAY_MASK|Instruments.HANDS_MASK))==0,"Shaded vehicles appear on the rear monitor")
	var far:float=light.sun.directional_shadow_max_distance+24.
	var blocked:=await read(.73,"distance",far,true)
	check(card.layers==rim.INDIRECT,"Beyond cascade use ambient and local lights only")
	var clear:=await read(0.,"dawn",far,true)
	check(card.layers==rim.DIRECT,"Return daylight when out of shade")
	if captures:
		check(blocked<.45 and clear>.59,"Distant model respects terrain shadow")
	for i in 4:
		light.set_quality(i,true)
		check(land.material.get_shader_parameter("cascade_range")==light.sun.directional_shadow_max_distance,"Cascade handoff")
	light.set_quality(0,false)
	check(not light.sun.shadow_enabled and land.material.get_shader_parameter("cascade_range")==0.,"Off keeps distant shading")
	print("Horizon metering. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))

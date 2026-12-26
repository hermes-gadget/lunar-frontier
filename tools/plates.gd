extends SceneTree
## Photograph the exact working game installations once for the field book.
## Example   LF_TRIAL=tools/plates.gd LF_SIZE=1664x1152 tools/replay.sh /tmp/plates
const Works := preload("res://scripts/structures/field_works.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Plant := preload("res://scripts/structures/plant.gd")
const GLOBAL := Vector3(-.86,.53,-1.)
const ANGLES := {"iris":Vector3(.65,.5,-1.),"helios":Vector3(.68,.40,-1.),"overpass":Vector3(-.83,.37,-1.),"dispatch":Vector3(-.58,.61,1.),"cold":Vector3(.68,.48,-1.),
	"launch":Vector3(-.62,.68,-1.),"gallery":Vector3(.54,.45,1.),
	"solar":Vector3(.61,.39,-1.),"battery":Vector3(.8,.49,-1.),
	"digger":Vector3(.74,.5,-1.),"press":Vector3(-.82,.45,-1.),
	"hearth":Vector3(1.,.54,-.60),"crew_wing":Vector3(1.,.49,-.50),
	"workshop":Vector3(-1.,.48,-.48),"cell":Vector3(.56,.36,-1.),
	"receiver":Vector3(.64,.45,-1.),"fission":Vector3(-.68,.48,-1.),"pylon":Vector3(.43,.34,-1.)}
var view := Camera3D.new()
var stage := Node3D.new()
var selection := PackedStringArray()
var folder := ""


func _initialize() -> void:
	call_deferred("_start")


func light(source: Vector3, energy: float, color: Color, shadow := false) -> void:
	var panel := DirectionalLight3D.new()
	stage.add_child(panel)
	panel.position=source
	panel.look_at(Vector3.ZERO)
	panel.shadow_enabled=shadow
	panel.light_energy=energy
	panel.light_color=color
	panel.light_specular=.55
	panel.light_angular_distance=2.1
	panel.directional_shadow_max_distance=62.
	panel.shadow_bias=.019
	panel.shadow_normal_bias=.6


func _start() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="): folder=arg.trim_prefix("--frames=")
		if arg.begins_with("--select="): selection=arg.trim_prefix("--select=").split(",",false)
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Provide --frames and an accelerated display.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.add_child(stage)
	root.transparent_bg=true
	root.msaa_3d=Viewport.MSAA_4X
	root.use_taa=false
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	var env:=world.environment
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b3c9e4")
	env.ambient_light_energy=.51
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.sky=Sky.new()
	var sheet:=ProceduralSkyMaterial.new()
	sheet.sky_top_color=Color("bfcbec")
	sheet.sky_horizon_color=Color("ebfaff")
	sheet.ground_horizon_color=Color("637487")
	sheet.ground_bottom_color=Color("14202b")
	env.sky.sky_material=sheet
	env.ssao_enabled=true
	env.ssao_radius=.81
	env.ssao_power=1.35
	env.ssao_intensity=1.93
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.33
	stage.add_child(world)
	light(Vector3(.36,.88,-.83),2.6,Color("fff3de"),true)
	light(Vector3(-.83,.22,-.26),.68,Color("b2ddff"))
	light(Vector3(-.12,.61,.79),1.72,Color("ffca91"))
	stage.add_child(view)
	view.current=true
	view.projection=Camera3D.PROJECTION_ORTHOGONAL
	view.near=.1
	view.far=120.
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	for kind in Catalog.CARDS:
		if not selection.is_empty() and kind not in selection: continue
		if kind!="hearth" and not ResourceLoader.exists(Catalog.model(kind)): continue
		var assembly:=Works.assembly(kind,"ore",false)
		stage.add_child(assembly)
		if assembly is Works.Iris: assembly.sample(1.,Vector3(.04,.31,-1.),true,13.2,1.02,4.)
		if assembly is Plant: assembly.sample(1.3,.52,true,.7,"live",.5,.36)
		view.position=Vector3(ANGLES.get(kind,GLOBAL)).normalized()*40.
		view.look_at(Vector3.ZERO)
		var extents:=Rect2()
		var first:=true
		for n: MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
			if not n.is_visible_in_tree(): continue
			var basis:=view.global_transform.affine_inverse()*n.global_transform
			var aabb:=n.get_aabb()
			for j in 8:
				var point: Vector3=basis*aabb.get_endpoint(j)
				if first:
					extents.position=Vector2(point.x,point.y)
					first=false
				else: extents=extents.expand(Vector2(point.x,point.y))
		var mid:=extents.get_center()
		if kind in ["cold","dispatch"]:mid.y-=extents.size.y*.021
		view.position+=view.basis.x*mid.x+view.basis.y*mid.y
		view.size=maxf(extents.size.y,extents.size.x*root.size.y/root.size.x)*(1.145 if kind in ["cold","dispatch"] else 1.08)
		await process_frame
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		RenderingServer.force_draw(true,1./60.)
		var image:=root.get_texture().get_image()
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
		image.fix_alpha_edges()
		if image.get_width()==1664 and image.get_height()==1152:image.resize(832,576,Image.INTERPOLATE_LANCZOS)
		var bounds:=image.get_used_rect()
		if bounds.position.x==0 or bounds.position.y==0 or bounds.end.x==image.get_width() or bounds.end.y==image.get_height():
			push_error("Image border touched by "+kind)
			quit(1)
			return
		image.fix_alpha_edges()
		if image.save_png(folder.path_join(kind+".png"))!=OK:
			push_error("Cannot write "+kind)
			quit(1)
			return
		print("Plate ",kind," image ",image.get_size()," bounds ",bounds)
		assembly.free()
	quit()

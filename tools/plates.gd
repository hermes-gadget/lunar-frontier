extends SceneTree
## Photograph the exact working game installations once for the field book.
## Example   LF_TRIAL=tools/plates.gd LF_SIZE=1664x1152 tools/replay.sh /tmp/plates
const Works := preload("res://scripts/structures/field_works.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Plant := preload("res://scripts/structures/plant.gd")
const IceTap := preload("res://scripts/frontier/industry/ice_tap.gd")
const Exchanger := preload("res://scripts/frontier/industry/recuperator.gd")
const Prints := preload("res://scripts/frontier/ui/prints.gd")
const Civic:=preload("res://scripts/frontier/hab/atrium.gd")
const Structure:=preload("res://scripts/frontier/hab/view.gd")
const Habitat:=preload("res://scripts/frontier/hab/habitat.gd")
const FieldTools:=preload("res://scripts/frontier/range/furniture.gd")
const Crawler:=preload("res://scripts/frontier/range/cabin.gd")
const UtilityArt:=preload("res://scripts/frontier/industry/utility_art.gd")
const Workshop:=preload("res://scripts/frontier/industry/workshop_art.gd")
const Storage:=preload("res://scripts/frontier/industry/hold_art.gd")
const Factory:=preload("res://scripts/frontier/industry/network.gd")
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const GLOBAL := Vector3(-.86,.53,-1.)
const ANGLES := {"oxy_station":Vector3(.44,.32,-1.),"heat_exchanger":Vector3(.56,.47,-1.),
	"iris":Vector3(.65,.5,-1.),"helios":Vector3(.68,.40,-1.),"overpass":Vector3(-.83,.37,-1.),"dispatch":Vector3(-.58,.61,1.),"cold":Vector3(.68,.48,-1.),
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

## Add new photographs without re-rendering the older factory. The caller
## reviews the sheet in the output folder before installing it in the game.
func _contact_sheet() -> bool:
	var existing:=Image.new()
	if existing.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/identity/designs.png"))!=OK:return false
	var height:=Prints.TILE*ceili(float(Prints.ORDER.size())/Prints.COLUMNS)
	var sheet:=Image.create_empty(Prints.COLUMNS*Prints.TILE,height,false,Image.FORMAT_RGBA8)
	sheet.blit_rect(existing,Rect2i(Vector2i.ZERO,existing.get_size()),Vector2i.ZERO)
	for key in selection:
		var index:int=Prints.ORDER.find(key)
		if index<0:return false
		var photo:=Image.load_from_file(folder.path_join(key+".png"))
		if photo==null:return false
		var crop:=photo.get_used_rect()
		if not crop.has_area():return false
		photo=photo.get_region(crop)
		var scale:=(Prints.TILE-8.)/maxf(crop.size.x,crop.size.y)
		photo.resize(maxi(1,roundi(crop.size.x*scale)),maxi(1,roundi(crop.size.y*scale)),Image.INTERPOLATE_LANCZOS)
		photo.fix_alpha_edges()
		var tile:=Vector2i(index%Prints.COLUMNS,index/Prints.COLUMNS)*Prints.TILE
		sheet.fill_rect(Rect2i(tile,Vector2i.ONE*Prints.TILE),Color.TRANSPARENT)
		sheet.blit_rect(photo,Rect2i(Vector2i.ZERO,photo.get_size()),tile+(Vector2i.ONE*Prints.TILE-photo.get_size())/2)
	return sheet.save_png(folder.path_join("designs.png"))==OK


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
	if "--contact-sheet" in OS.get_cmdline_user_args():
		stage.free()
		view.free()
		quit(0 if not folder.is_empty() and not selection.is_empty() and _contact_sheet() else 1)
		return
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
	var net:=Factory.new()
	for kind in Catalog.CARDS.keys()+["oxy_station","heat_exchanger"]+Storage.Holds.SLOTS.keys()+Workshop.Shops.LINES.keys()+Civic.ROOMS+UtilityArt.Utility.KINDS+["wayfarer"]+FieldTools.Parts.KIT.keys():
		if not selection.is_empty() and kind not in selection: continue
		var assembly:Node3D
		if kind=="wayfarer":
			assembly=Crawler.new()
			assembly.assemble({},true)
			assembly.rotation.y=PI
		elif kind in FieldTools.Parts.KIT:
			assembly=FieldTools.new()
			assembly.plate(kind)
			if kind in ["field_rack","storm_lining","survey_lamp","strata_probe","field_tent","outrigger"]:assembly.rotation.y=PI
		elif kind in Civic.ROOMS:
			var mock:=Structure.new()
			mock.setup(Habitat.new())
			assembly=mock._spawn({"kind":kind,"pos":Vector3.ZERO,"yaw":0,"color":0,"id":1},true)
			mock.free()
		elif kind in UtilityArt.Utility.KINDS:
			var uid:int=net.machines.size()+1
			net.add(uid,kind,Vector3.ZERO,0.)
			var m:Dictionary=net.machines[uid]
			m.powered=true
			m.generation=1.
			assembly=UtilityArt.new()
			assembly.build(Kit.new(),m,true)
			assembly.rotation.y=PI
		elif kind in Workshop.Shops.LINES:
			var uid:int=net.machines.size()+1
			net.add(uid,kind,Vector3.ZERO,0.)
			var m:Dictionary=net.machines[uid]
			m.powered=true
			m.progress=.875
			assembly=Workshop.new()
			assembly.build(Kit.new(),m,true)
			assembly.rotation.y=PI
		elif kind in Storage.Holds.SLOTS:
			var uid:int=net.machines.size()+1
			net.add(uid,kind,Vector3.ZERO,0.)
			net.machines[uid].powered=true
			net.deposit(uid,"wire",200)
			assembly=Storage.new()
			assembly.build(Kit.new(),net.machines[uid],net.items,true)
			assembly.sample(net.machines[uid])
			assembly.rotation.y=PI
		elif kind=="oxy_station":
			assembly=IceTap.new()
			assembly.build(IceTap.Kit.new(),true)
			assembly.connect_suit(.68,Vector3.ZERO,0.)
			assembly.sample({"online":true},0.)
		elif kind=="heat_exchanger":
			assembly=Exchanger.new()
			assembly.build(Exchanger.Kit.new(),true)
			assembly.sample(10.,true)
		else:
			if kind!="hearth" and not ResourceLoader.exists(Catalog.model(kind)):continue
			assembly=Works.assembly(kind,"ore",false)
		stage.add_child(assembly)
		if assembly is Works.Iris: assembly.sample(1.,Vector3(.04,.31,-1.),true,13.2,1.02,4.)
		if assembly is Plant: assembly.sample(1.3,.52,true,.7,"live",.5,.36)
		view.position=Vector3(ANGLES.get(kind,GLOBAL)).normalized()*40.
		view.look_at(Vector3.ZERO)
		var extents:=Rect2()
		var first:=true
		var nodes:=assembly.find_children("*","MeshInstance3D",true,false)
		if assembly is IceTap or assembly is Exchanger or assembly is Storage or assembly is Workshop or assembly is UtilityArt or assembly is Crawler or assembly is FieldTools:nodes.append_array(assembly.find_children("*","MultiMeshInstance3D",true,false))
		for n: GeometryInstance3D in nodes:
			if not n.is_visible_in_tree(): continue
			var basis:=view.global_transform.affine_inverse()*n.global_transform
			var aabb:=n.get_aabb()
			for j in 8:
				var point: Vector3=basis*aabb.get_endpoint(j)
				if first:
					extents.position=Vector2(point.x,point.y)
					first=false
				else: extents=extents.expand(Vector2(point.x,point.y))
		if first or extents.has_area()==false:
			push_error("No geometry in plate for "+kind)
			quit(1)
			return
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

extends SceneTree
## Bake Programme's Harrier and Halcyon from the flight meshes, with the same
## lights as the construction desk. Set LF_FRAMES to a writable staging folder
## and run tools/lf with --rendering-method gl_compatibility and this script.
## In headless mode validate the committed sheet without creating a viewport.
const Studio:=preload("res://scripts/frontier/ui/showroom.gd")
const Ship:=preload("res://scripts/vehicles/flight_art.gd")
const FILE:="programme_flight.png"
const TILE:=448
const ANGLES:=[Vector3(.28,.245,-1.),Vector3(.51,.76,-1.)]

func _initialize():
	_proof.call_deferred()

func _valid(sheet:Image)->bool:
	if sheet.get_size()!=Vector2i(TILE*2,TILE):return false
	for i in 2:
		var ink:=sheet.get_region(Rect2i(i*TILE,0,TILE,TILE)).get_used_rect()
		if not Rect2i(3,3,TILE-6,TILE-6).encloses(ink) or maxi(ink.size.x,ink.size.y)<TILE-24:return false
	return true

func _plate(studio:Studio,index:int)->Image:
	var craft:=Ship.make(Ship.CRAFT[index])
	studio.add_child(craft)
	craft.assemble(Ship.HOLD)
	craft.command(0.,1.,1.,0.)
	var camera:=studio.camera
	camera.far=330.
	camera.look_at_from_position(ANGLES[index].normalized()*165.,Vector3.ZERO,Vector3.UP)
	var view:=camera.transform.affine_inverse()
	var bounds:=AABB()
	for mesh:MeshInstance3D in craft.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():continue
		var box:=view*mesh.global_transform*mesh.get_aabb()
		bounds=box if not bounds.has_volume() else bounds.merge(box)
	camera.size=maxf(bounds.size.x,bounds.size.y)*1.06
	camera.position+=camera.basis*Vector3(bounds.get_center().x,bounds.get_center().y,0.)
	studio.render_target_update_mode=SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=studio.get_texture().get_image()
	var rect:=image.get_used_rect()
	print(craft.name,"   ",rect)
	craft.free()
	if not rect.has_area() or not Rect2i(Vector2i.ONE,studio.size-2*Vector2i.ONE).encloses(rect):return null
	image=image.get_region(rect)
	var scale:=(TILE-16.)/maxi(rect.size.x,rect.size.y)
	image.resize(roundi(rect.size.x*scale),roundi(rect.size.y*scale),Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	return image

func _proof():
	var sheet:=Image.new()
	if DisplayServer.get_name()=="headless":
		var result:=sheet.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/identity/"+FILE))
		quit(0 if result==OK and _valid(sheet) else 1)
		return
	var dir:=OS.get_environment("LF_FRAMES")
	if dir.is_empty():
		printerr("Choose an output folder with LF_FRAMES")
		quit(2)
		return
	RenderingServer.render_loop_enabled=true
	root.disable_3d=true
	var studio:=Studio.new()
	studio.size=Vector2i(1336,1336)
	root.add_child(studio)
	sheet=Image.create_empty(TILE*2,TILE,false,Image.FORMAT_RGBA8)
	for i in 2:
		var picture:=await _plate(studio,i)
		if not picture:
			printerr("Missing or clipped vessel ",Ship.CRAFT[i])
			quit(1)
			return
		var at:=Vector2i(i*TILE,0)+(Vector2i.ONE*TILE-picture.get_size())/2
		sheet.blit_rect(picture,Rect2i(Vector2i.ZERO,picture.get_size()),at)
	studio.free()
	DirAccess.make_dir_recursive_absolute(dir)
	quit(0 if _valid(sheet) and sheet.save_png(dir.path_join(FILE))==OK else 1)

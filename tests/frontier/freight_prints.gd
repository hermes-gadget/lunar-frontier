extends SceneTree
## Rebuild the manual's three orthographic vehicle plates. Use the same
## graphical profile as design_prints.gd with LF_FRAMES outside res://.
## Headless runs check the committed atlas without writing to it.
const Studio:=preload("res://scripts/frontier/ui/showroom.gd")
const Hauler:=preload("res://scripts/vehicles/hauler_art.gd")
const Nadir:=preload("res://assets/nadir/nadir.glb")
const TILE:=256
const KEYS:=["Tern","Switchback","Skipjack"]
const AXES:=[Vector3(1.,.453,-.584),Vector3(1.,.224,-.34),Vector3(1.,.463,-.447)]
const FILENAME:="manual_freight.png"

func _initialize()->void:
	_exercise.call_deferred()

func _validate(sheet:Image)->bool:
	if sheet.get_size()!=Vector2i(KEYS.size(),1)*TILE:return false
	for i in KEYS.size():
		var frame:=sheet.get_region(Rect2i(i*TILE,0,TILE,TILE))
		var ink:=frame.get_used_rect()
		if not ink.has_area() or not Rect2i(2,2,TILE-4,TILE-4).encloses(ink):return false
	return true

func _vehicle(index:int)->Node3D:
	if index==0:
		var rig:=Hauler.new()
		rig.make(1)
		rig.set_cargo(7)
		return rig
	var model:=Nadir.instantiate()
	var vehicle:=MeshInstance3D.new()
	vehicle.mesh=model.find_child(KEYS[index],true,false).mesh
	model.free()
	var assembly:=Node3D.new()
	assembly.add_child(vehicle)
	return assembly

func _print(studio:Studio,index:int)->Image:
	var model:=_vehicle(index)
	studio.add_child(model)
	var camera:=studio.camera
	camera.look_at_from_position(AXES[index]*46.,Vector3.ZERO,Vector3.UP)
	var inverse:=camera.transform.affine_inverse()
	var box:=AABB()
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():continue
		var bounds:=inverse*mesh.global_transform*mesh.get_aabb()
		box=bounds if not box.has_volume() else box.merge(bounds)
	camera.size=maxf(box.size.y,box.size.x*studio.size.y/studio.size.x)*1.084
	camera.position+=camera.basis*Vector3(box.get_center().x,box.get_center().y,0.)
	studio.render_target_update_mode=SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=studio.get_texture().get_image()
	model.free()
	var crop:=image.get_used_rect()
	print(KEYS[index],"   ",crop)
	if not crop.has_area():return null
	image=image.get_region(crop)
	var scale:=(TILE-12.)/maxi(crop.size.x,crop.size.y)
	image.resize(roundi(crop.size.x*scale),roundi(crop.size.y*scale),Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	return image

func _exercise()->void:
	if DisplayServer.get_name()=="headless":
		var sheet:=Image.new()
		var error:=sheet.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/identity/"+FILENAME))
		quit(0 if error==OK and _validate(sheet) else 1)
		return
	var dir:=OS.get_environment("LF_FRAMES")
	if dir.is_empty():
		printerr("Set LF_FRAMES to an output directory.")
		quit(2)
		return
	var studio:=Studio.new()
	studio.size=Vector2i(968,702)
	root.add_child(studio)
	root.disable_3d=true
	var target:=Image.create_empty(TILE*KEYS.size(),TILE,false,Image.FORMAT_RGBA8)
	for i in KEYS.size():
		var photo:=await _print(studio,i)
		if not photo:
			printerr("No visible mesh for ",KEYS[i])
			quit(1)
			return
		var p:=Vector2i(i*TILE,0)+(Vector2i.ONE*TILE-photo.get_size())/2
		target.blit_rect(photo,Rect2i(Vector2i.ZERO,photo.get_size()),p)
	studio.free()
	DirAccess.make_dir_recursive_absolute(dir)
	quit(0 if _validate(target) and target.save_png(dir.path_join(FILENAME))==OK else 1)

extends "res://tests/frontier/field_run.gd"
## Rebuild the contact sheet in a disposable graphical profile.
## Set LF_FRAMES to the output folder and run this script with
## --single-threaded-scene --fixed-fps 60 -- --preview --quality=low.
## Append new designs to prints.gd ORDER to preserve existing addresses.
const Studio:=preload("res://scripts/frontier/ui/showroom.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Swatches:=preload("res://scripts/frontier/ui/swatches.gd")
const TILE:=Prints.TILE
const COLUMNS:=Prints.COLUMNS

func capture(_label:String):
	RenderingServer.render_loop_enabled=false
	await physics_frame

func validate_png(path:String,ids:Dictionary,columns:int,tile:int)->void:
	var sheet:=Image.new()
	if not verify(sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK,"Read "+path):return
	verify(sheet.get_width()==columns*tile,"Match atlas dimensions")
	var used:={}
	for key in ids:
		var n:int=ids[key]
		var xy:=Vector2i(n%columns,n/columns)*tile
		if not verify(n>=0 and xy.y+tile<=sheet.get_height() and not used.has(n),"Unique tile for "+key):continue
		used[n]=true
		var visible:=sheet.get_region(Rect2i(xy,Vector2i.ONE*tile)).get_used_rect()
		verify(visible.has_area() and Rect2i(1,1,tile-2,tile-2).encloses(visible),"Clear atlas edge at "+key)

class ContactSheet extends Control:
	var samples:=[]
	var side:=144
	func _draw()->void:
		for i in samples.size():
			var tile:=Rect2(Vector2(i%10,i/10)*side,Vector2.ONE*side)
			Swatches.draw(self,samples[i],tile)

func _parts(samples:Array)->void:
	root.disable_3d=true
	RenderingServer.render_loop_enabled=false
	var view:=SubViewport.new()
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sheet:=ContactSheet.new()
	sheet.samples=samples
	view.add_child(sheet)
	DirAccess.make_dir_recursive_absolute(frames)
	for side:int in [32,144]:
		view.size=Vector2i(10,ceili(float(samples.size())/10.))*side
		sheet.size=view.size
		sheet.side=side
		sheet.queue_redraw()
		await process_frame
		RenderingServer.force_draw(true,1./60.)
		var image:=view.get_texture().get_image()
		var used:={}
		for i in samples.size():
			var tile:=image.get_region(Rect2i(Vector2i(i%10,i/10)*side,Vector2i.ONE*side))
			var bounds:=tile.get_used_rect()
			var code:=hash(tile.get_data())
			verify(bounds.size.x>=side*.21 and bounds.size.y>=side*.21,"Visible at %d   "%side+samples[i])
			verify(Rect2i(1,1,side-2,side-2).encloses(bounds),"Edge at %d   "%side+samples[i])
			verify(not used.has(code),"Repeated drawing   "+samples[i])
			used[code]=true
		verify(image.save_png(frames.path_join("materials-%d.png"%side))==OK,"Save component proof")
	view.free()

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):
		finish()
		return
	w=shell.world
	for key in w.net.items:
		verify(Swatches.has_sample(key),"Missing sample for "+key)
	var samples:=Swatches.Freight.KEYS.duplicate()
	samples.append_array(Swatches.Kit.KIT.keys())
	for book in Swatches.Plates:
		for part in book.ITEMS:
			verify(part in w.net.items and part not in samples and part not in Swatches.INDEX and part not in Swatches.Minerals.INDEX,"Dedicated illustration "+part)
			samples.append(part)
	var keys:Array=Prints.ORDER
	for kind in w.works.cards:
		verify(kind in keys,"Missing photograph for "+kind)
	if not images:
		var pictures:={}
		for i in keys.size():pictures[keys[i]]=i
		validate_png("res://assets/identity/designs.png",pictures,COLUMNS,TILE)
		validate_png("res://assets/identity/components.png",Swatches.INDEX,Swatches.COLUMNS,Swatches.TILE)
		finish()
		return
	if not verify(not frames.is_empty(),"LF_FRAMES output"):finish();return
	if "--parts" in OS.get_cmdline_user_args():
		await _parts(samples)
		finish()
		return
	print("DESIGNS ",keys)
	var studio:=Studio.new()
	root.add_child(studio)
	root.disable_3d=true
	RenderingServer.render_loop_enabled=true
	var target:=Image.create_empty(TILE*COLUMNS,TILE*ceili(float(keys.size())/COLUMNS),false,Image.FORMAT_RGBA8)
	for i in keys.size():
		var key:String=keys[i]
		if not verify(w.works.cards.has(key),"Current design "+key):continue
		studio.present(w,key,0)
		if not verify(studio.display!=null,"Geometry "+key):continue
		await process_frame
		await RenderingServer.frame_post_draw
		var photo:=studio.get_texture().get_image()
		var crop:=photo.get_used_rect()
		if not verify(crop.has_area(),"Visible "+key):continue
		photo=photo.get_region(crop)
		var ratio:float=(TILE-8.)/maxf(crop.size.x,crop.size.y)
		photo.resize(maxi(1,roundi(crop.size.x*ratio)),maxi(1,roundi(crop.size.y*ratio)),Image.INTERPOLATE_LANCZOS)
		photo.fix_alpha_edges()
		var corner:=Vector2i(i%COLUMNS,i/COLUMNS)*TILE+(Vector2i.ONE*TILE-photo.get_size())/2
		target.blit_rect(photo,Rect2i(Vector2i.ZERO,photo.get_size()),corner)
		print("PLATE ",i,"  ",key,"  ",crop)
	studio.free()
	DirAccess.make_dir_recursive_absolute(frames)
	if failures==0:verify(target.save_png(frames.path_join("designs.png"))==OK,"Atlas saved")
	finish()

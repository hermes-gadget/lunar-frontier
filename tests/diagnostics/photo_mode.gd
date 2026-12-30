extends SceneTree
## Default headless run checks geometry, input and ownership only. To check
## PNG pixels, launch on a display with a fresh LF_PROFILE and -- --scratch-photo.
## Add --frames=/absolute/empty/path for simulator PNG evidence. Captures
## are always 640×360 in this test, regardless of desktop size.
const Photo:=preload("res://scripts/world/photo_mode.gd")
const Transit:=preload("res://scripts/world/earth_transit.gd")
const Inputs:=preload("res://scripts/input/bindings.gd")
var failed:=0

class Flight:
	extends Node
	var _insert:=false
	var views:={"_relay":SubViewport.new()}

class Field:
	extends Node3D
	const Suit:=preload("res://scripts/crew/field_body.gd")
	var controls:=Inputs.new()
	var camera:=Camera3D.new()
	var hands:=Node3D.new()
	var lower:=preload("res://scripts/crew/field_lower.gd").new()
	var silhouette:=Suit.new()
	var work:=Node3D.new()
	var visor:=Visor.new()
	var hud:=CanvasLayer.new()
	var lighting:=Node.new()
	var _optics:=preload("res://scripts/world/field_optics.gd").new()
	var beds:={}
	var book:={"visible":false}
	var map:={"visible":false}
	var wheel:={"pressed_at":-1}
	var freight:={"hands":null}
	var port:={"_film":null}
	var live:=true
	var fast:=0
	var free_look:=true
	var ticks:=0

	func _physics_process(_dt:float)->void:
		ticks+=1

	func _ready()->void:
		controls.configure({"north":KEY_H,"south":KEY_LEFT,"use":KEY_ENTER})
		lower._shadow=Node3D.new()
		silhouette.view=Suit.View.SHADOW
		for part:Node in [camera,hands,lower,work,hud,lighting,silhouette,lower._shadow]:add_child(part)
		hud.add_child(visor)
		lower.hide()
		camera.environment=Environment.new()
		camera.environment.background_mode=Environment.BG_COLOR
		camera.environment.background_color=Color.BLACK
		camera.environment.tonemap_exposure=1.2
		camera.make_current()
		var target:=MeshInstance3D.new()
		target.mesh=BoxMesh.new()
		var surface:=StandardMaterial3D.new()
		surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.albedo_color=Color.RED
		target.material_override=surface
		target.position=Vector3(0,0,-3)
		add_child(target)

class Visor:
	extends Control
	var interface_scale:=1.
	var ok:=Color.WHITE
	var warn:=Color.LIME


func _initialize()->void:
	_run.call_deferred()


func _expect(ok:bool,label:String)->void:
	if not ok:
		push_error(label)
		failed+=1


func _key(code:Key)->InputEventKey:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	return event


func _run()->void:
	_expect(Photo.UHD==Vector2i(3840,2160),"Native 4K size")
	_expect(Photo.preview_size(Photo.UHD)==Photo.HD,"Bound preview independently of capture")
	_expect(Photo.preview_size(Vector2i(1024,768))==Vector2i(1024,576),"4:3 matte")
	for size:Vector2 in [Vector2(960,540),Vector2(1024,768),Vector2(3440,1440)]:
		var frame:=Photo.Finder.gate(size)
		_expect(frame.get_center().is_equal_approx(size*.5) and frame.size.is_equal_approx(
			Vector2(16,9)*minf(size.x/16.,size.y/9.)),"Preview composition "+str(size))
	_expect(is_equal_approx(Photo.field_angle(50.),rad_to_deg(2.*atan(10.125/50.))),"36 mm film gate")
	_expect(Transit.uncovered(0.)==0. and Transit.uncovered(Transit.EARTH-Transit.SUN)==0.,"Second contact and totality")
	_expect(Transit.uncovered(Transit.EARTH+Transit.SUN)==1.,"First contact")
	var last_total:=0.
	for i in 200:
		var d:=Transit.offset(i,0.).length()
		var visible:=Transit.uncovered(d)
		_expect(visible>=last_total and visible<=1.,"Monotone emergence at mean speed")
		last_total=visible
	_expect(Transit.uncovered(Transit.offset(0.,1.3).length())==1.,"Missed transit")
	var field:=Field.new()
	var counter:=Label.new()
	var photo:=Photo.new()
	root.add_child(field)
	root.add_child(counter)
	root.add_child(photo)
	await process_frame
	var source:=field.camera.global_transform
	var keys:=field.controls.keys.duplicate()
	paused=true
	_expect(not photo.feed(_key(KEY_F12),field,field,counter) and paused,"Leave pause menu alone")
	paused=false
	field.book.visible=true
	_expect(not photo.feed(_key(KEY_F12),field,field,counter),"Preserve open field pages")
	field.book.visible=false
	_expect(not photo.feed(_key(KEY_F9),field,field,counter),"Inactive shortcuts fall through")
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="forward_plus":
		var effects:=field._optics
		effects._bounce=true
		effects._mirror=true
		for flags in 4:
			effects._screen_bounce=bool(flags&1)
			effects._screen_reflection=bool(flags&2)
			photo.feed(_key(KEY_F12),field,field,counter)
			var still:=photo._camera.environment
			_expect(still.ssil_enabled==effects._screen_bounce and still.ssr_enabled==effects._screen_reflection,
				"Independent screen-space returns while the player lens is inactive")
			_expect(not field.camera.environment.ssil_enabled and not field.camera.environment.ssr_enabled,
				"Leave ray-traced field effects untouched")
			photo.feed(_key(KEY_ESCAPE),field,field,counter)
		effects._bounce=false
		effects._mirror=false
	var flight:=Flight.new()
	field.add_child(flight)
	var relay:SubViewport=flight.views._relay
	flight.add_child(relay)
	relay.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	field.port._film=flight
	var ticks:=field.ticks
	_expect(photo.feed(_key(KEY_F12),field,field,counter) and paused,"Freeze field")
	_expect(relay.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Suspend the hidden Control feed")
	_expect(not field.hud.visible and not counter.visible and not field.hands.visible,"Hide field HUD and rig")
	_expect(not field.silhouette.visible and not field.lower._shadow.visible,"No shadow from the absent operator inside or outside")
	_expect(photo.feed(_key(KEY_F9),field,field,counter),"Block quick load")
	_expect(KEY_H not in photo._keys and KEY_ENTER not in photo._keys and KEY_LEFT not in photo._keys,"Yield to bindings")
	_expect(photo._film.scaling_3d_scale==1. and photo._film.world_3d==field.get_world_3d(),"Native rendering in real world")
	_expect(is_equal_approx(photo._camera.fov,field.camera.fov),"Match opening FOV")
	photo._turn(Vector2(.25,.1))
	_expect(photo._camera.global_transform!=source and field.camera.global_transform==source,"Independent lens")
	photo.feed(_key(photo._keys[2]),field,field,counter)
	photo.feed(_key(photo._keys[0]),field,field,counter)
	_expect(photo._finder.mode==1 and photo._camera.global_transform==source,"Guides and reset")
	photo._dial=Photo.Dial.EV
	photo._adjust(1)
	_expect(photo._camera.environment.tonemap_exposure>1.2 and is_equal_approx(
		field.camera.environment.tonemap_exposure,1.2),"Isolate exposure")
	photo._dial=Photo.Dial.BLUR
	photo._adjust(1)
	_expect(photo._optics.dof_blur_far_enabled==photo._dof,"Guard unsupported depth blur")
	photo._dial=Photo.Dial.SIZE
	photo._adjust(1)
	_expect(photo._size==Photo.UHD and photo._film.size.x<=1920,"Selecting UHD allocates no UHD pixels")
	await process_frame
	_expect(field.ticks==ticks,"No simulation ticks during preview")
	photo.feed(_key(KEY_ESCAPE),field,field,counter)
	_expect(relay.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"Restore the Control feed")
	field.port._film=null
	flight.free()
	_expect(not paused and not photo.active and field.camera.current and field.camera.attributes==null,"Restore camera")
	_expect(field.hud.visible and counter.visible and field.hands.visible and not field.lower.visible,"Restore original visibility")
	_expect(field.silhouette.visible and field.lower._shadow.visible,"Restore both first-person shadow rigs")
	_expect(photo.get_child_count()==0 and keys==field.controls.keys,"Release memory and preserve bindings")
	field.silhouette.view=Field.Suit.View.SURVEY
	field.lower._shadow.hide()
	photo.feed(_key(KEY_F12),field,field,counter)
	_expect(field.silhouette.visible and not field.lower._shadow.visible,"Keep the visible survey engineer in the world")
	_expect(photo._size==Photo.HD and photo._ev==0. and photo._finder.mode==0,"Fresh second session")
	var frames:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):frames=arg.trim_prefix("--frames=")
	if "--scratch-photo" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled=true
		if not frames.is_empty():
			_expect(frames.is_absolute_path() and DirAccess.make_dir_recursive_absolute(frames)==OK,"Evidence directory")
			if failed:frames=""
		var live:Image=await _shot(photo,"live",frames)
		if live:
			var center:=live.get_pixel(320,180)
			_expect(center.r>.5 and center.g<.2 and live.get_pixel(557,320).v<.1,"Real red target, no finder UI")
	else:
		_expect(photo._last_file.is_empty(),"No automatic photos")
		frames=""
	var original:=photo._camera.global_transform
	for destination in ["earth","mars","sunset","eclipse"]:
		photo.feed(_key(photo._keys[7]),field,field,counter)
		_expect(photo._study!=null and photo._film.disable_3d and not photo._finder.simulation.is_empty(),"Explicit simulator")
		var before:float=photo._study.bearing
		photo._study.move(Vector2(.5,.5),1.,.16)
		_expect(before!=photo._study.bearing and photo._camera.global_transform==original,"Independent solar controls")
		photo.feed(_key(photo._keys[2]),field,field,counter)
		if frames.is_empty():continue
		await process_frame
		var view:Image=await _shot(photo,destination,frames)
		if not view:continue
		if destination=="eclipse":
			_expect(photo._study.clear_sun>0. and photo._study.clear_sun<.25,"Emerging crescent")
			_expect(view.get_pixel(320,180).v<.05,"Earth extinguishes the solar disc")
			photo._study.bearing=0.
			photo._study.apply()
			var total:Image=await _shot(photo,"totality",frames)
			if total:
				var peak:=0.
				var ingress:=0.
				for x in range(398,448):
					for y in range(140,196):
						ingress=maxf(ingress,view.get_pixel(x,y).v)
						peak=maxf(peak,total.get_pixel(x,y).v)
				_expect(ingress>.85 and peak>.15 and peak<ingress*.9,"Only refracted limb remains")
		elif destination=="sunset":
			var blue:=view.get_pixel(249,160)
			var amber:=view.get_pixel(545,52)
			_expect(blue.b>blue.r and amber.r>amber.b and view.get_pixel(319,342).v<amber.v,"Blue aureole and dusty sky")
		else:
			var day:=view.get_pixel(320,180)
			_expect(day.v>.15 and view.get_pixel(32,30).v<.04,"Orbital limb against space")
			if destination=="mars":_expect(day.r>day.b,"Iron oxide day side")
			else:
				photo._study.move(Vector2.ZERO,-1.,2.)
				var night:Image=await _shot(photo,"earth-night",frames)
				if night:_expect(night.get_pixel(320,180).v<day.v*.7,"Solar control moves terminator")
	photo.feed(_key(photo._keys[7]),field,field,counter)
	_expect(not photo._film.disable_3d and photo._study==null and photo._camera.global_transform==original,"Return to live view")
	photo.close()
	photo.close()
	photo.free()
	counter.free()
	field.free()
	print("Photo mode failures: ",failed)
	quit(1 if failed else 0)


func _shot(photo:Photo,label:String,frames:String)->Image:
	var previous:=photo._last_file
	photo._capture(Vector2i(640,360))
	for i in 8:
		await process_frame
		if not photo._pending:break
	if previous==photo._last_file or photo._pending:
		_expect(false,label+" PNG export")
		return null
	var image:=Image.load_from_file(photo._last_file)
	if image==null or image.get_size()!=Vector2i(640,360):
		_expect(false,label+" dimensions")
		return null
	if not frames.is_empty():
		var path:=frames.path_join("photo-"+label+".png")
		_expect(not FileAccess.file_exists(path) and image.save_png(path)==OK,"Fresh evidence "+path)
	return image

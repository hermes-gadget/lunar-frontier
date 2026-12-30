extends "res://tests/frontier/render_survey.gd"
## Guarded tools/replay.sh with a fresh LF_PROFILE, LF_CACHE and LF_FRAMES.
## --quality=low --route=home on Vulkan, add --fallback on Compatibility.
## The ordinary survey image is the window including the live visor.
## Each -scene image is the native unmarked 3D source for that presentation.
const Options:=preload("res://scripts/core/options.gd")
var _site:=0
var _point:=Vector3.ZERO
var _source:=Transform3D.IDENTITY
var _draws:=0
var _fallback:=false
var _before:Image

func exercise() -> void:
	if not images:
		printerr("SKIP visor motion needs a rendered window")
		quit(77)
		return
	route="home"
	for arg in OS.get_cmdline_user_args():
		if arg=="--fallback":_fallback=true
		if arg.begins_with("--route=") and arg!="--route=home":
			printerr("Use --route=home for visor motion")
			quit(2)
			return
	await super.exercise()

# Use the physical raster and the native camera's vertical field of view.
# Do not consult the HUD's display camera to compute its expected position.
func _project(pose:Transform3D) -> Vector2:
	var p:=pose.inverse()*_point
	var focal:=.5*root.size.y/tan(deg_to_rad(w.camera.fov)*.5)
	return Vector2(root.size)*.5+Vector2(p.x,-p.y)*focal/(-p.z)


func _pixel(ray:Vector3,centre:Vector2,focal:float)->Vector2:
	return centre+Vector2(ray.x,-ray.y)*focal/(-ray.z)-Vector2(.5,.5)


func _texel(input:Image,p:Vector2)->Color:
	var x:=floori(p.x)
	var y:=floori(p.y)
	var a:=input.get_pixel(x,y).lerp(input.get_pixel(x+1,y),p.x-x)
	var b:=input.get_pixel(x,y+1).lerp(input.get_pixel(x+1,y+1),p.x-x)
	return a.lerp(b,p.y-y)


func _distance(d:Color)->float:
	return maxf(absf(d.r),maxf(absf(d.g),absf(d.b)))


# A marker can be centred despite tearing in the outer lens. On this
# yaw-only shot check the label, door frame and rail independently of the
# flow buffer. Reproject from the halfway camera to each raw colour view.
# Only count pixels on which both original views agree.
func _edges(label:String,window:Image,scene:Image,previous:Transform3D)->void:
	var size:=window.get_size()
	var focal:=.5*size.y/tan(deg_to_rad(w.camera.fov)*.5)
	var centre:=Vector2(size)*.5
	var halfway:=previous.basis.slerp(_source.basis,.5)
	var a:=previous.basis.inverse()*halfway
	var b:=_source.basis.inverse()*halfway
	var clear:=Rect2(Vector2(3.,3.),Vector2(size)-Vector2(6.,6.))
	var step:=maxi(2,roundi(size.y/160.))
	var solid:=0
	var wrong:=0
	for y in range(int(size.y*.31),int(size.y*.70),step):
		for x in range(int(size.x*.644),int(size.x*.955),step):
			var ray:=Vector3(x+.5-centre.x,centre.y-y-.5,-focal)
			var pa:=_pixel(a*ray,centre,focal)
			var pb:=_pixel(b*ray,centre,focal)
			if not clear.has_point(pa) or not clear.has_point(pb):continue
			var l:=_texel(_before,pa)
			var r:=_texel(scene,pb)
			if _distance(l-r)>.047:continue
			solid+=1
			if _distance(window.get_pixel(x,y)-l.lerp(r,.5))>.08:wrong+=1
	print("RAIL ",label," errors ",wrong," of ",solid)
	verify(solid>500 and wrong*100<solid,"Intact moving airlock rail "+label)
	_borders(label,window,scene,a,b,focal)
	_cuff(label,window,scene)


# Above the header and below the offer only one exposure may see the
# turning background. Check each fully covered texel, including corners.
func _borders(label:String,window:Image,scene:Image,a:Basis,b:Basis,focal:float)->void:
	var size:=window.get_size()
	var centre:=Vector2(size)*.5
	var clear:=Rect2(Vector2.ZERO,Vector2(size)-Vector2.ONE)
	var rows:=maxi(1,floori(size.y*.015))
	var solid:=0
	var wrong:=0
	for bottom in [false,true]:
		for row in rows:
			var y:=size.y-1-row if bottom else row
			for x in range(int(.30*size.x) if bottom else 0,int(.70*size.x) if bottom else size.x):
				var ray:=Vector3(x+.5-centre.x,centre.y-y-.5,-focal)
				var pa:=_pixel(a*ray,centre,focal)
				var pb:=_pixel(b*ray,centre,focal)
				var left:=clear.has_point(pa)
				var right:=clear.has_point(pb)
				if not left and not right:continue
				var expected:=_texel(_before,pa) if left else _texel(scene,pb)
				if left and right:
					var other:=_texel(scene,pb)
					if _distance(expected-other)>.047:continue
					expected=expected.lerp(other,.5)
				solid+=1
				if _distance(window.get_pixel(x,y)-expected)>.08:wrong+=1
	print("BORDERS ",label," errors ",wrong," of ",solid)
	verify(solid>500 and wrong*50<solid,"Turning frame edges "+label)


# The glove is close enough to turn with the pilot. Do not compare it
# with the turning background, or assume a fixed animation sample.
func _cuff(label:String,window:Image,scene:Image)->void:
	var size:=window.get_size()
	var wrong:=0
	var solid:=0
	for x in range(ceili(size.x*.847),size.x):
		var edge:=size.y*(454.+(x*960./size.x-812.)*.42)/540.
		for y in range(ceili(edge),size.y):
			var a:=_before.get_pixel(x,y)
			var b:=scene.get_pixel(x,y)
			if _distance(a-b)>.047:continue
			solid+=1
			if _distance(window.get_pixel(x,y)-a.lerp(b,.5))>.08:wrong+=1
	print("CUFF ",label," errors ",wrong," of ",solid)
	verify(solid>500 and wrong*50<solid,"Intact turning glove "+label)


func _pin_pixel() -> Vector2:
	# _markers reserves the existing instrument windows, then draws the
	# map pin before any contacts. The recorded rectangle is in visor units.
	var visor=w.visor
	var index:int=visor._windows.size()
	if not verify(visor._used_markers.size()>index,"Airlock bearing drawn"):return Vector2.ZERO
	var area:Rect2=visor._used_markers[index]
	verify(area.size==Vector2(30.,30.),"First marker is the open bearing")
	return area.get_center()*Vector2(root.size)/visor.span

func _overlay(image:Image,pin:Vector2) -> int:
	var centre:=image.get_size()/2
	var dot_color:=image.get_pixelv(centre)
	verify(dot_color.r>.84 and dot_color.g>.84 and dot_color.b>.8,"White centre reticle on the window")
	var scale:float=root.size.y/w.visor.span.y
	var rim:=image.get_pixelv(centre+Vector2i(floori(3.4*scale),0))
	verify(rim.r<.25 and rim.g<.25 and rim.b<.25,"Dark reticle outline")
	var radius:=ceili(15.*scale)
	var bounds:=Rect2i(Vector2i(pin)-Vector2i.ONE*radius,Vector2i.ONE*(radius*2+1))
	bounds=bounds.intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var amber:=0
	var ink:Color=w.visor.warn
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var c:=image.get_pixel(x,y)
			if absf(c.r-ink.r)<.13 and absf(c.g-ink.g)<.13 and absf(c.b-ink.b)<.13:amber+=1
	verify(amber>=4,"Coloured corners around the airlock bearing")
	return amber

# Sparse horizontal patch matching beside the pin. Check the actual scene
# displacement on the window independently of both camera transforms.
func _shift(scene:Image,window:Image,at:Vector2,dx:float) -> int:
	var step:=maxi(2,roundi(root.size.y*.009))
	var best:=INF
	var shift:=0
	for offset in range(mini(0,floori(dx))-4,maxi(0,ceili(dx))+5):
		var cost:=0.
		for j in range(-11,12):
			for i in range(-11,12):
				if absi(i)<4 and absi(j)<4:continue
				var p:=Vector2i(at)+Vector2i(i,j)*step
				if absi(p.x-root.size.x/2)<step*2 and absi(p.y-root.size.y/2)<step*2:continue
				var d:=window.get_pixelv(p)-scene.get_pixel(p.x-offset,p.y)
				cost+=minf(.4,absf(d.r)+absf(d.g)+absf(d.b))
		if cost<best:
			best=cost
			shift=offset
	return shift

func _sample(label:String,degrees:float,active:bool) -> void:
	await physics_frame
	var before:float=w.actor.yaw
	var move:=InputEventMouseMotion.new()
	move.relative=Vector2(-deg_to_rad(degrees)/w.controls.mouse_gain,0.)
	move.screen_relative=move.relative
	event(move)
	await RenderingServer.frame_post_draw
	verify(absf(wrapf(w.actor.yaw-before-deg_to_rad(degrees),-PI,PI))<.001,"Mouse yaw "+label)
	verify(w._dock==_site and w._target==_site and w.prompt!="","Live airlock offer "+label)
	verify(w.visor.is_visible_in_tree() and root.get_camera_3d()==w.camera,"Live visor and player camera")
	var view=w._optics._presentation
	var live:Transform3D=w.camera.global_transform
	var expected:=_project(live)
	var mid:=false
	var shift:=0
	var image:=root.get_texture().get_image()
	if not verify(image.get_size()==root.size,"Native visor resolution"):return
	if active:
		if not verify(is_instance_valid(view) and view.visible and root.disable_3d,"Motion enabled"):return
		var scene:Image=view._current.get_texture().get_image()
		if not verify(scene.get_size()==root.size,"Native scene resolution"):return
		var previous:=_source
		_source=view._mirror.global_transform
		mid=view.midpoint
		var cut:=label=="cut"
		verify(mid==(label in ["slow-01","slow-03","fast-01","fast-03","resume"]),"Presentation phase "+label)
		var fresh:bool=view.scene_draws==_draws+1
		verify(fresh==(mid or cut),"Alternating sources except on cut "+label)
		if cut:verify(not mid and _source.is_equal_approx(live),"Cut displays the live lens immediately")
		if mid and _before:_edges(label,image,scene,previous)
		_before=scene
		if not fresh:verify(previous.is_equal_approx(_source),"Held scene keeps its own lens")
		_draws=view.scene_draws
		expected=_project(previous.interpolate_with(_source,.5) if mid else _source)
		var dx:=expected.x-_project(_source).x
		if not cut:verify(expected.distance_to(_project(live))>1.,"Moving visor differs from live input "+label)
		var safe:=Rect2(Vector2.ZERO,Vector2(root.size)).grow(-root.size.y*.12-6.)
		if verify(safe.has_point(expected) and safe.has_point(_project(_source)),"Hatch in sampling area"):
			shift=_shift(scene,image,expected,dx)
			verify(absf(shift-dx)<maxf(2.,absf(dx)*.12),"Scene displacement "+str(shift)+" vs "+str(dx)+" px "+label)
		verify(scene.save_png(frames.path_join(label+"-scene.png"))==OK,"Save unmarked scene")
	else:
		_source=live
		verify(not root.disable_3d and not is_instance_valid(view),"Native fallback "+label)
	var actual:=_pin_pixel()
	var error_px:=actual.distance_to(expected)
	var amber:=_overlay(image,actual)
	verify(error_px<.8,"Airlock marker error "+str(error_px)+" px "+label)
	if label=="slow-00" and active:
		verify(actual.distance_to(Vector2(root.size)*.5)<1.,"Reticle centred on held hatch")
	verify(image.save_png(frames.path_join(label+".png"))==OK,"Save native visor")
	var row:={"shot":label,"yaw_delta":degrees,"site":_site,"point":var_to_str(_point),
		"tick":Engine.get_physics_frames()-first_tick,"size":str(root.size),"fov":w.camera.fov,
		"motion":active,"midpoint":mid,"scene_draws":_draws,"source_pose":var_to_str(_source),
		"live_px":_project(live),"source_px":_project(_source),"expected_px":expected,
		"marker_px":actual,"error_px":error_px,"amber_pixels":amber,"scene_shift_x":shift}
	print("VISOR ",JSON.stringify(row))
	samples.store_line(JSON.stringify(row))
	samples.flush()
	count+=1

func _home() -> void:
	if not verify(samples!=null and w.camera.keep_aspect==Camera3D.KEEP_HEIGHT,"Survey log and perspective lens"):return
	_site=w.works.nearest("hearth",w.actor.position)
	if not verify(_site in w.hab.pieces,"Hearth in habitat checkpoint"):return
	var home:Dictionary=w.hab.pieces[_site]
	var approach:Vector3=home.pos+w.hab.turn(Vector3.FORWARD,home.yaw)*10.42
	approach.y=home.pos.y-.225*(10.42-8.6)+.08
	_point=w.hab.lock_center(_site)+Vector3.UP*.4
	await _place(approach,_point,48)
	# Correct for the settled boot height and eye bob via the input path.
	var aim:Vector3=_point-w.camera.global_position
	var align:=InputEventMouseMotion.new()
	align.relative=Vector2(wrapf(w.actor.yaw-atan2(-aim.x,-aim.z),-PI,PI),
		w.actor.pitch-atan2(aim.y,Vector2(aim.x,aim.z).length()))/w.controls.mouse_gain
	align.screen_relative=align.relative
	event(align)
	await wait(2)
	w.pilot.pin=w.works.site_pin(_site)
	var pin:Dictionary=w.works.walk_pin(w.pilot.pin,w.actor.position)
	if not verify(pin.get("hatch",false) and w.hab.lock_control(_site,w.actor.position).enabled,"Actionable airlock pin between the rails"):return
	var prefs=shell.options
	if not verify(prefs.generator()==0 and prefs.allows("frame_gen")!=_fallback,"Fresh profile and requested renderer"):return
	# Resolve the request through the same device gates as Apply, keeping
	# the real preferences object and persistent settings unchanged.
	var options:=Options.new()
	options.device=prefs.device
	options.native=prefs.native
	options.renderer=prefs.renderer
	options.data=prefs.data.merged({"frame_gen":1},true)
	var mode:int=options.generator()
	if not verify(mode==(0 if _fallback else 1),"Resolve Motion 2× request"):return
	options.world_effects(w)
	await physics_frame
	_settle_tiles()
	RenderingServer.render_loop_enabled=true
	for i in 8:
		await RenderingServer.frame_post_draw
		if _fallback:break
		var history=w._optics._presentation
		if is_instance_valid(history) and history.midpoint and history.generated>=2:break
	var view=w._optics._presentation
	if not _fallback:
		if not verify(is_instance_valid(view) and view.midpoint,"Warm motion history"):
			RenderingServer.render_loop_enabled=false
			prefs.world_effects(w)
			return
		_source=view._mirror.global_transform
		_draws=view.scene_draws
	for i in 4:await _sample("slow-%02d"%i,.45,not _fallback)
	for i in 4:await _sample("fast-%02d"%i,-3.5,not _fallback)
	# Cut while the following presentation would ordinarily hold its source.
	await _sample("cut",23.,not _fallback)
	await _sample("held",-3.,not _fallback)
	await _sample("resume",-3.,not _fallback)
	await physics_frame
	prefs.world_effects(w)
	await RenderingServer.frame_post_draw
	await _sample("native",-2.,false)
	RenderingServer.render_loop_enabled=false
	verify(count==12,"Complete visor sequence")

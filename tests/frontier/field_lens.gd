extends SceneTree
## Headless checks the camera transition rules. A Vulkan display also
## resolves a moving striped test card and verifies an untouched HUD.
const Lens:=preload("res://scripts/world/field_lens.gd")
const Settings:=preload("res://scripts/core/options.gd")
var errors:=0
var output:=""
var camera:=Camera3D.new()
var lens:=Lens.new()


class Field extends Node:
	var lighting:Node
	var camera:Camera3D


func _initialize()->void:
	_check.call_deferred()


func expect(condition:bool,label:String)->void:
	if condition:return
	printerr("FAIL ",label)
	errors+=1


func _card()->void:
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color.BLACK
	camera.fov=90.
	camera.make_current()
	root.scaling_3d_scale=1.
	root.use_taa=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	var material:=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded;
void fragment() { ALBEDO=vec3(step(.5,fract(UV.x*48.))); }
"""
	material.shader=shader
	var card:=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(12.,3.)
	card.mesh=plane
	card.material_override=material
	card.position.z=-2.
	root.add_child(card)
	var tile:=ColorRect.new()
	tile.color=Color.GREEN
	root.add_child(tile)
	# The canvas uses logical coordinates. Anchor the HUD over the
	# moving bars so it covers the same portion of any window.
	tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.anchor_left=1./16.
	tile.anchor_right=1./8.
	tile.anchor_top=1./4.
	tile.anchor_bottom=5./16.


func _read(label:String)->float:
	var image:=root.get_texture().get_image()
	if not image:
		expect(false,label+" frame readback")
		return -1.
	if not output.is_empty():
		expect(image.save_png(output.path_join(label+".png"))==OK,"Save "+label)
	var y:=image.get_height()/2
	var pixels:=image.get_width()
	var hud_y:=roundi(image.get_height()*9./32.)
	var green:=0
	for x in range(pixels/4):
		var rgb:=image.get_pixel(x,hud_y)
		if rgb.g>.97 and rgb.r<.01 and rgb.b<.01:green+=1
	expect(absi(green-roundi(pixels/16.))<=1,"HUD remains native "+label+" · "+str(green)+" green pixels")
	var mid:=0
	for x in range(pixels/4,pixels*3/4):
		var sample:=image.get_pixel(x,y).r
		if sample>.07 and sample<.93:mid+=1
	var fraction:=2.*mid/pixels
	print("SHUTTER ",label," grey fraction ",fraction)
	return fraction


func _check_stack()->void:
	# Exercise the real stack replacement without submitting a ray job.
	var field:=Field.new()
	root.add_child(field)
	field.lighting=field
	field.camera=camera
	var base:=Compositor.new()
	var contacts:=preload("res://scripts/world/near_contacts.gd").new()
	base.compositor_effects=[contacts]
	camera.compositor=base
	lens.configure(camera,{"shutter":1})
	for angle in [2,0,4,3,0]:
		var solar:=preload("res://scripts/world/solar_visibility.gd").new()
		solar.start(field,1)
		lens.tick(null,0.)
		lens.configure(camera,{"shutter":angle})
		solar.free()
		expect(camera.compositor==base,"Restore the pilot lens")
		var effects:=base.compositor_effects
		expect(effects.count(contacts)==1 and effects.size()==1+int(angle>0),"Retire inactive shutter and preserve contacts")
		if angle>0:expect(lens._shutter in effects,"New shutter survives removal of the ray pass")
	camera.compositor=null
	field.free()


func _check()->void:
	var origin:=Transform3D.IDENTITY
	expect(not Lens.Shutter.cut(origin,origin,1.,1.),"No cut at rest")
	expect(not Lens.Shutter.cut(origin,origin.translated(Vector3(.15,0.,.04)),1.,1.01),"Continuous dolly")
	expect(Lens.Shutter.cut(origin,origin.translated(Vector3(0.,0.,3.)),1.,1.),"Teleport")
	expect(Lens.Shutter.cut(origin,origin.rotated(Vector3.UP,.37),1.,1.),"Snap turn")
	expect(Lens.Shutter.cut(origin,origin,1.,1.22),"Change lens")
	root.add_child(camera)
	root.add_child(lens)
	lens.configure(camera,{})
	expect(not lens._shutter and not lens._iris and not camera.attributes,"No buffers on default settings")
	_check_stack()
	if DisplayServer.get_name()!="headless":
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--frames="):output=arg.trim_prefix("--frames=")
		var prefs:=Settings.new()
		prefs.load_player(true)
		if not prefs.allows("shutter"):
			expect(not prefs.native or not prefs.device.shutter,"Unsupported renderer is locked")
		else:
			_card()
			RenderingServer.render_loop_enabled=true
			for i in 5:await RenderingServer.frame_post_draw
			var base:=_read("native")
			lens.configure(camera,{"shutter":4})
			expect(camera.compositor!=null,"Install sensor")
			for i in 4:await RenderingServer.frame_post_draw
			var rest:=_read("rest")
			for i in 5:
				await process_frame
				camera.position.x+=.25
				await RenderingServer.frame_post_draw
			var sweep:=_read("dolly")
			expect(absf(base-rest)<.02 and sweep>rest+.18,"Resolved 180 degree shutter in motion")
			await process_frame
			camera.position.x=-1.25
			await RenderingServer.frame_post_draw
			var hard:=_read("cut")
			expect(absf(hard-base)<.04,"A cut has no smear")
			# Replace the active compositor as the trace pass would,
			# switch shutter angle, then restore the original stack.
			var prior:=camera.compositor
			camera.compositor=Compositor.new()
			camera.compositor.compositor_effects=prior.compositor_effects
			lens.configure(camera,{"shutter":2})
			camera.compositor=prior
			lens.tick(null,0.)
			expect(lens._shutter in prior.compositor_effects,"Reinstall shutter when the solar pass retires")
			lens.configure(camera,{"focus":2})
			expect(camera.compositor==null and lens._focus.dof_blur_far_enabled,"Release shutter, enable defocus")
			lens.configure(camera,{})
			expect(camera.attributes==null,"Release defocus")
			await RenderingServer.frame_post_draw
	lens.free()
	camera.free()
	print("Camera lens ",errors," failures")
	quit(int(errors>0))

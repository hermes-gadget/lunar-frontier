extends "res://tests/frontier/render_survey.gd"
## Compare one optical pass at a time in an actual expedition. This pauses the
## colony only at the selected pose. For moving views or a full gameplay frame
## distribution use render_survey.gd itself. No readbacks inside the timers.
## Example arguments after tools/replay.sh's output path
## --quality=ultra --route=works --shots=press --warm=16 --measure=12
## --variants=stock,no-ssr,no-ssil,no-ao,no-contact,no-pcss,no-glow,stock-end
## --solar-offset=0.32 moves only this diagnostic's light to a later phase.
## The arrival ridge can shadow the entire local field, including the rover.
const PASSES := {
	"stock":{}, "stock-end":{}, "no-ao":{"ao":0}, "no-ssil":{"indirect":0},
	"no-ssr":{"reflection":0}, "half-ssr":{}, "no-ridge":{"ridge_light":false},
	"no-afterlight":{"afterlight":false}, "no-earthshine":{},
	"no-contact":{"contact":false},
	"no-glow":{"bloom":false}, "no-probe":{"cabin_reflections":false},
	"no-pcss":{}, "low-atlas":{"shadow":1}, "mid-atlas":{"shadow":2},
	"ray":{"sun_trace":1}, "disc4":{"sun_trace":2}, "disc12":{"sun_trace":3},
	"bounce":{"sun_trace":2,"trace_bounce":true}, "mirror":{"sun_trace":2,"trace_reflection":true},
	"returns":{"sun_trace":2,"trace_bounce":true,"trace_reflection":true},
	"solar-east":{"sun_trace":2}, "solar-west":{"sun_trace":2},
	"high-atlas":{"shadow":3}, "no-sun-map":{"shadow":0},
	"no-aniso":{"aniso":0}, "no-aa":{"antialias":0,"upscale":0},
	"fxaa":{"antialias":1,"upscale":0}, "smaa":{"antialias":2,"upscale":0},
	"taa":{"antialias":3,"upscale":0}, "msaa2":{"antialias":4,"upscale":0},
	"msaa4":{"antialias":5,"upscale":0}, "msaa8":{"antialias":6,"upscale":0},
	"bilinear":{"upscale":0,"scale":75}, "fsr1":{"upscale":1,"scale":75},
	"fsr2":{"upscale":2,"scale":75}, "native-fsr2":{"upscale":2,"scale":100},
	"super":{"upscale":0,"scale":125}, "no-deband":{"deband":false},
	"low-dust":{"relief":0}, "medium-dust":{"relief":1}, "high-dust":{"relief":2},
	"low-rocks":{"debris":0}, "bilinear-aa":{"upscale":0,"scale":75,"antialias":1},
	"native":{"upscale":0,"scale":100}, "native-msaa":{"upscale":0,"scale":100,"antialias":4},
	"flat-mip":{}, "linear":{}, "filmic":{}, "aces":{}, "agx":{}
}

func _pass(id:String, original:Dictionary) -> void:
	var prefs=shell.options
	prefs.data=original.merged(PASSES[id],true)
	prefs.render(root)
	w._optics.configure(w.lighting,prefs.data,prefs.native)
	w._optics.tick(w,0.)
	# Measure only the material work. Preserve mesh density, collision,
	# camera and instance counts across the dust and rock comparisons.
	w.geo.material.set_shader_parameter("surface_detail",prefs.data.relief)
	w.geo.rock_material.set_shader_parameter("surface_detail",prefs.data.debris)
	var env:Environment=w.lighting.env
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	match id:
		"no-earthshine":w.lighting.earthshine.hide()
		"half-ssr":RenderingServer.environment_set_ssr_half_size(true)
		"no-pcss":w.lighting.sun.light_angular_distance=0.
		"flat-mip":root.texture_mipmap_bias=0.
		"linear":env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
		"filmic":env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		"aces":env.tonemap_mode=Environment.TONE_MAPPER_ACES

func _take(label:String, _length:=1, _stride:=1) -> void:
	await physics_frame
	_settle_tiles()
	if not _selected(label):
		await wait(warm+(_length-1)*_stride)
		return
	if not verify(images and shots.size()==1 and measure>0,"Supply --shots=<one> and --measure=<frames>"):return
	var ids:Array=["stock","no-ao","no-contact","no-glow","stock-end"]
	var solar_offset:=0.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--variants="):ids=Array(arg.get_slice("=",1).split(",",false))
		if arg.begins_with("--solar-offset="):
			var input:String=arg.get_slice("=",1)
			if not verify(input.is_valid_float() and absf(float(input))<=1.,"Choose a solar offset within one cycle"):return
			solar_offset=float(input)
	var used:={}
	for id:String in ids:
		if not verify(id in PASSES and not used.has(id),"Unknown or repeated variant "+id):return
		used[id]=true
	var recorder:=Record.new()
	if not verify(recorder.begin(root,shell.options,true,ids),recorder.error):return
	recorder.report.route="paused_"+route+"_"+label
	var original:Dictionary=shell.options.data.duplicate()
	var started:float=w.elapsed
	var phase:float=fposmod(started,w.SunCycle)/w.SunCycle
	var sun_before:Image
	paused=true
	RenderingServer.render_loop_enabled=true
	for id:String in ids:
		# Diagnostic only. Move the physical light over the same station
		# without touching the colony clock, sun cache or power model.
		var delta:=.125 if id=="solar-east" else -.125 if id=="solar-west" else 0.
		w.lighting.set_phase(phase+solar_offset+delta)
		w.geo._geology.follow(w.actor.position,w.camera.position)
		_pass(id,original)
		for i in warm:await RenderingServer.frame_post_draw
		var before:=_pipelines()
		var contacts:int=w.lighting.contacts.submissions
		var tracing:bool=prefs_trace(id)>0 and is_instance_valid(w._optics._solar)
		var completed:int=w._optics._solar.dispatches if tracing else 0
		var gathered:int=w._optics._solar.secondary_dispatches if tracing else 0
		recorder.open_scene(id)
		for i in measure:
			await RenderingServer.frame_post_draw
			recorder.frame()
		verify(recorder.close_scene({"time":w.elapsed,"sun_offset":solar_offset+delta,"changes":PASSES[id],
			"pipelines_before":before,"pipelines_after":_pipelines()}),recorder.error)
		_readback(label+"-"+id)
		if route=="surface" and label in ["opening","vista","sun","ore","crystal","disc"]:
			var steps:int=w.lighting.contacts.submissions-contacts
			verify((steps>0)==w.lighting.contacts.enabled and not w.lighting.sun.shadow_contact_shadows_allow,
				"Only the requested near contacts run on "+id)
			print("NEAR_CONTACT ",id," ",steps)
		if prefs_trace(id)>0:
			var solar=w._optics._solar
			if verify(is_instance_valid(solar),"Ray tracing pipeline supported"):
				verify(not solar.failed and solar.rays==[0,1,4,12][prefs_trace(id)] and solar.dispatches-completed>=measure,
					"Ray-traced sun dispatch")
				print("SUN_TRACE ",id," ",solar.dispatches," ",JSON.stringify(solar.stats))
				if id in ["bounce","mirror","returns"]:_check_returns(solar,label,id,gathered)
				if verify(solar._texture!=null,"Bind the ray result to real materials"):
					var mask:Image=solar._texture.get_image()
					if verify(mask!=null and not mask.is_empty(),"Read the visibility field"):
						DirAccess.make_dir_recursive_absolute(frames.path_join("buffers"))
						verify(mask.save_png(frames.path_join("buffers/"+label+"-"+id+".png"))==OK,
							"Record the visibility field")
						if id in ["solar-east","solar-west"]:
							var light_pixels:=mask.get_data()
							verify(light_pixels.has(0) and light_pixels.has(255),"Blocked and clear sunlight")
							if sun_before:
								var original_pixels:=sun_before.get_data()
								var changed:=0
								for pixel in range(0,light_pixels.size(),31):
									if absi(light_pixels[pixel]-original_pixels[pixel])>=96:changed+=1
								verify(changed*31>light_pixels.size()*.003,"Sun motion shifts the actual ray hits")
							sun_before=mask
		verify(started==w.elapsed,"Clock held for "+id)
		await process_frame
	RenderingServer.render_loop_enabled=false
	w.lighting.set_phase(phase)
	w.geo._geology.follow(w.actor.position,w.camera.position)
	_pass("stock",original)
	paused=false
	verify(recorder.finish(true),recorder.error)

func prefs_trace(id:String) -> int:
	return PASSES[id].get("sun_trace",0)


func _check_returns(solar:Node,label:String,id:String,gathered:int) -> void:
	if not verify(not solar.secondary_failed and solar.secondary_dispatches-gathered>=measure
			and solar._indirect_texture!=null,"Secondary rays on the current scene"):return
	var env:Environment=w.lighting.env
	var data:Dictionary=shell.options.data
	verify(env.ssil_enabled==(data.indirect>0 and not solar.bounce)
		and env.ssr_enabled==(data.reflection>0 and not solar.reflection),"Independent screen-space fallback")
	var both:Image=solar._indirect_texture.get_image()
	if not verify(both!=null and not both.is_empty(),"Read both traced returns"):return
	var half:=both.get_width()/2
	DirAccess.make_dir_recursive_absolute(frames.path_join("buffers"))
	for side in 2:
		var enabled:bool=solar.bounce if side==0 else solar.reflection
		var lobe:="diffuse" if side==0 else "reflected"
		var field:=both.get_region(Rect2i(half*side,0,half,both.get_height()))
		var visible:=0
		var peak:=0.
		for y in field.get_height():
			for x in half:
				var rgb:=field.get_pixel(x,y)
				var value:=maxf(rgb.r,maxf(rgb.g,rgb.b))
				if value>.0001:visible+=1
				peak=maxf(peak,value)
		verify((visible>0)==enabled and is_finite(peak),lobe+" radiance reaches the real view only when requested")
		print("SECONDARY ",id," ",lobe," ",visible," pixels peak ",peak)
		if enabled:
			field.convert(Image.FORMAT_RGB8)
			verify(field.save_png(frames.path_join("buffers/"+label+"-"+id+"-"+lobe+".png"))==OK,
				"Record linear "+lobe+" radiance")

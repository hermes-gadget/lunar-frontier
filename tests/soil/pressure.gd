extends "res://tests/visual/flight.gd"
const Maps:=preload("res://scripts/world/impressions.gd")
var field:=preload("res://scripts/world/region.gd").new()
var plane:=preload("res://scripts/world/terrain.gd").new()
var sun:=preload("res://scripts/world/lighting.gd").new()
var atlas:=Maps.new()
var eye:=Camera3D.new()


func view(label:String,p:Vector3,target:Vector3) -> void:
	eye.position=p
	eye.look_at(target)
	eye.reset_physics_interpolation()
	await tick(4)
	capture(label)


func verify_tread(map:Image,x:float,pitch:float) -> void:
	var ppm:=atlas.fine.pixels/atlas.fine.width
	var cx:=int(map.get_width()*.5+(x+.085)*ppm)
	var last:=-1
	var cycles:=0
	var mean:=0.
	var latest:=false
	for z in range(int(map.get_height()*.30),int(map.get_height()*.70)):
		var sample:=map.get_pixel(cx,z)
		var on:=sample.r>.63
		if sample.a<.96:
			fail("Gap in a continuous tyre strip")
			return
		if on and not latest:
			if last>=0:
				mean+=z-last
				cycles+=1
			last=z
		latest=on
	if cycles<22:
		fail("Individual ribs unresolved on "+str(x))
		return
	var measured:=mean/cycles/ppm
	print("Pitch ",pitch,"   measured ",measured," m  over ",cycles," ribs")
	if absf(pitch-measured)>.0012:fail("Wrong cleat spacing")


func _run() -> void:
	var level:=3
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			out=arg.trim_prefix("--frames=")
			captures=DisplayServer.get_name()!="headless"
		if arg.begins_with("--detail="):level=int(arg.trim_prefix("--detail="))
	if not field.read() or not captures:
		quit(1)
		return
	root.use_taa=false
	root.add_child(eye)
	eye.current=true
	eye.fov=42.
	eye.near=.035
	root.add_child(plane)
	plane.setup(field,2)
	root.add_child(sun)
	sun.setup(plane.material,2)
	sun.set_phase(0.)
	plane.follow(Vector3.ZERO,Vector3.ZERO)
	root.add_child(atlas)
	atlas.setup(plane.material,level)
	for i in range(-4,5):
		var side:=-1 if i%2==0 else 1
		var boot:=Transform2D(Vector2(.227,0.),Vector2(0.,.382),Vector2(.127*side,.65*i))
		atlas.stamp(boot,Color(0.,float(side),1.,1.))
	for i in 50:
		for k in [1,2]:
			var x:=-.9 if k==1 else .98
			var gap:=.122718 if k==1 else .145351
			var width:=.556 if k==1 else .683
			var stamp:=Transform2D(Vector2(width,0.),Vector2(0.,.42),Vector2(x,(25.-i)*.412))
			atlas.stamp(stamp,Color(k,fposmod((stamp.origin.y-.21)/gap,1.),.42,1.))
	atlas.update(Vector2.ZERO)
	await view("field",Vector3(.2,2.24,1.15),Vector3.ZERO)
	var map:=atlas.fine.pane.get_texture().get_image()
	map.save_png(out.path_join("map.png"))
	var rect:=map.get_used_rect()
	print("Contact ",rect,"   ",map.get_size())
	if rect.size.x<20 or rect.size.y<20:fail("No track data in fine texture")
	verify_tread(map,-.9,TAU*.625/32.)
	verify_tread(map,.98,TAU*.694/30.)
	var wide:=atlas.broad.pane.get_texture().get_image()
	if wide.get_used_rect().size.y<90:fail("Missing broad map coverage")
	for i in 20:atlas.update(Vector2(.09,0.))
	if atlas.fine.passes!=1 or atlas.broad.passes!=1:fail("Stationary buffers redrawn")
	await view("boot",Vector3(.21,.51,.35),Vector3(-.123,0.,0.))
	await view("kestrel",Vector3(-.61,.58,.8),Vector3(-.9,0.,0.))
	await view("tern",Vector3(.78,.33,.79),Vector3(.98,0.,0.))
	atlas.update(Vector2(1.7,-1.))
	await view("move",Vector3(.2,2.24,1.15),Vector3.ZERO)
	var moved:=atlas.fine.pane.get_texture().get_image()
	var d:=Vector2i((atlas.fine.focus*atlas.fine.pixels/atlas.fine.width).round())
	if atlas.fine.passes!=2 or atlas.broad.passes!=1:fail("Move only the fine sheet")
	var sampling:=0.
	var probes:=0
	for y in range(map.get_height()/2-160,map.get_height()/2+160,2):
		for x in range(map.get_width()/2-120,map.get_width()/2+120,2):
			var a:=map.get_pixel(x,y)
			if a.a<.1:continue
			var b:=moved.get_pixel(x-d.x,y-d.y)
			sampling+=absf(a.r-b.r)
			probes+=1
	print("World stability ",sampling/maxi(probes,1),"   touched probes ",probes)
	if probes<200 or sampling/maxi(probes,1)>.015:fail("Contact drift on recenter")
	atlas.set_detail(0)
	await view("off",Vector3(.2,2.24,1.15),Vector3.ZERO)
	print("Pressure map. Errors ",failed)
	quit(int(failed>0))

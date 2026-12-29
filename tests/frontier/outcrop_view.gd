extends "res://tests/frontier/first_light.gd"
## Review live deposits with an independent inspection camera. Only the camera
## leaves the landing district. The expedition and survey are unmodified.
const Rocks=preload("res://scripts/frontier/geo/outcrops.gd")

func capture(_label:String):pass

func verify_palette(w:Node):
	var minerals:={}
	for d:Dictionary in w.geo.deposits:
		if d.kind!="expedition" and d.item not in ["instrument","log"]:minerals[d.item]=true
	for item:String in minerals:
		verify(Rocks.TONES.has(item) and Rocks.PHASE.has(item),"Finish for "+item)
	var rocks:Rocks=w.geo._geology
	var d:Dictionary=w.geo.deposits[0]
	var center:=Vector2(d.pos.x,d.pos.z)
	var first:={}
	var replay:={}
	rocks._ore(center,first,{})
	rocks._ore(center,replay,{})
	verify(not first.is_empty() and first==replay,"Repeatable positions and mineral finish")
	for probe in w.geo.survey.Probes.SITES.values():
		var hit:Dictionary=w.geo.survey.catalog[probe.id]
		var known:={}
		rocks._ore(Vector2(hit.pos.x,hit.pos.z),{},known)
		verify(known.has(hit.id) and rocks._finder[hit.id].name==probe.title,"Physical expedition find "+hit.item)

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	var w:Node=shell.world
	w.set_physics_process(false)
	w.visor.hide()
	w.hands.hide()
	w.lower.hide()
	var cam:=Camera3D.new()
	w.add_child(cam)
	cam.current=true
	cam.near=.043
	cam.far=18500.
	cam.fov=52.
	var detailed:="--inspection" in OS.get_cmdline_user_args()
	var lamp:SpotLight3D=w.lamp.duplicate()
	cam.add_child(lamp)
	lamp.visible=false
	print("Review profile ",w.quality," viewport ",root.size)
	var before:Dictionary=w.geo.snapshot().duplicate(true)
	verify_palette(w)
	var targets=["ore","sample","silica","crystal","inclusion","instrument","log","ice","frost"]
	if "--frost" in OS.get_cmdline_user_args():targets=["frost"]
	if "--short" in OS.get_cmdline_user_args():targets=["ore","sample","crystal","instrument"]
	if "--cases" in OS.get_cmdline_user_args():targets=["instrument","log"]
	if "--strata" in OS.get_cmdline_user_args():targets=["ice","crystal","inclusion","silica"]
	for name:String in targets:
		var d:Dictionary={}
		for deposit:Dictionary in w.geo.deposits:
			if deposit.item!=("ore" if name=="sample" else name):continue
			if deposit.kind!=("frost" if name=="frost" else "sample" if name=="sample" else "rare" if name in ["crystal","inclusion","instrument","log"] else "seam"):continue
			if deposit.depth>1.:continue
			if "--sunlit" in OS.get_cmdline_user_args() and not w.geo.sun_visible(deposit.pos+Vector3.UP*.36,w.lighting.direction):continue
			d=deposit
			break
		if not verify(not d.is_empty(),"Survey return for "+name):continue
		print("Deposit ",name,"  ",d.id,"  sun ",w.geo.sun_visible(d.pos+Vector3.UP*.36,w.lighting.direction))
		var axis:Vector3=w.lighting.direction
		axis.y=0.
		axis=axis.normalized().rotated(Vector3.UP,.81)
		var far:bool=d.kind=="seam"
		var close:bool=name in ["instrument","log"]
		var tall:bool=name in ["crystal","inclusion"]
		var pos:Vector3=d.pos+axis*(5.4 if far else 1.5 if close else 2.1 if tall else 1.55)
		pos.y=maxf(w.geo.height(pos.x,pos.z)+.45,d.pos.y+(1.8 if far else .91 if close else 1.27))
		cam.position=pos
		cam.look_at(d.pos+Vector3.UP*(.58 if tall or name=="instrument" else .34 if far or close else .26))
		w.geo.follow(w.actor.position,pos)
		# Let terrain jobs publish before taking a frame.
		for t in 500:
			w.geo._surface._drain()
			if t>=5 and w.geo._surface._tasks.is_empty():break
			await process_frame
			w.geo.follow(w.actor.position,pos)
		if images:
			RenderingServer.render_loop_enabled=true
			if w.quality>=2:await RenderingServer.frame_post_draw
			await super.capture(name)
			if detailed and name in ["inclusion","log","ice"]:
				# Compare the deposit's opposite face with the actual EVA light.
				var other:Vector3=d.pos-axis*(3.7 if far else 2.1 if tall else 1.25)
				other.y=maxf(w.geo.height(other.x,other.z)+.55,d.pos.y+(1.66 if far else 1.21))
				cam.position=other
				cam.look_at(d.pos+Vector3.UP*(.48 if close or tall else .26))
				lamp.visible=true
				await super.capture(name+"-lamp")
				lamp.visible=false
			RenderingServer.render_loop_enabled=false
	verify(w.geo.snapshot()==before,"Camera streaming preserves survey, seed and excavation")
	finish()

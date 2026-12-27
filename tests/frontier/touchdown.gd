extends "res://tests/frontier/first_light.gd"
## A cold start with the full, unskipped descent. Inspect the physical
## model at every tick, including the first two seconds on the ground.
const Flight:=preload("res://scripts/frontier/play/arrival.gd")
var w:Node
var snapshots:={}
var landing:=0

func capture(label:String):
	if label!="02-descent":return
	w=shell.world
	await fly()

func expose(label:String):
	if not images:return
	RenderingServer.render_loop_enabled=true
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func bells(effect:Node):
	# Independently sample the four circular rims from Nadir's actual hull.
	var hull:Mesh=w._mesh.Nadir
	var rims:PackedVector3Array=[]
	for i in hull.get_surface_count():
		var points:PackedVector3Array=hull.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in points:
			if absf(v.y-.168)<.001:rims.append(v)
	verify(effect.outlets.size()==4,"Four engine outlets")
	for jet in effect.outlets.values():
		var hits:=0
		for v in rims:
			if absf(v.distance_to(jet.field.position)-.243)<.001:hits+=1
		verify(hits>=30,"Jet centred on the matching metal lip")
		verify(jet.field.basis.z.normalized().dot(Vector3.DOWN)>.999,"Thrust upwards")
		verify(absf(jet.field.scale.z-.223)<.0001,"Exit radius follows the inner cone")

func grains(effect:Node):
	effect.configure(0)
	verify(not effect._grains.visible,"Particles off before the ground pass")
	effect.configure(1)
	verify(effect.packets.size()==320,"Low setting keeps a thin spray")
	effect.configure(4)
	verify(effect.packets.size()==1760,"Full particle count")
	var error:=0.
	for grain in effect.packets:
		var end:Vector3=effect._at(grain.start,grain.velocity,grain.duration)
		error=maxf(error,absf(end.y-effect._floor_at(end)-grain.radius))
		verify(grain.birth>=0. and grain.birth<=Flight.CONTACT-Flight.SPRAY_START,"No grains leave after shutdown")
		verify(grain.start.slide(Vector3.UP).dot(grain.velocity)>0.,"Radial ejection")
	print("Maximum grain contact error   %.5f m"%error)
	verify(error<.006,"All grains meet sampled terrain")
	effect.configure(w.particles)

func fly():
	var effect=w.arrival
	if not verify(is_instance_valid(effect),"Cold landing"):return
	w.milestone.connect(func(id):landing+=int(id=="arrival"))
	bells(effect)
	grains(effect)
	var reserve:float=w.pilot.reserve
	var was:Vector3=w.pod.position
	var previous:float=w.descent
	var saw_spray:=false
	var burns:=0
	var hold:=0
	var desired:float=w.actor.view_motion
	var still:=Vector3.ZERO
	var stable:=true
	var marks:=[10.8,7.8,5.,2.9,2.27,1.5,.16]
	var sample:=0
	while w.descent>0. and burns+hold<720:
		var air:bool=w.descent>Flight.HOLD
		if air:burns+=1
		else:hold+=1
		var dt:float=previous-w.descent
		var change:float=(Flight.velocity(w.descent)+Flight.velocity(previous))*.5*dt
		verify(absf(was.y-w.pod.position.y-change)<.001,"Smooth braking to zero")
		verify(w.camera.global_position.y-w.geo.bed.top(w.camera.position.x,w.camera.position.z)>.5,"Camera clearance")
		var attached:=true
		for jet in effect.outlets.values():
			var offset:Vector3=jet.field.global_position-w.pod.global_position
			if offset.distance_to(jet.field.position)>.001 or jet.field.visible!=air or jet.lamp.visible!=air:attached=false
		verify(attached,"Jets follow the bell lips and shut down on contact")
		if effect._grains.visible:saw_spray=true
		if burns==40:w.actor.view_motion=0.
		if burns==45:still=w.camera.position-w.pod.position
		if burns>45 and burns<90:
			stable=stable and still.distance_to(w.camera.position-w.pod.position)<.001
		if burns==90:w.actor.view_motion=desired
		if sample<marks.size() and w.descent<=marks[sample]:
			snapshots[sample]=w.snapshot().descent
			await expose("pass-%02d"%sample)
			sample+=1
		elif air and w.descent<2.55 and not snapshots.has(10):
			snapshots[10]=true
			effect.configure(0)
			verify(not effect._grains.visible and effect._bank.visible,"Density control acts immediately and keeps the engines")
			effect.configure(w.particles)
		previous=w.descent
		was=w.pod.position
		await wait()
	verify(stable,"Fixed framing with camera motion disabled")
	verify(burns>520 and hold>100,"Braking and stationary hold")
	verify(saw_spray,"Last metres throw regolith")
	verify(snapshots.size()==8,"Continued recording to shutdown")
	verify(w._touchdown and w.pod.position==w.geo.spawn,"Pod at rest")
	verify(absf(reserve-w.pilot.reserve)<.01,"No EVA drain in the pod")
	verify(landing==1 and w.arrival==null,"One unseat and cleanup")
	verify(is_equal_approx(w.fov,w.camera.fov),"First person FOV restored")
	await wait(4)
	verify(not is_instance_valid(effect),"Descent effects freed")
	await expose("pass-07")

func exercise():
	RenderingServer.render_loop_enabled=false
	seed(48211)
	await cold()
	if await fresh():
		verify(w.descent==0. and not w.actor.comfortable and w.works.sites.is_empty(),"Alone outside the inert pod")
		await tap(KEY_G)
		verify(w.returns.size()==3,"Survey from the landing bench")
	finish()

extends "res://tests/visual/quarters.gd"
## Accelerate only the clock in the populated three-room fixture. Observe
## contact, hatch clearance, station occupancy and continuity over four shifts.
const Seal:=preload("res://scripts/sim/pressure.gd")
const Watch:=preload("res://scripts/crew/watch.gd")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	while root_app.loading:await tick(2)
	game=root_app.world
	await tick(8)
	home=install("hearth",Vector3(17.,0.,-8.))
	base=game.yard.units[home].position
	bunks=install("crew_wing",base+Vector3.BACK*9.9)
	lab=install("workshop",base+Vector3.BACK*20.)
	var pv1:=install("solar",Vector3(99,0,-76),Grid.face_sun(0.))
	var pv2:=install("solar",Vector3(101,0,-84),Grid.face_sun(180.))
	var bank:=install("battery",Vector3(87,0,-79))
	if failed:
		await root_app.shutdown(1)
		return
	for linked:Array in [[pv1,pv2],[home,pv1],[bank,pv1]]:
		check(game.yard.wire(linked[0],linked[1])>0,"Power feed")
	await tick(7)
	game.set_physics_process(false)
	game.actor.warp(base+Vector3(.2,.92,17.05),PI)
	await tick(3)
	var visitor:Vector3=game.actor.position
	var observer:=visitor+Vector3.UP*1.62
	var on_duty:={}
	var seated:={}
	var transitions:={}
	var previous:={}
	var nearest:=INF
	var incident:=""
	var largest:=0.
	var hatch:=1.
	var maximum:=0
	var assembly:=true
	var nearest_to_console:=INF
	for i in range(60*515):
		var dt:=1./60.
		game.yard.tick(dt)
		game.crew.advance(dt,observer,visitor)
		game._crew_stores(dt)
		game.camp.update(dt,observer,visitor)
		var lab_staff:=0
		var group:Array=game.crew.team
		for member:Watch in group:
			if not member.actor.visible:continue
			var at:=member.actor.position-base
			if previous.has(member.index):
				var delta:=at.distance_to(previous[member.index])
				largest=maxf(largest,delta)
			previous[member.index]=at
			if member.at_desk:seated[member.index]=true
			if member.activity==Watch.JOBS[member.index]:
				if transitions.get(member.index,"")!=member.activity:
					on_duty[member.index]=on_duty.get(member.index,0)+1
				lab_staff+=1
				nearest_to_console=minf(nearest_to_console,absf(at.x))
			if transitions.get(member.index,"")!=member.activity:
				transitions[member.index]=member.activity
				if i<8500:print("%.2f  "%(i/60.),member.call_name,"  ",member.activity,"  ",at)
			if absf(at.z-4.75)<.42:hatch=minf(hatch,game.yard.units[home].lock.rear)
			if absf(at.z-14.75)<.42:hatch=minf(hatch,game.yard.units[bunks].lock.rear)
			var doors:Dictionary=game.yard.units[home].lock
			if absf(at.z-Seal.OUTER)<.43:hatch=minf(hatch,doors.outer)
			if absf(at.z-Seal.INNER)<.43:hatch=minf(hatch,doors.inner)
			for other:Watch in group:
				if other.index>=member.index or not other.actor.visible:continue
				var gap:=other.actor.position.distance_to(member.actor.position)
				if gap<nearest:
					nearest=gap
					incident="%.2f  "%(i/60.)+member.activity+" / "+other.activity+" "+str(at)+" "+str(other.actor.position-base)
		if lab_staff>maximum:
			maximum=lab_staff
			if assembly and maximum>=2 and captures:
				assembly=false
				game.camera.position=observer
				game.camera.look_at(base+Vector3(0,2.,23.))
				await tick(21)
				capture("watch_lab")
		if i%1200==0:await tick(1)
	check(hatch>=Seal.SAFE,"Sill occupied at %.2f"%hatch)
	check(nearest>.54,"Crew collision "+incident)
	check(largest<.055,"Abrupt station transition %.3f"%largest)
	check(maximum>=2,"Crew sharing lab")
	check(seated.size()==3,"Each workstation used")
	for j in 3:check(on_duty.get(j,0)>=4,"Staffed work orders "+str(j))
	print("Closest %.3f "%nearest,incident," Max travel %.4f  Hatch clearance %.3f  Simultaneous staff %d"%[largest,hatch,maximum]," Work ",on_duty,"  Lateral %.2f"%nearest_to_console)
	print("Three specialists. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))

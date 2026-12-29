extends "res://tests/frontier/room_desk.gd"
## A sandbox crew cabin with a real air supply. Deposit visits are simulated.
## Use the research desk, print controls, wall mesh and actual save round trip.
const Plates:=preload("res://scripts/frontier/hab/editions.gd")

func capture(label:String):
	if label.begins_with("print-"):await super.capture(label)

func open_prints()->bool:
	if not await inspect(room,"floor"):return false
	# A thirsty planter adds a second galley row. Traverse the live
	# control list by D-pad, checking that Wall print is reachable.
	for i in w.book.rows.size():
		if w.book.current().id=="favourites":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(w.book.current().id=="favourites","Open the wall print list")

func hanging(plate:int)->bool:
	var rig:Dictionary=w.hab_view.animate[room]
	var proof:MeshInstance3D=w.hab_view.models[room].get_node_or_null("WallPrint/Edition")
	return verify(w.hab.state[room].edition==plate and rig.cabin._edition==plate and proof!=null and proof.mesh==Plates.mesh(plate),"Physical print "+str(plate))

func series()->bool:
	var lab=w.ops.collection
	var b=w.book
	var limits:=[1,5,15,30,50,80]
	var unlocked:=Plates.available(w)
	if not verify(unlocked==[0,1,2,3],"Crew prints only at first"):return false
	if not await open_prints():return false
	verify(Plates.TITLES[15]=="Freight yard" and b.current().readout=="3 / 15","Fifteen prints include the surface service award and exclude the blank wall")
	verify(b.current().description.contains("first log"),"Find the new series from a blank wall")
	b.close()
	for i in 80:
		var serial:="log_%03d"%(79-i)
		if not verify(w.geo.take(serial)==1 and w.pilot.retain("log",1)==1,"Pick up a unique record "+serial):return false
		w.ops.fragments[serial]="log"
		var current:=limits.find(i+1)
		if current>=0:
			var plate:=Plates.SERIES+current
			b.open("research")
			b.change_tab(2-b.tab)
			b.query=serial
			b.rebuild()
			if not verify(b.current().get("verb")=="Transcribe" and b.current().description.contains(Plates.TITLES[plate]),"Preview the next wall print"):return false
			await pad(JOY_BUTTON_A)
			b.close()
			if not verify(lab.notes.size()==i+1 and not w.ops.fragments.has(serial),"Transcription via controller"):return false
			unlocked.append(plate)
			if not await open_prints():return false
			await pad(JOY_BUTTON_X)
			if not verify(b.current().details.edition==plate and b.current().note==Plates.TITLES[plate],"The proof and selection agree"):return false
			if not await hanging(plate):return false
			await capture("print-%02d"%plate)
			if i<79:
				await pad(JOY_BUTTON_A)
				verify(w.hab.state[room].edition==0 and not w.hab_view.models[room].has_node("WallPrint"),"Cycle from this print to blank")
			b.close()
		else:
			if not verify(lab.transcribe(w,serial).begins_with("Filed"),"Transcribe "+serial):return false
		if not verify(Plates.available(w)==unlocked,"Only award at the milestones "+serial):return false
	await wait(5)
	if not await reload():return false
	if not verify(w.ops.collection.notes.size()==80 and Plates.available(w)==unlocked,"Archive supplies the full survey series after F9"):return false
	if not await hanging(11):return false
	await face(w.hab_view.models[room].get_node("WallPrint").global_position)
	await wait(12)
	await capture("print-cabin")
	return true

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await build_house():await series()
	finish()

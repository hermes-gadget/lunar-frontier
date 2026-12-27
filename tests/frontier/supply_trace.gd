extends "res://tests/frontier/dewar.gd"
## Diagnostic harness. --blocked opens an unedited save of a congested yard.
const Paths:=preload("res://scripts/frontier/industry/input_trace.gd")
const FacNet:=preload("res://scripts/frontier/industry/network.gd")

func loops()->void:
	var n:=FacNet.new()
	for i in 4:
		n.add(1+i,"depot" if i!=2 else "junction",Vector3(i*10.,0,0),0.)
		n.machines[i+1].powered=true
	n.add(5,"press",Vector3(44,0,0),0.)
	n.configure(5,"press")
	for edge in [[10,1,2],[11,2,3],[12,3,2],[13,3,5]]:
		verify(n.wire(edge[0],"belt",edge[1],edge[2])=="","Real directed loop")
	verify(Paths.find(n,5,"ore").why=="Waiting for cargo","Empty loop terminates without a false supplier")
	n.deposit(1,"ore",8)
	var before:Dictionary=n.snapshot()
	var trace:=Paths.find(n,5,"ore")
	verify(trace.source==1 and trace.path==[10,11,13] and trace.count==8,"Trace the connected route once")
	verify(before==n.snapshot(),"Diagnostic leaves the network untouched")
	n.links[11].enabled=false
	verify(Paths.find(n,5,"ore").why=="Line closed","Identify a closed link")
	n.links[11].enabled=true
	n.links[11].filter="basalt"
	verify(Paths.find(n,5,"ore").why=="Filter excludes input","Respect a filter")
	n.links[11].filter=""
	n.set_limit(2,"ore",0)
	trace=Paths.find(n,5,"ore")
	verify(trace.why=="Intake limit" and trace.focus==2,"Mark the limiting station")
	n.set_limit(2,"ore",-1)
	n.deposit(2,"ice",240)
	trace=Paths.find(n,5,"ore")
	verify(trace.why=="Depot full" and trace.focus==2,"Disambiguate a full depot")
	verify(n.wire(14,"belt",4,5)=="","Independent feeder")
	n.deposit(4,"ore",1)
	verify(Paths.find(n,5,"ore").source==4,"Prefer an open route with stock")
	n.machines[4].powered=false
	verify(Paths.find(n,5,"ore").why=="Source offline","An unpowered supplier cannot dispatch")
	n.machines[4].powered=true
	n._move()
	verify(Paths.find(n,5,"ore").why=="On the way","A paid moving packet has priority")
	var b:=FacNet.new()
	b.add(1,"tank",Vector3.ZERO,0.)
	b.add(2,"electrolyser",Vector3(12,25,0),0.)
	b.configure(2,"electrolyser")
	verify(b.wire(3,"pipe",1,2)=="" and b.deposit(1,"water",3)==3,"Fit the wet incline")
	verify(Paths.find(b,2,"water").why=="Insufficient head","An uphill run needs a pump")
	verify(Paths.find(b,2,"ore").source==0,"Solids cannot take a pipe")

func in_yard()->bool:
	rig()
	var m:Dictionary=w.net.machines[mill]
	for i in 8:
		if m.recipe=="assembler" and w.ops.stock(press_id).get("plate",0)>0 and w.net.total(w.ops.stock(store))>=240:break
		if not await rest("5"):return false
	if not await inspect_station(mill) or not await pick("trace"):return false
	if not await highlight("plate"):return false
	var note:Dictionary=w.book.current()
	print("TRACE  ",note.description)
	if not verify(note.readout=="DEPOT FULL" and w.book.context.targets.plate==store,"Trace the actual plate blockage"):return false
	await capture("01-depot")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="sources","Inspect the matching stock locations"):return false
	await pad(JOY_BUTTON_B)
	if not verify(w.book.page=="trace" and w.book.current().id=="plate","Return to the ingredient"):return false
	await pad(JOY_BUTTON_A)
	if not verify(not w.book.visible and w.pilot.pin.get("site")==store,"Mark the fault without transferring cargo remotely"):return false
	await capture("02-marker")
	return true

func exercise()->void:
	loops()
	if "--blocked" in OS.get_cmdline_user_args() and await join_campaign():
		await close_leg(await in_yard(),false)
		return
	if shell:finish()
	else:
		print("Supply trace   ",checks," checks   ",failures," failures")
		quit(int(failures>0))

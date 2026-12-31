extends SceneTree
const Net:=preload("res://scripts/frontier/industry/network.gd")
const Shop:=preload("res://scripts/frontier/industry/specialists.gd")
const Art:=preload("res://scripts/frontier/industry/workshop_art.gd")
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const SignalRack:=Net.Signals
var checks:=0
var failed:=0

func verify(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		if failed<24:push_error(why)
	return ok

func bootstrap()->void:
	var n:=Net.new()
	# Solve the closure over both construction and operation. Unavailable
	# plants cannot produce ingredients, even if their recipes are open.
	var built:={"field":true}
	var feed:={"ore":1,"basalt":1,"silica":1}
	for era in 9:
		if era==3:feed.merge({"spent_kit":1,"mineral_fines":1,"warm_water":1})
		var size:=-1
		while size!=built.size()+feed.size():
			size=built.size()+feed.size()
			for k in n.cards:
				var c:Dictionary=n.cards[k]
				if c.era<=era and feed.has_all(c.cost.keys()):built[k]=true
			for r in n.recipes.values():
				if r.alternate or r.era>era or not built.has(r.maker):continue
				if feed.has_all(r.inputs.keys()):feed.merge(r.outputs)
		for k in Shop.LINES:
			if n.cards[k].era<=era:verify(built.has(k),"Unbuildable at era %d · %s"%[era,k])
		for r in n.recipes.values():
			if r.maker in Shop.LINES and r.era<=era:
				verify(feed.has_all(r.inputs.keys()),"Unavailable ingredient for "+r.id)
	verify(n.items.gasket.kg==.5 and n.items.frame.kg==8.,"Existing payload weights")
	for id in ["service_spine","crawler_hull","flight_tank","link_chip"]:
		var ready:Dictionary=n.plan_bundle({id:1},8,{})
		verify(not ready.runs.is_empty() and ready.runs.has(id),"Planner routes "+id)

func line(kind:String)->Net:
	var n:=Net.new()
	for e in [[1,"fission",Vector3(0,0,-19)],[2,kind,Vector3.ZERO],[3,"radiator",Vector3(15,0,-14)],[4,"warehouse",Vector3(20,0,0)]]:
		verify(n.add(e[0],e[1],e[2],0.),"Install "+str(e[1]))
		if e[0]!=1:verify(n.wire(100+e[0],"power",1,e[0])=="","Supply "+str(e[1]))
	return n

func actual_batches()->void:
	var dies:=0
	var tools:=Kit.new()
	for kind:String in Shop.LINES:
		var n:=line(kind)
		var m:Dictionary=n.machines[2]
		verify(n.options(2,n.cards[kind].era).has(m.recipe),"Starter die unlocked · "+kind)
		var model:=Art.new()
		model.build(tools,m,false)
		verify(not model.motion.is_empty() and model.find_children("*","CollisionShape3D",true,false).size()>0,"Moving drive and collision · "+kind)
		var animation:Node3D=model.motion[0].rig
		var before:=animation.transform
		var first:=true
		for key in n.options(2,8):
			var r:Dictionary=n.recipes[key]
			m.heat=20.
			m.tripped=false
			verify(n.configure(2,key)=="","Fit "+key)
			for k in r.inputs:
				verify(n.has_port(2,"pipe" if n.items[k].fluid else "belt",false),"Inlet for "+k)
				verify(n.deposit(2,k,r.inputs[k])==r.inputs[k],"Pay "+key+" · "+k)
			if r.has("die"):
				var orig:Dictionary=n.recipes[r.die]
				verify(r.seconds<orig.seconds*2. and r.era>=orig.era and not orig.alternate,"Rate and research · "+r.id)
				dies+=1
			n.step(.5)
			if first:
				model.sample(m,.004)
				# Pouring starts after the charge has melted.
				var pose:=m.duplicate()
				pose.progress=.82
				model.sample(pose,0.)
				verify(not before.is_equal_approx(animation.transform),"Mechanical phase · "+kind)
				var copy:=Net.new()
				verify(copy.restore(n.snapshot()),"Reload paid "+key)
				copy.step(n.cycle_seconds(m)-.5)
				verify(copy.machines[2].stock==r.outputs,"Finish restored "+key)
				first=false
			n.step(n.cycle_seconds(m)-.5)
			if not verify(m.batch.is_empty() and m.stock==r.outputs,"Output "+key+" expected "+str(r.outputs)+" got "+str(m.stock)+" · "+m.status):break
			for k in r.outputs:
				verify(n.has_port(2,"pipe" if n.items[k].fluid else "belt",true),"Outlet for "+k)
				verify(n.withdraw(2,k,r.outputs[k])==r.outputs[k],"Collect "+k)
		model.free()
	verify(dies==132,"Every standard tool tested")
	print("Paired dies exercised    ",dies)

func telemetry()->void:
	var n:=line("press")
	var m:Dictionary=n.machines[2]
	var plan:={"active":true,"mode":"All","rules":[SignalRack.default_rule(m),{"source":4,"signal":"stock","part":"frame","threshold":5,"above":false}]}
	verify(n.deposit(4,"frame",5)==5 and n.deposit(2,"ore",20)==6,"Feed stocks")
	verify(SignalRack.apply(n,2,plan,1)!="","Phase gate")
	verify(SignalRack.apply(n,2,plan,3)=="","All conditions")
	n.step(4.)
	verify(m.has("signal_hold") and not m.running and m.stock.ore==6,"Hold at threshold")
	n.withdraw(4,"frame",1)
	n.step(3.)
	verify(m.running and m.batch=={"ore":2},"Clear both conditions")
	n.deposit(4,"frame",1)
	n.step(8.)
	verify(m.has("signal_hold") and m.stock.frame==1 and m.stock.ore==4,"Stop only at paid boundary")
	plan.mode="Any"
	verify(m.interlock.mode=="All","Editing a draft spends nothing")
	verify(SignalRack.apply(n,2,plan,4)=="","Change to Any")
	n.step(9.)
	verify(m.stock.frame==2,"Run on one contact")
	verify(n.deposit(2,"ore",4)==4,"Feed again during the active batch")
	var copy:=Net.new()
	verify(copy.restore(n.snapshot()),"Persist contacts")
	n.remove(4)
	n.step(15.)
	verify(m.has("signal_hold") and m.signal_hold.contains("removed"),"Disconnected contact fails closed")
	verify(SignalRack.apply(n,2,{},4)=="","Local bypass")
	n.step(47.)
	verify(not m.has("signal_hold") and m.made.frame>2,"Bypass missing sensor")
	var bad:=copy.snapshot()
	bad.machines[2].interlock.rules[0].threshold=-1
	verify(not Net.new().restore(bad),"Invalid contact blocked")
	var read:=SignalRack.read(copy,copy.machines[2],{"source":4,"signal":"space","part":"","above":true,"threshold":47})
	verify(read.ok and read.value==47,"Free slots measured by stacks")
	n.step(1860.)
	var data:=Net.Meters.Recorder.summary(m,30)
	verify(data.minutes==30 and data.reason==Net.Meters.STARVED and data.states[2]>3300,"Retain the last 30 minutes and dominant bottleneck")
	var snap:=n.snapshot()
	verify(copy.restore(snap) and Net.Meters.Recorder.summary(copy.machines[2],30)==data,"History survives save")
	snap.machines[2].logbook[0].states[2]=999
	verify(not Net.new().restore(snap),"Corrupt sample rejected")

func _initialize()->void:
	bootstrap()
	actual_batches()
	telemetry()
	print("Shop floor    ",checks," checks    ",failed," failures")
	quit(int(failed>0))

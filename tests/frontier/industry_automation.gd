extends SceneTree
const Net:=preload("res://scripts/frontier/industry/network.gd")
var checks:=0
var failures:=0


func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)


func rig(store:=false)->Net:
	var n:=Net.new()
	check(n.add(1,"solar",Vector3.BACK*12.,0.),"Power")
	check(n.add(2,"press",Vector3.ZERO,0.),"Install press")
	check(n.wire(11,"power",1,2)=="","Supply press")
	check(n.configure(2,"press")=="","Load frame die")
	if store:
		check(n.add(3,"depot",Vector3.RIGHT*24.,0.),"Output store")
		check(n.wire(12,"power",1,3)=="","Power depot")
		check(n.wire(13,"belt",2,3,"",1)=="","Send to depot")
	return n


func readouts()->void:
	var n:=rig()
	var m:Dictionary=n.machines[2]
	check(n.meter_reading(100)=={} and n.meter_reading(1)=={},"No drive on source")
	var cold:=n.meter_reading(2)
	check(cold.history.is_empty() and is_equal_approx(cold.rated,60./8.),"Nameplate before start")
	n.step(10.)
	check(n.deposit(2,"ore",2)==2,"Feed one batch")
	n.step(18.)
	n.step(8.,0.)
	var s:=n.meter_reading(2)
	check(s.units==1 and s.product=="frame" and is_equal_approx(s.rate,60./36.),"Only finished primary output counted")
	check(s.input_kg==16. and s.output_kg==8. and s.loss_kg==8. and s.yield_pct==50.,"Yield follows the paid recipe")
	check(s.working==8. and s.starved==20. and s.shed==8.,"Separate waiting and power cuts")
	check(is_equal_approx(s.unit_wh,(.04*20.+2.55*8.)/3.6),"Meter includes paid idle energy and final tick")
	check(s.history.size()==72 and s.events==PackedInt32Array([35]),"Chronological half-second events")
	var before:=n.snapshot()
	n.step(30.)
	check(before.machines[2].meter!=m.meter,"Snapshot independent from live samples")
	var restored:=Net.new()
	check(restored.restore(bytes_to_var(var_to_bytes(before))),"Persist physical meter")
	restored.step(30.)
	check(restored.meter_reading(2)==n.meter_reading(2),"Window retained after reload")
	check(n.meter_reading(2).history.size()==120 and n.meter_reading(2).starved==44.,"Rolling window expires oldest samples")
	n.step(11.5)
	check(n.meter_reading(2).units==1,"Output present until the last half-second")
	n.step(.5)
	check(n.meter_reading(2).units==0,"Exactly sixty seconds old output expired")
	check(n.configure(2,"basalt_tiles")=="","Install an expanding process")
	m.stock={"frame":m.capacity-1,"basalt":1}
	n.step(4.)
	check(n.meter_reading(2).blocked==4.,"Blocked seconds measured")
	var bad:=n.snapshot()
	bad.machines[2].meter.head=120
	check(not Net.new().restore(bad),"Reject invalid history cursor")
	bad=n.snapshot()
	bad.machines[2].meter.values[2]=NAN
	check(not Net.new().restore(bad),"Reject non-finite history")


func wait_reasons()->void:
	var n:=rig()
	var m:Dictionary=n.machines[2]
	check(n.add(3,"depot",Vector3.LEFT*12.,0.) and n.wire(12,"power",1,3)=="","Connect upstream depot")
	check(n.wire(13,"belt",3,2,"ore")=="" and n.deposit(3,"ore",120)==120,"Supply the press continuously")
	n.step(1100.)
	var meter:=n.meter_reading(2)
	check(n.total(m.stock)==m.capacity and m.stock.get("ore",0)==1 and n.available_space(2,"ore")==0,"Reproduce a full tray missing one ore")
	check(m.status=="Output blocked" and meter.blocked==60. and meter.starved==0.,"Give the actionable reason for the entire blocked minute")
	var made:int=m.made.frame
	check(n.withdraw(2,"frame",1)==1,"Clear a slot")
	n.step(35.)
	check(m.made.frame==made+1,"Clearing the output lets a real delivery restart the press")

	n=Net.new()
	check(n.add(1,"tracking",Vector3.FORWARD*12.,0.) and n.add(3,"tracking",Vector3.LEFT*12.,0.),"Cryogenic generation")
	check(n.add(2,"cold",Vector3.ZERO,0.) and n.wire(10,"power",1,2)=="" and n.wire(11,"power",3,2)=="","Power the cold plant")
	check(n.configure(2,"hydrogen_liquid")=="" and n.deposit(2,"hydrogen",2)==2,"Supply two batches")
	m=n.machines[2]
	n.step(64.)
	check(m.made.get("hydrogen_liquid",0)==2 and not m.tripped and m.heat>75.,"Finish two hot batches without tripping")
	n.step(8.)
	meter=n.meter_reading(2)
	check(m.status.begins_with("Needs ") and meter.starved==8. and meter.idle==0. and meter.hot==0.,"Residual heat does not obscure a missing feed")
	check(n.deposit(2,"hydrogen",1)==1,"Restore the feed")
	n.step(.5)
	check(m.running and m.progress>0. and m.status.begins_with("Hot"),"Working drive resumes with heat warning")


func program()->void:
	var n:=rig(true)
	var m:Dictionary=n.machines[2]
	var frames:={"recipe":"press","sensor":3,"low":1,"high":2}
	var tiles:={"recipe":"basalt_tiles","sensor":3,"low":0,"high":2}
	check(not m.has("program"),"Manual by default")
	check(n.set_program(2,[frames],0)!="","Locked process cannot be scheduled")
	check(n.set_program(2,[frames,frames],1)!="","No duplicate lanes")
	check(n.set_program(2,[{"recipe":"press","sensor":1,"low":1,"high":2}],1)!="","No remote phantom sensor")
	check(n.set_program(2,[frames,tiles],1)=="","Attach two ordered rules")
	n.step(.5)
	check(n.deposit(2,"basalt",1)==1,"Accept feed for called alternative")
	n.step(1.)
	check(m.recipe=="basalt_tiles" and m.progress>0.,"Run lower ready lane when priority starved")
	check(n.deposit(2,"ore",2)==2,"Ready the priority lane")
	n.step(8.)
	check(m.recipe=="basalt_tiles","Never interrupt a partly paid batch")
	n.step(1.5)
	check(m.made.tiles==2 and m.recipe=="press" and m.progress>0.,"Change dies at boundary")
	n.step(18.)
	check(n.deposit(2,"ore",2)==2,"Second burst of input")
	n.step(20.+n.links[13].transit)
	check(m.made=={"tiles":2,"frame":2},"Stop at high marks inclusive of cargo in transit")
	check(n.machines[3].stock=={"tiles":2,"frame":2} and m.status=="Stock within limits","Complete and wait")
	check(n.withdraw(3,"frame",1)==1,"Consume to the low mark")
	n.step(.5)
	check(m.program[0].calling and m.status.begins_with("Needs "),"Resume at the low mark")
	check(n.deposit(2,"ore",2)==2,"Feed replacement")
	n.step(2.)
	var snap:=n.snapshot()
	var other:=Net.new()
	check(other.restore(snap),"Restore armed stock thresholds")
	n.step(24.)
	other.step(24.)
	check(n.meter_reading(2)==other.meter_reading(2) and other.machines[2].program==m.program,"Reload leaves sequence and meter unchanged")
	n.unwire(13)
	n.step(.5)
	check(m.status=="Reconnect stock sensor","Disconnected sensor fails closed")
	check(n.enqueue(2,"press",1,1)=="","Operator order takes precedence")
	n.step(.5)
	check(not m.has("stock_hold") and m.limited and n.deposit(2,"ore",2)==2,"Manual override can receive input")
	n.step(19.)
	check(m.made.frame==4 and m.status=="Reconnect stock sensor","Resume policy after finite order")
	check(n.configure(2,"press")=="" and not m.has("program"),"Continuous control clears schedule")
	snap.machines[2].program[0].low=5
	check(not Net.new().restore(snap),"Reject contradictory threshold")


func refuge()->void:
	var n:=rig(true)
	var m:Dictionary=n.machines[2]
	check(n.enqueue(2,"press",2,1)=="" and n.deposit(2,"ore",4)==4,"Two finite orders")
	n.step(9.)
	var progress:float=m.progress
	var batch:Dictionary=m.batch.duplicate()
	var job:Dictionary=m.jobs[0].duplicate()
	var p:Dictionary=n.links[13].packets[0]
	var age:float=n.clock-p.sent
	n.held={2:true}
	n.step(120.)
	check(m.status.begins_with("District") and not m.powered and m.served_last==0.,"Held station draws nothing")
	check(m.progress==progress and m.batch==batch and m.jobs[0]==job,"Preserve work and reservation")
	check(p.sent+age==n.clock and n.machines[3].stock.is_empty(),"Freeze carrier and cargo")
	check(n.meter_reading(2).held==60. and n.meter_reading(2).units==0,"Meter distinguishes district pause")
	n.held={}
	n.step(20.+n.links[13].transit)
	check(m.jobs.is_empty() and n.machines[3].stock=={"frame":2},"Resume once without duplication")
	n=rig()
	m=n.machines[2]
	var other:={"recipe":"basalt_tiles","sensor":2,"low":0,"high":4}
	check(n.set_program(2,[other],1)=="","Schedule a different process before relief")
	n.refuge_recipes={2:"press"}
	check(n.deposit(2,"ore",2)==2,"Permit ordinary relief input despite other program")
	m.stock.basalt=3
	n.step(18.)
	check(m.made=={"frame":1} and m.recipe=="press","Only permitted recipe runs, even with an eligible alternative")
	check(n.enqueue_list(2,{"press":1,"basalt_tiles":1},1)=="" and n.deposit(2,"ore",2)==2,"Finite queue crossing a relief boundary")
	n.step(45.)
	check(m.made=={"frame":2} and n.held.has(2) and not m.powered,"A long simulation step cannot sneak another recipe through a relief circuit")
	check(m.jobs.size()==1 and m.jobs[0].recipe=="basalt_tiles" and m.stock.basalt==3,"Preserve held next job and its ingredients")
	n.refuge_recipes={}
	n.held={}
	n.step(10.)
	check(m.made=={"frame":2,"tiles":2} and m.jobs.is_empty(),"Resume queued die after the watch returns")


func trials()->void:
	var n:=rig(true)
	var m:Dictionary=n.machines[2]
	check(n.add(4,"depot",Vector3.LEFT*13.,0.),"Source bin")
	check(n.wire(14,"power",1,4)=="" and n.wire(15,"belt",4,2,"ore",3)=="","Supply trial")
	check(n.deposit(4,"ore",90)==90,"Load source")
	for i in 80:
		n.step(.5)
		if m.progress>0.:break
	check(m.progress>0.,"Supply entered the first paid batch")
	check(n.start_trial(2,10)=="" and m.trial.state=="armed","Exclude partial batch")
	check(n.start_trial(2)!="","Do not reset a live measurement")
	n.step(8.)
	check(m.trial.state=="active" and m.trial.units==0 and m.trial.seconds<8.,"Begin at next clean boundary")
	check(n.deposit(3,"frame",30)==30,"Manually add unrelated product")
	n.step(125.)
	var b:=Net.new()
	check(b.restore(bytes_to_var(var_to_bytes(n.snapshot()))),"Save during a five-minute run")
	n.step(180.)
	for i in 360:b.step(.5)
	check(m.trial==b.machines[2].trial and m.trial.seconds==300.,"Trial invariant to time slicing")
	check(m.trial.units==37 and m.trial.state=="complete","Only new output at this station")
	check(m.bests["frame/10"].units==37 and m.bests["frame/10"].yield_pct==50.,"Record comparable product and target")
	var bests:Dictionary=m.bests.duplicate(true)
	check(n.start_trial(2,100)=="","Arm stricter goal")
	n.step(324.)
	check(m.trial.state=="missed" and m.bests==bests,"Miss cannot replace a best")
	check(n.start_trial(2,10)=="" and n.configure(2,"basalt_tiles")=="","Change trial product")
	n.step(1.)
	check(m.trial.state=="changed" and m.bests==bests,"Product switch invalidates comparison")
	var bad:=n.snapshot()
	bad.machines[2].trial.kj=-1.
	check(not Net.new().restore(bad),"Reject fabricated trial energy")


func recovered_trials()->void:
	var score:Dictionary
	for warmup in [0,15]:
		var n:=rig()
		var m:Dictionary=n.machines[2]
		check(n.configure(2,"basalt_tiles")=="","Press basalt for a yield trial")
		m.recovery=1
		if warmup:
			check(n.enqueue(2,"basalt_tiles",warmup,1)=="" and n.deliver_manual(2,"basalt",warmup)==warmup,"Preheat the press with 15 measured batches")
			n.step(150.)
			check(n.withdraw(2,"tiles",100)==30 and m.residue.basalt_tiles==3.75,"Retain 3.75 kg of old tile material")
			n.step(60.)
		check(n.enqueue(2,"basalt_tiles",1,1)=="" and n.deliver_manual(2,"basalt",1)==1 and n.start_trial(2,2)=="","Trial uses one new parcel")
		n.step(10.)
		var reading:=n.meter_reading(2)
		check(reading.units==(3 if warmup else 2) and reading.input_kg==9. and reading.output_kg==reading.units*4.,"The live meter counts real parts, including shared residue")
		check(is_equal_approx(reading.loss_kg,.75) and is_equal_approx(reading.yield_pct,100.*8.25/9.),"Net recovery measures this window's waste, even when a parcel crosses the boundary")
		var copy:=Net.new()
		var saved:=n.snapshot()
		check(copy.restore(saved),"Restore the trial and rolling material balance")
		if not copy.machines.has(2):return
		check(copy.meter_reading(2).loss_kg==reading.loss_kg,"Mass history survives reload")
		copy.step(290.)
		var result:Dictionary=copy.machines[2].bests["tiles/2"]
		if warmup:check(result==score and result.units==2,"Starting residue grants no trial score, yield or energy advantage")
		else:score=result.duplicate()
		if saved.machines[2].meter.has("balance"):
			saved.machines[2].meter.balance[0]=NAN
			check(not Net.new().restore(saved),"Reject a non-finite recovered mass")
		if m.trial.has("opening"):
			var bad:=n.snapshot()
			bad.machines[2].trial.opening.basalt_tiles=9.
			check(not Net.new().restore(bad),"Reject impossible opening credit")
		if not warmup:continue
		# Once 15 more batches replace the starting residue, this run
		# has genuinely earned a whole extra tile. The stock is untouched.
		check(n.enqueue(2,"basalt_tiles",15,1)=="" and n.deliver_manual(2,"basalt",15)==15,"Continue a warm trial")
		n.step(290.)
		check(m.trial.units==33 and m.stock.tiles==33,"Repaid carry-in restores exactly one earned bonus")


func _init()->void:
	recovered_trials()
	readouts()
	wait_reasons()
	program()
	refuge()
	trials()
	print("Equipment metering, sequencer and trials · %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

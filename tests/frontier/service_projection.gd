extends "res://tests/frontier/rail_ride.gd"
## Local fitting and solar tests. Construction stock is seeded. Every
## proposal is charged by the real service. No chapter or previous saves.
var station:=0

func outlet()->bool:
	var s=w.works
	var frost:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost")[0]
	var dock:Dictionary=s.snap("oxy_station",frost.pos,0,false,0)
	var house:Dictionary=s.snap("hearth",at(0,-34),0,false,0)
	for part in [dock,house]:
		var proposal:Dictionary=s.proposal([part])
		if not verify(proposal.error=="","Utility site · "+proposal.error):return false
		var outflow:bool=part.kind=="oxy_station"
		var pipe:Array=proposal.ports.filter(func(p):return p.kind=="pipe" and p.out==outflow)
		if not verify(pipe.size()==1 and proposal.ports.size()==1,"Only the available water fitting at "+part.kind):return false
		w.pilot.cargo=proposal.cost.duplicate()
		var id:int=w.next_id
		if outflow:station=id
		else:home=id
		if not verify(s.place([part])=="" and w.pilot.cargo.is_empty(),"Paid utility · "+part.kind):return false
		verify(w.net.port(id,"pipe",outflow)==pipe[0].pos,"Installed fitting matches projection")
	var line:={"kind":"pipe","a":station,"b":home,"filter":"","tier":1,"via":[]}
	var problem:String=s.validate_wire(line)
	if not verify(problem=="" and line.filter=="water","Water only · "+problem):return false
	var cost:Dictionary=s.line_cost(line)
	var item:String=w.item("cable")
	if not verify(cost.size()==1 and cost.get("cable",0)>=2,"Multiple segments billed in harnesses"):return false
	var kit=w.work
	w.pilot.cargo=cost.duplicate()
	w.pilot.cargo.cable-=1
	kit.select("link","pipe")
	kit.target=0
	kit._wire_preview()
	verify(kit.title.contains("Water hose") and kit.subtitle.contains(item),"First estimate agrees with early hose · "+kit.subtitle)
	kit.start=station
	kit._point=house.pos+Vector3.RIGHT*8.
	kit._wire_preview()
	verify(kit.subtitle.contains(item),"A free endpoint quotes cable · "+kit.subtitle)
	kit.target=home
	kit._wire_preview()
	verify(kit.subtitle.contains(w.goods(cost)) and kit.problem.contains(w.goods({"cable":1})),"Fitted route bills the actual length · "+kit.problem)
	var receipt:={"id":999}
	verify(s.connect_line(line,receipt)!="" and w.net.links.is_empty() and receipt.is_empty(),"An unpaid line has no receipt")
	w.pilot.cargo.cable+=1
	kit._wire_preview()
	if not verify(kit.problem=="" and kit.subtitle.contains(w.goods(cost)),"An affordable quote clears shortage"):return false
	if not verify(s.connect_line(kit._route,receipt)=="" and w.pilot.cargo.is_empty(),"Pay the exact endpoint estimate"):return false
	verify(w.net.links.has(receipt.get("id",0)),"Only a committed route identifies the installed line")
	kit.cancel()
	_power_aim()
	w.career.era=3
	kit.select("link","pipe")
	kit.target=0
	kit._wire_preview()
	verify(kit.subtitle.contains(w.item("tube")),"Industrial pipe estimate · "+kit.subtitle)
	kit.start=station
	kit._wire_preview()
	verify(kit.subtitle.contains(item),"A station still takes harnesses after industrial plumbing unlocks")
	kit.cancel()
	return true

func _power_aim()->void:
	w.pilot.cargo=w.works.cards.battery.cost.duplicate()
	var bank:=site("battery",at(12.,-34.))
	if not bank:return
	var kit=w.work
	var prior:Dictionary=w.pilot.pin
	w.pilot.pin=w.works.site_pin(bank)
	kit.select("link","power")
	kit.start=home
	kit.target=home
	kit._wire_preview()
	var normal:String=kit.problem
	verify(normal.contains("another power terminal"),"A fresh cable pick keeps the ordinary prompt")
	var links:int=w.net.links.size()
	for i in 10:kit._wire_preview()
	verify(kit.title.contains(kit.port_label(home)) and kit.problem.contains("Walk around") and kit.problem.contains("stays selected"),"Explain movement with the first terminal held")
	verify(kit.problem.contains(kit.port_label(bank)),"Identify the compatible pinned bank")
	verify(kit.start==home and kit.target==home and not kit.can_add_support() and not kit.via and w.net.links.size()==links,"Hint never chooses a terminal, adds a bend or installs cable")
	for pin in [{},{"id":"frost_0_0"},{"site":home},{"site":w.next_id+10}]:
		w.pilot.pin=pin
		kit._wire_preview()
		verify(kit.problem.contains("Walk around") and not kit.problem.contains("pinned"),"Ignore absent, mineral, source or stale pin")
	w.pilot.pin={"id":bank,"name":"Bank","pos":w.works.sites[bank].pos}
	kit._wire_preview()
	verify(kit.problem.contains(kit.port_label(bank)),"Recognise numeric equipment pins")
	var bend:Vector3=w.works.sites[bank].pos+Vector3.RIGHT*200.
	kit.via.append(bend)
	kit._wire_preview()
	verify(not kit.problem.contains("pinned") and kit.via==[bend],"An overlong route keeps its bend and omits the invalid suggestion")
	kit.target=bank
	kit._wire_preview()
	var actual:="%.1f m"%w.net.distance(w.net.path("power",home,bank,[bend]))
	verify(actual in kit.problem and "185 m" in kit.problem,"Show both the measured span and the terminal limit")
	verify("array" in kit.problem and "relay" not in kit.problem and "substation" not in kit.problem,"An early engineer can move generation before substations unlock")
	w.career.era=1
	kit._wire_preview()
	verify("substation" in kit.problem and actual in kit.problem and kit.via==[bend],"Show the unlocked extension without discarding the route")
	w.career.era=0
	kit.undo_step()
	w.pilot.cargo={"wire":1}
	kit.target=bank
	kit._wire_preview()
	verify(not kit.problem and kit._route.a==home and kit._route.b==bank,"Clear angle produces the real cable quote")
	var span:Dictionary=kit._route.duplicate(true)
	kit.target=home
	kit._wire_preview()
	verify(kit.problem==normal,"A different target resets repeated hits")
	w.career.era=1
	if verify(w.works.connect_line(span)=="","Install the real span"):
		for i in 10:kit._wire_preview()
		verify(kit.problem.contains("Walk around") and not kit.problem.contains("pinned"),"Foundations keeps the hint but omits duplicate spans")
		kit.target=bank
		kit._wire_preview()
		verify(kit.title=="Already linked" and not kit.can_add_support() and "Choose another" in kit.subtitle,"An existing cable needs a different endpoint, not another support")
		kit.target=home
	kit.undo_step()
	verify(not kit.start and kit.tool=="link","Back clears the source as before")
	w.career.era=2
	kit.start=home
	for i in 10:kit._wire_preview()
	verify(kit.problem==normal,"Keep the standard prompt after Foundations")
	kit.cancel()
	w.pilot.pin=prior

func sunlight()->void:
	var day=w.daylight
	var part:Dictionary=w.works.snap("solar",at(42.,13.),0,false,0)
	var report:Dictionary=day.prospect(w,part)
	for step in 80:
		if report.complete:break
		report=day.prospect(w,part)
	verify(report.complete and not report.text.contains("Surveying"),"Bounded preview converges")
	var offer:Dictionary=w.works.proposal([part])
	w.pilot.cargo=offer.cost.duplicate()
	var id:int=w.next_id
	if not verify(w.works.place([part])=="","Install the forecast array"):return
	var m:Dictionary=w.net.machines[id]
	for seconds in [0.,27.,410.,642.,918.,1263.,1852.]:
		w.elapsed=seconds
		w.net.clock=seconds
		report=day.prospect(w,part,300)
		var actual:float=w.net.grid._raw(m,seconds,w.sunlight,day.direction(seconds))
		verify(is_equal_approx(report.kw,actual),"Preview uses dispatch generation · "+report.text)
		var forecast:Dictionary=day.forecast(w,id)
		verify(report.shade==forecast.shade and report.stable==forecast.stable,"Same terrain shadow as grid at "+str(seconds))
	part.yaw=posmod(part.yaw+2,4)
	m.yaw=part.yaw*PI*.5
	report=day.prospect(w,part)
	verify(is_equal_approx(report.kw,w.net.grid._raw(m,w.elapsed,w.sunlight,day.direction(w.elapsed))),"Turn the collector without leaving the tile")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	if outlet():sunlight()
	finish()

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
	verify(s.connect_line(line)!="" and w.net.links.is_empty(),"Reject insufficient stock before laying a line")
	w.pilot.cargo.cable+=1
	kit._wire_preview()
	if not verify(kit.problem=="" and kit.subtitle.contains(w.goods(cost)),"An affordable quote clears shortage"):return false
	if not verify(s.connect_line(kit._route)=="" and w.pilot.cargo.is_empty(),"Pay the exact endpoint estimate"):return false
	kit.cancel()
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

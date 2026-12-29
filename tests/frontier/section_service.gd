extends "res://tests/frontier/outline_controls.gd"
## Isolated paid service transactions over a small press/depot installation.
const Service:=preload("res://scripts/frontier/sim/section_service.gd")
const SectionPanel:=preload("res://scripts/frontier/ui/section_panel.gd")

func _group(first:int)->void:
	var ids:=[first,first+1,first+3]
	var a:=first+4
	var b:=a+1
	var line:Dictionary=w.net.links[a]
	line.enabled=false
	line.packets=[{"item":"frame","sent":w.net.clock-line.transit*.35,"duration":line.transit}]
	w.net.links[b].enabled=false
	var original:Dictionary=works.bills[a].duplicate()
	var quote:=Service.upgrade_quote(w,ids,[a,b])
	var before:=current()
	verify(quote.cost=={"wire":2} and Service.upgrade(w,quote)!="" and current()==before,"Short group spends nothing")
	verify(Service.upgrade_quote(w,ids,[a,a]).error!="","Reject charging the same line twice")
	w.pilot.cargo={"wire":2}
	quote=Service.upgrade_quote(w,ids,[a,b])
	w.pilot.cargo.wire=1
	var depot:Dictionary=w.net.machines[first+1]
	depot.stock.wire=1
	before=current()
	verify(Service.upgrade(w,quote)==Service.CHANGED and before==current(),"Source change forces a new estimate")
	quote=Service.upgrade_quote(w,ids,[a,b])
	verify(quote.receipt.lines.size()==2 and Service.upgrade(w,quote)=="","Single paid stage uses pack and nearby depot")
	verify(w.pilot.cargo.is_empty() and not depot.stock.has("wire"),"Take only the selected materials from both sources")
	verify(line.tier==2 and w.net.links[b].tier==2 and not line.enabled,"Keep the switch and upgrade both routes")
	verify(line.packets.size()==1 and is_equal_approx((w.net.clock-line.packets[0].sent)/line.packets[0].duration,.35),"Parcel keeps its physical position")
	Supply.add(original,{"wire":1})
	verify(works.bills[a]==original,"Dismantling can only refund paid tiers")
	before=current()
	verify(Service.upgrade(w,quote)!="" and current()==before,"The same stage cannot be purchased twice")
	w.pilot.cargo={"gear":1}
	SectionPanel.begin(w.book,ids,"upgrades")
	if not await choose_row("funded"):return
	verify(w.book.context.chosen==[a],"Fit the next stage to one affordable segment")
	await capture("01-upgrade")
	if not await choose_row("commit"):return
	verify(w.book.context.armed and line.tier==2,"Review reserves no stock")
	await tap(KEY_ENTER)
	verify(line.tier==3 and w.net.links[b].tier==2 and not w.pilot.cargo,"Confirm pays only for the selected segment")
	w.book.close()

func _copy(first:int)->bool:
	var b=w.book
	w.work.select("selection")
	w.work.selection=[first,first+1]
	b.open("selection")
	if not verify(b.rows.any(func(e):return e.id=="upgrades"),"Upgrade section is available through Edit selection"):return false
	if not await choose_row("save"):return false
	if not verify(b.context.plan_data.outside.size()==2,"Outside belt and power are separate ports"):return false
	if not await choose_row("edge/0"):return false
	if not verify(b.lettering.active,"Name a port before recording the blueprint"):return false
	b.lettering.draft="Frames to store"
	b.lettering.save(b)
	if not await choose_row("copy"):return false
	if not verify(works.templates.size()==1 and works.templates[0].outside[0].name=="Frames to store","Port name travels in the saved design"):return false
	var plan:Dictionary=works.templates[0]
	verify(not plan.parts[0].has("stock") and not plan.parts[0].has("services"),"No copied live stock or installed service state")
	b.open("template",{"index":0})
	if not await choose_row("edge/1"):return false
	if not verify(b.lettering.active,"Manage design can rename a port"):return false
	b.lettering.draft="Frames to store"
	b.lettering.save(b)
	verify(b.lettering.active and b.lettering.warning!="","Duplicate labels rejected")
	b.lettering.draft="Night grid"
	b.lettering.save(b)
	verify(plan.outside[1].name=="Night grid","Library retains the grid socket")
	await capture("02-library")
	b.close()
	return true

func _stamp_and_patch(first:int)->void:
	var b=w.book
	var kit=w.work
	w.pilot.cargo=works.template_bill(0)
	kit.select("stamp","",0)
	kit.locked=true
	kit.yaw=0
	for delta in [Vector3.FORWARD*12.,Vector3.FORWARD*16.,Vector3.LEFT*16.,Vector3.BACK*18.]:
		kit.fixed=foundation+delta
		kit._aim()
		if not kit.problem:break
	if not verify(kit.problem=="","Find clear blueprint site · "+kit.problem):return
	var parts:Array=kit._active
	var lines:Array=kit._wires
	var outline:Dictionary=works.stage(parts,lines)
	if not verify(outline.error=="" and works.plans[outline.id].parts[0].services[0].name=="Night grid","An unbuilt outline retains service labels"):return
	works.discard_plan(outline.id)
	var start:int=w.next_id
	var old_size:int=w.net.links.size()
	kit.apply()
	if not verify(b.visible and b.page=="outlines" and b.context.mode=="services","Stamp offers connection review · "+kit.problem):return
	if not verify(w.net.links.size()==old_size+1 and w.net.machines[start].stock.is_empty(),"Install internal routes only without copying cargo"):return
	verify(b.context.choices.is_empty() and b.context.ports.size()==2,"All external services begin disconnected")
	w.pilot.cargo={"wire":6}
	if not await choose_row("port/%d/0"%start):return
	if not verify(b.context.mode=="socket" and not b.context.targets.any(func(t):return t.target in [start,start+1]),"Candidates exclude the blueprint itself"):return
	await capture("03-targets")
	if not await choose_row("pick/"+str(first+2)):return
	var q:Dictionary=b.context.quote
	if not verify(q.error=="" and q.routes.size()==1 and q.routes[0].name=="Night grid","Review one reconnect · "+q.error):return
	await capture("04-patch")
	var paid:int=q.cost.wire
	if not await choose_row("commit"):return
	verify(b.context.armed and w.net.links.size()==old_size+1,"Review changes no endpoint")
	w.pilot.cargo={}
	await tap(KEY_ENTER)
	verify(b.visible and not b.context.armed and w.net.links.size()==old_size+1,"Stale supplies cannot spend or connect")
	w.pilot.cargo={"wire":6}
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	verify(not b.visible and w.net.links.size()==old_size+2 and w.pilot.cargo.wire==6-paid,"Only selected connection is installed and charged")
	var connected:Dictionary=w.net.links[w.next_id-1]
	verify(connected.kind=="power" and connected.a==first+2 and connected.b==start,"The new power line uses the chosen terminal")
	var before:=current()
	verify(Service.connect_selected(w,q)!="" and before==current(),"Duplicate connection cannot spend")
	kit.cancel()
	b.open("station",{"id":start})
	b.change_tab(1)
	if not await choose_row("services"):return
	verify(b.context.mode=="services" and b.context.ports.size()==1,"Open service review later from the installed machine")
	b.close()

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	w.book.interface_scale=1.25
	works=w.works
	w.pilot.load_limit=600.
	at(42.,15.)
	w.actor.warp(foundation+Vector3.FORWARD*7.+Vector3.UP*.2)
	var parts:=[piece("press"),piece("depot",Vector3.RIGHT*12.),piece("solar",Vector3.BACK*10.),piece("depot",Vector3.RIGHT*24.)]
	var first:=_build(parts,[{"kind":"belt","a":0,"b":1,"tier":1,"filter":"frame","via":[]},
		{"kind":"belt","a":1,"b":3,"tier":1,"filter":"frame","via":[]},
		{"kind":"power","a":2,"b":0,"tier":1,"filter":"","via":[]}])
	if first:
		await _group(first)
		if await _copy(first):await _stamp_and_patch(first)
	finish()

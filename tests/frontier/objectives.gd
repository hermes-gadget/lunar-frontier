extends "res://tests/frontier/field_drawings.gd"
## Use an isolated LF_PROFILE with an early or late pilot, or --fresh for
## First Breath. --matrix projects all eras on a disposable fresh colony.
## Add --large for 125% and set LF_FRAMES for real mouse and layout checks.
## --compare also renders the same live orders at 1920x1080 and 100%.
## --paid checks the keyboard route on service_fuel or transfer_fuel.
const PAGES:={
	"goal/start":["desk","part/frame"],"goal/proof":["desk","part/frame"],
	"design/oxy_station":["plan","oxy_station"],
	"goal/sample":["reference","scan"],"goal/craft":["craft","field_frame"],
	"design/hearth":["plan","hearth"],"goal/lock":["reference","lock"],
	"mine/ore":["seam","ore"],"make/press":["catalog","press"],"goal/belt":["links","belt"],
	"make/smelter":["catalog","smelter"],"design/kestrel":["plan","kestrel"],"goal/drive":["plan","kestrel"],
	"mine/ice":["seam","ice"],"mine/nickel":["seam","nickel"],"mine/zircon":["seam","zircon"],
	"make/hydrogen_liquid":["catalog","hydrogen_liquid"],"make/oxygen_liquid":["catalog","oxygen_liquid"],
	"industry":["plan","cold"],"design/mast":["plan","mast"],
	"goal/delivery":["orders",1],"surface":["orders",1],
	"continuity":["orders",4],"flight/field":["plan","pad"],"orbital":["plan","pad"],
	"spaceway/core":["orbit",["port",0,"build/pad"]],
	"spaceway/cargo":["orbit",["port",0,"build/pad"]],
	"spaceway/seat":["orbit",["port",0,"build/pad"]],
	"cairn/spine":["orbit",["construction",0,"plan/spine"]],
	"cairn/utilities":["orbit",["construction",0,"plan/wing"]],
	"cairn/dock":["orbit",["construction",0,"plan/dock"]],
	"cairn/work":["orbit",["construction",0,"plan/lab"]],
	"cairn/quarters":["orbit",["construction",0,"plan/habitat"]],
	"cairn/wheel":["orbit",["construction",0,"plan/wheel"]],
	"cairn/yard":["orbit",["construction",0,"plan/gantry"]],
	# No station in this projection. These pages must explain the missing core.
	"cairn/production":["orbit",["exchange",0,"trade/locked"]],
	"cairn/watch":["orbit",["utilities",0,"projects"]],
	"voyage/0":["orbit",["voyage",1,"check/0"]],
	"voyage/1":["orbit",["voyage",1,"check/1"]],
	"voyage/2":["orbit",["voyage",1,"check/2"]],
	"voyage/3":["orbit",["voyage",1,"check/3"]],
	"voyage/4":["orbit",["voyage",1,"check/4"]]
}

func _paint():
	RenderingServer.render_loop_enabled=true
	w.book.queue_redraw()
	await process_frame
	for i in 2:await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false

func click(key:String,double:=false)->bool:
	# A change of tab clears all hit areas. With the render loop suspended
	# explicitly give the returned page a frame before addressing a control.
	if images and (w.book.areas.is_empty() or w.book._drawn_id!=w.book.current().get("id")):await _paint()
	return await super.click(key,double)

func capture(label:String):
	if not images or frames=="" or not is_instance_valid(w):return
	await _paint()
	DirAccess.make_dir_recursive_absolute(frames)
	verify(root.get_texture().get_image().save_png(frames.path_join(label+".png"))==OK,"Capture "+label)

func _target(page:String):
	var b=w.book
	if b.page!=page:return null
	match page:
		"orders":return b.tab
		"orbit":return [b.context.get("mode","port"),b.tab,b.current().get("id")]
		"seam":return b.context.get("item")
		"plan":return b.context.get("design")
	return b.current().get("id")

# Exercise the compatibility branch synchronously. The full controller
# is restored before any frame, input event or save can run.
func _legacy_flights()->void:
	var b=w.book
	var voyage=w.orbit.voyage
	w.orbit.voyage=null
	for phase:int in [7,8]:
		w.career.era=phase
		b.open("orders")
		for id:String in (["flight/load","flight/trial"] if phase==7 else ["flight/turn","flight/mars"]):
			var pos:int=b.rows.find_custom(func(e):return e.id==id)
			if not verify(pos>=0,"Legacy objective "+id):continue
			b.choose(pos)
			b.accept("apply")
			verify(_target("plan")=="pad","Legacy pad plan "+id)
			b.back()
			verify(b.page=="orders" and b.current().id==id,"Restore legacy "+id)
			b.secondary()
			verify(_target("build")=="pad","Legacy pad design "+id)
			b.back()
			verify(b.page=="orders" and b.current().id==id,"Restore legacy design "+id)
	w.orbit.voyage=voyage

func _flight_tab(phase:int)->void:
	var b=w.book
	b.change_tab(1-b.tab)
	if not verify(b.current().get("id")=="orbit_work","Open Flight tab in era "+str(phase)):return
	b.accept("apply")
	var destination:=["programme",0,"cairn/spine"] if phase==7 else ["voyage",0,"overview"]
	verify(_target("orbit")==destination,"Programme Flight opens "+str(destination))
	b.back()
	verify(b.page=="orders" and b.tab==1 and b.current().id=="orbit_work","Return to Flight tab")

func _matrix():
	var b=w.book
	var seen:={}
	var start:int=w.career.era
	for phase in 10:
		w.career.era=phase
		b.open("orders")
		var rows:Array=b.rows.duplicate()
		for i in rows.size():
			var e:Dictionary=rows[i]
			var id:String=e.id
			if id=="haul":continue
			b.choose(i)
			verify(e.verb!="" and id!="goal/work","Action for "+e.name)
			if images and "--plates" in OS.get_cmdline_user_args():await _sheet("%d-%d"%[phase,i])
			if id=="freight":continue # first_freight.gd covers the route editor.
			var expected:Array=["orders",4] if id.begins_with("crew/") else PAGES.get(id,[])
			if not verify(not expected.is_empty(),"Known objective "+id):continue
			seen[id]=true
			b.accept("apply")
			verify(_target(expected[0])==expected[1],"%s → %s, got %s %s"%[id,expected,b.page,b.current().get("id")])
			if b.page=="orders":
				b.change_tab(-b.tab)
				b.choose(i)
			else:b.back()
			verify(b.page=="orders" and b.tab==0 and b.current().id==id,"Restore "+id)
			if not e.aux:continue
			b.secondary()
			verify(b.page!="orders" and not b.rows.is_empty(),"Second action for "+id)
			if id=="continuity":verify(_target("reference")=="forecast","Empty grid opens the power guide")
			if id.begins_with("spaceway/"):verify(_target("build")=="shipworks","Inspect the spacecraft hall")
			if id.begins_with("cairn/"):verify(_target("orbit")==["port",0,"build/pad"],"Review the missing shuttle pad")
			if id.begins_with("voyage/"):verify(_target("orbit")==["voyage",0,"overview"],"Return to shipyard overview")
			if id=="industry":verify(b.page=="reference" and b.current().id=="forecast" and b.current().details.step==2,"Open the 75 kW grid trial directly")
			if id.begins_with("mine/"):verify(b.current().id=="pulse","Offer survey first")
			if id.begins_with("make/"):verify(b.context.get("design")==w.net.recipes[id.substr(5)].maker,"Plan correct plant")
			if id.begins_with("flight/") or id=="orbital":verify(b.page=="build" and b.current().id=="pad","No operations on missing pad")
			b.back()
			verify(b.current().id==id,"Restore after second action for "+id)
		if phase in [7,8]:_flight_tab(phase)
	for id in PAGES:verify(id in seen,"Exercised "+id)
	_legacy_flights()
	verify(not w.orbit.voyage.job and not w.orbit.voyage.departed and not w.port.in_flight() and not w.career.service,"Inspection starts no flight, assembly or power isolation")
	w.career.era=start
	b.open("orders")

func _bindings():
	var b=w.book
	var e:Dictionary=b.current()
	var keys:Dictionary=w.controls.keys.duplicate()
	var buttons:Dictionary=w.controls.buttons.duplicate()
	w.controls.configure({"survey":KEY_J,"use":KEY_K},{"survey":JOY_BUTTON_LEFT_SHOULDER,
		"wheel":JOY_BUTTON_RIGHT_SHOULDER,"use":JOY_BUTTON_Y,"build":JOY_BUTTON_X})
	var text:String=b.Objectives.instructions(b,e)
	verify("Hold J " in text and "hold K " in text,"Use the pilot’s remapped Survey and Interact keys")
	await _sheet("remapped-keys")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_UP)
	# Resolve the original row as well. A change of device must not depend
	# on the periodic refresh of the ledger or re-entering the page.
	text=b.Objectives.instructions(b,e)
	verify("Hold LB " in text and "hold Y " in text,"Use the pilot’s remapped Survey and Interact buttons")
	await _sheet("remapped-pad")
	w.controls.configure(keys,buttons)
	await tap(KEY_DOWN)
	await tap(KEY_UP)
	verify(b.current().id=="goal/sample","Restore sample after testing input changes")

func _compare(label:String):
	var initial:=root.size
	var scale:float=w.book.interface_scale
	root.size=Vector2i(1920,1080)
	w.book.interface_scale=1.
	await _sheet(label+"-wide")
	verify(root.size==Vector2i(1920,1080),"Wide comparison window")
	root.size=initial
	w.book.interface_scale=scale
	await wait(2)

func _paid():
	var b=w.book
	var pad_id:int=w.port._pad()
	var index:int=w.port.flights
	if not verify(index in [1,2] and pad_id>0 and not w.unlimited,"Paid service or transfer fixture"):return
	var bill:Dictionary=w.port.manifests[pad_id].paid.duplicate()
	verify(bill==w.port.PARTS and w.port._launch_hold(pad_id).is_empty(),"Cleared with paid cargo")
	print("Programme row ",b.history.back()[3]+1,"   Flight ",index+1,"   Pad ",pad_id,"   Paid ",bill)
	var start:String=b.current().id
	var modern:bool=b.rows.any(func(e):return e.id=="voyage/1")
	if modern:
		if not await _row("voyage/1"):return
		await tap(KEY_ENTER)
		if not verify(_target("orbit")==["voyage",1,"check/1"],"Review propellant deliveries from Objectives"):return
		await tap(KEY_ENTER)
		if not verify(b.page=="port" and b.subject()==pad_id,"Tanker check opens the selected pad"):return
		if not await _row("launch"):return
	else:
		for i in index:await tap(KEY_DOWN)
		verify(b.current().id==("flight/turn" if index==1 else "flight/mars"),"Reach the correct flight from Objectives")
		await tap(KEY_ENTER)
	verify(b.page=="port" and b.context.id==pad_id and b.current().id=="launch" and b.current().verb=="Launch","Review a cleared launch")
	verify(not w.port.in_flight() and w.port.manifests[pad_id].paid==bill,"Review preserves paid cargo")
	await tap(KEY_ESCAPE)
	if modern:
		await tap(KEY_ESCAPE)
		if not verify(b.page=="orders" and b.current().id=="voyage/1","Restore paid objective"):return
		await _row(start)
	else:
		for i in index:await tap(KEY_UP)

func _live():
	var b=w.book
	if b.current().id=="goal/sample":await _bindings()
	var rows:Array=b.rows.duplicate()
	for i in rows.size():
		var e:Dictionary=rows[i]
		if e.id=="haul":continue
		if not await _row(e.id):return
		var label:="%d-%d"%[w.career.era,i]
		print(label,"  ",e.name,"   ",e.verb,"   ",e.aux)
		if images and "--compare" in OS.get_cmdline_user_args():await _compare(label)
		await _sheet(label)
		if images and e.aux:verify(find_box("aux").has_area(),"Visible "+e.aux)
		if e.id=="goal/lock":
			if not await click("figure/lock/1/detail"):return
			verify(b.page=="reference" and b.current().id=="lock" and b.context.examples.lock.step==1,"Inspect chamber")
			await tap(KEY_ESCAPE)
		if e.aux:
			if i%2==0:await pad(JOY_BUTTON_X)
			elif not await click("aux"):return
			verify(b.page!="orders" and not b.rows.is_empty(),"Second action for "+e.name)
			if e.aux=="Flight log":verify(b.page=="port" and b.tab==1 and b.current().id=="replay_2","Review the second flight without replay")
			if e.aux=="Turnaround":verify(b.page=="port" and b.current().id=="auto","Inspect the automatic service switch")
			await pad(JOY_BUTTON_B)
			if not verify(b.page=="orders" and b.current().id==e.id,"Return to "+e.name):return
		if e.details.get("primary",{}).get("page")=="port":
			# Invalidate only the page’s cached destination. The installed pad
			# and save are untouched, and the refreshed entry should recover.
			b.current().details.primary.args.id=-1
			b.accept("apply")
			verify(b.page=="orders" and b.current().id==e.id and b.current().details.primary.args.id>0,"Reject a stale pad")
		var before:int=w.port.flights
		var batch:String=w.ops.forge.get("key","")
		match i%3:
			0:await tap(KEY_ENTER)
			1:await pad(JOY_BUTTON_A)
			2:
				if not await click("apply"):return
		if not verify((b.page!="orders" or b.tab!=0) and not b.rows.is_empty(),"Open "+e.verb):return
		if e.id.begins_with("flight/") or e.id=="orbital":
			var id:int=w.port._pad()
			if id:
				verify(b.page=="port" and b.context.id==id,"Focus the installed pad")
				if e.id=="flight/mars" and w.port.flights<2:
					verify(e.note=="Second flight required" and e.verb=="Service watch","Show the pending second docking before Mars")
				if e.verb=="Service watch":
					verify(b.context.get("turnaround",false),"Pass the pad to Service watch")
					if "Service" in w.port.get_script().get_script_constant_map():
						verify(b.current().id=="watch" and b.title=="Service watch","Display the integrated service desk")
				if e.verb=="Flight checks":verify(b.context.get("checklist",false),"Open the holds")
				if e.verb in ["Review launch","Review flight 02"]:verify(b.current().id=="launch","Review the flight")
			else:verify(b.page=="plan" and b.context.design=="pad","Plan a missing pad")
			verify(w.port.flights==before and not w.port.in_flight(),"No flight from the order book")
		if e.id=="goal/craft":verify(b.page=="craft" and batch==w.ops.forge.get("key",""),"No batch started")
		if e.id=="goal/belt":verify(b.page=="links" and b.current().id=="belt","Inspect the belt tool")
		if b.page=="orders":
			if b.tab==4:await pad(JOY_BUTTON_RIGHT_SHOULDER)
			elif b.tab==1:await tap(KEY_Q)
			if not verify(b.tab==0,"Return from the destination tab") or not await _row(e.id):return
		else:await tap(KEY_ESCAPE)
		if not verify(b.page=="orders" and b.current().id==e.id,"Restore "+e.name):return
	if not await click("era/4"):return
	verify(b.page=="orders" and b.tab==2 and b.current().id=="4","Era strip still selects the framed unlocks")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	var args:=OS.get_cmdline_user_args()
	if "--fresh" in args:
		if not await fresh():finish();return
	else:
		await tap(KEY_ENTER)
		if not await settle():finish();return
	w=shell.world
	w.book.interface_scale=1.25 if "--large" in args else 1.
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var packing:Dictionary=w.pilot.packing.duplicate(true)
	var deliveries:Dictionary=w.career.deliveries.duplicate()
	await tap(KEY_TAB)
	if not await pick("orders"):finish();return
	if "--paid" in args:await _paid()
	if "--matrix" in args and "--fresh" in args:await _matrix()
	else:await _live()
	verify(cargo==w.pilot.cargo and packing==w.pilot.packing,"Preserve the pack and packing list")
	verify(deliveries==w.career.deliveries,"No stock handed over")
	finish()

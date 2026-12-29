extends "res://tests/frontier/transactions.gd"
## Purpose-built positions, stock and power failures. relay_shift.gd and
## relay_field.gd exercise the desk and camera in a normal paid campaign.
const Access:=preload("res://scripts/frontier/sim/relay_access.gd")
var mast:=0
var next:=0
var front:=0
var rear:=0
var far:=0

func _ground(point:Vector3)->bool:
	var hit:Dictionary=w.cast_ray(point+Vector3.UP*24.,point-Vector3.UP*24.)
	return hit and hit.collider in w.geo._surface._colliders.values() and absf(hit.position.y-w.geo.height(point.x,point.z))<.32

func _settled(feet:Vector3,eye:Vector3,rim:=Vector3.INF)->bool:
	# Fixed-fps headless frames can run faster than the mesh workers.
	var start:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<10000:
		w.geo.follow(feet,eye,rim)
		await wait()
		if not w.geo._surface._tasks:break
	await wait(3)
	return verify(not w.geo._surface._tasks,"Survey the actual cut faces")

func crossing()->void:
	# An edited crater straddles four tiles in the negative quadrant.
	# Look from outside the working radius so the lens is not the focus.
	var feet:Vector3=w.actor.position
	var rim:Vector3=w.geo.ground(Vector2(-992.,-704.))
	var eye:=rim+Vector3(93.,25.,0.)
	var terrain=w.geo._surface
	var tile:Vector2i=w.geo.Bed.key(rim.x,rim.z)
	var far_tile:=Vector3i(tile.x-64,32,tile.y)
	var home_tile:Vector2i=w.geo.Bed.key(feet.x,feet.z)
	var prior:Dictionary=terrain._colliders.duplicate()
	var quote:Dictionary=w.geo.edit({"pos":rim,"size":Vector3.ONE*6.,"mode":"dig"})
	if not verify(quote.ok and w.geo.height(rim.x,rim.z)<rim.y-2.5,"Prepare an actual cut across the tile boundary"):return
	w.geo.follow(feet,eye)
	await wait(3)
	verify(not terrain._colliders.has(tile) and not _ground(rim),"A passive camera never requests remote terrain physics")
	if not await _settled(feet,eye,rim):return
	verify(terrain._colliders[home_tile]==prior[home_tile],"Preserve the actor's original collider")
	verify(not _ground(eye),"Keep collision around the mast rather than the lens")
	verify(terrain._tiles.has(far_tile),"Far edge stays in the detailed mesh at full pan")
	for d:Vector3 in [Vector3.ZERO,Vector3(.03,0,.03),Vector3(-.04,0,.02),Vector3(.03,0,-.03),
			Vector3(-.02,0,-.02),Vector3.RIGHT*35.97,Vector3.FORWARD*35.97,Vector3.LEFT*35.97]:
		verify(_ground(rim+d),"Real terrain below "+str(rim+d))
	var total:int=terrain._colliders.size()
	w.geo.follow(feet,eye)
	await wait(3)
	verify(not terrain._colliders.has(tile) and not _ground(rim),"Drop far collision even when neither observer moved")
	for i in 3:
		if not await _settled(feet,eye,rim):return
		verify(total==terrain._colliders.size() and _ground(rim),"Revisit without duplicate terrain or stale cuts")
		w.geo.follow(feet,feet)
		await wait(2)
	w.geo.follow(feet,eye,rim)
	if not await _settled(feet,feet):return
	verify(terrain._colliders.size()==prior.size() and not _ground(rim),"A late worker cannot restore a closed relay")

func camera_sites()->bool:
	at(22.,-25.)
	var parts:=[piece("mast"),piece("depot",Vector3.RIGHT*9.),piece("depot",Vector3.LEFT*18.),
		piece("depot",Vector3.RIGHT*27.),piece("mast",Vector3.FORWARD*10.)]
	mast=w.next_id
	front=mast+1
	rear=mast+2
	far=mast+3
	next=mast+4
	w.unlimited=true
	var error:String=works.place(parts)
	w.unlimited=false
	if not verify(error=="","Install two masts and three depots · "+error):return false
	for id in range(mast,next+1):w.net.machines[id].powered=true
	works.rename("Lookout",mast)
	works.rename("Supply shed",rear)
	w.pilot.cargo={"frame":38}
	w.net.machines[front].stock={"frame":4}
	w.net.machines[rear].stock={"frame":8}
	w.net.machines[far].stock={"frame":80}
	return true

func select_mast()->Dictionary:
	var b=w.book
	b.open("sites")
	b.change_tab(1)
	return b.current().details.relay

func camera_use()->void:
	var kit=w.work
	w.actor.position=foundation+Vector3.BACK*22.
	if not verify(kit.survey(mast),"Local survey can start before the first visit"):return
	kit.tilt=-1.54
	kit.altitude=9.
	kit.orbit(0.,false)
	await wait(3)
	w._survey()
	verify(w._target==mast,"The survey ray actually hits the dish")
	await tap(KEY_E)
	verify(not w.book.visible and not w.pilot.visited.has(mast),"Survey Use cannot reach the dish or claim a visit")
	w.book.close()
	kit.cancel()
	await tap(KEY_E)
	verify(not w.book.visible,"Leaving survey retires the camera ray before the next physics tick")
	w.book.close()
	w.inspect(mast)
	verify(not w.pilot.visited.has(mast),"Inspecting the relay from a menu is not a visit")
	w.book.close()
	w.actor.position=foundation+Vector3.BACK*90.
	w.actor.comfortable=true
	verify(Access.report(w,mast).issue=="visit","Unvisited mast stays locked after leaving local view")
	w.actor.position=foundation+Vector3.BACK*12.
	w.inspect(mast)
	verify(w.pilot.visited.has(mast),"Physical inspection within 16 m registers the visit")
	w.book.close()

func camera_lines()->void:
	var kit=w.work
	var store:Dictionary=w.net.machines[front]
	var outside:Dictionary=w.net.machines[far]
	w.unlimited=true
	var belt:int=w.next_id
	var issue:String=works.connect_line({"kind":"belt","a":front,"b":far,"tier":1,"filter":"frame","via":[]})
	w.unlimited=false
	if not verify(not issue,"Install a test conveyor · "+issue):return
	var line:Dictionary=w.net.links[belt]
	w.actor.position=foundation+Vector3.BACK*90.
	w.actor.comfortable=true
	w.pilot.cargo={"wire":1}
	outside.stock.wire=1
	if not verify(kit.survey(mast) and kit.remote==mast,"Use the visited remote mast"):return
	kit.focus=line.path[0].lerp(line.path[-1],.5)
	kit.tilt=-1.54
	kit.altitude=6.
	kit.orbit(0.,false)
	w.net_view.refresh(w.camera.position)
	await wait(3)
	w._survey()
	verify(w._target==belt,"The remote survey ray actually hits the conveyor")
	await tap(KEY_E)
	verify(not w.book.visible,"Survey Use cannot operate equipment from the lens")
	w.book.close()
	var quote:Dictionary=works.upgrade_quote(belt)
	verify(quote.receipt.missing=={"wire":1},"Home inventory and unlinked stores cannot fund remote work")
	var before:=current()
	verify(works.upgrade(belt,2,quote)!="" and current()==before,"Reject an unfunded upgrade without a debit")
	if line.tier==1:
		store.stock.wire=1
		quote=works.upgrade_quote(belt)
		verify(quote.receipt.lines==[{"id":front,"parts":{"wire":1}}],"Charge the linked depot within reach of the line")
		var original:PackedVector3Array=line.path.duplicate()
		line.path.insert(1,foundation+Vector3.BACK*40.)
		verify(works.upgrade_quote(belt).error.contains("mast coverage") and works.route_quote(belt).error.contains("mast coverage"),"Check the entire remote conveyor including its bends")
		line.path=original
		store.powered=false
		before=current()
		verify(works.upgrade(belt,2,quote)!="" and current()==before,"Lost depot power invalidates the reviewed receipt")
		store.powered=true
		w.actor.comfortable=false
		verify(works.upgrade(belt,2,quote)!="" and line.tier==1,"Loss of breathable air blocks the upgrade")
		w.actor.comfortable=true
		kit.cancel()
		verify(works.upgrade(belt,2,quote)!="" and works.upgrade(belt,2)!="" and line.tier==1,"A disconnected survey cannot fall back to carried stock")
		kit.survey(mast)
		w.inspect(belt)
		w.book.invoke("upgrade",false)
		if verify(w.book.page=="capacity" and w.book.current().id=="grade/2","Review the single-line tier through Network"):
			await tap(KEY_ENTER)
			verify(line.tier==2 and not store.stock.has("wire") and outside.stock.wire==1 and w.pilot.cargo=={"wire":1},"Fit the line once with depot stock only")
		w.book.close()
	kit.cancel()
	works.dismantle(belt)
	outside.stock.erase("wire")
	w.pilot.cargo={"frame":38}
	w.actor.comfortable=false
	w.pilot.visited.erase(mast)

func local()->void:
	w.actor.position=foundation+Vector3.BACK*4.
	w.actor.comfortable=false
	w.sandbox=false
	w.career.era=4
	w.career.tech.erase("robotics")
	w.net.machines[mast].powered=false
	var near:=select_mast()
	verify(near.issue=="power" and not near.online,"No local view of a dead camera")
	w.book.close()
	verify(w.work.survey() and w.work.mast==next and not w.work.remote,"Second powered camera behind a dead mast")
	var local_view:Dictionary=w.visor.scope.read(w)
	verify(local_view.id==next and not local_view.remote and local_view.nodes.is_empty(),"The local camera does not impersonate a remote supply account")
	verify(w.visor.Scope.screen(Vector3.RIGHT,-PI*.5).is_equal_approx(Vector2.UP) and w.visor.Scope.screen(Vector3.FORWARD,-PI*.5).is_equal_approx(Vector2.LEFT),"Pan east, keeping east ahead of the camera and north on the left")
	verify(not w.work.survey(mast) and w.work.mast==next,"Explicit requests never fall back to another relay")
	w.net.machines[mast].powered=true
	w.actor.position=foundation+Vector3.BACK*36.
	verify(Access.nearby(w)==mast,"Inclusive local survey boundary")
	var q:=select_mast()
	verify(not q.remote and q.issue=="" and q.mast_name=="Lookout","A powered mast alone grants local survey through 36 m")
	var pin:Dictionary=w.pilot.pin.duplicate()
	w.actor.position+=Vector3.BACK*.01
	w.book.secondary()
	verify(w.book.visible and w.work.mast==next and w.pilot.pin==pin,"Do not substitute a remote or marking action for a local view")
	verify(w.book.current().details.relay.issue=="visit","A local survey does not register a first visit")
	w.book.close()
	w.work.cancel()
	w.book.open("blueprints")
	verify(w.book.current().id=="new","Local design recording remains available")
	var outside:Vector3=w.actor.position
	w.actor.position=foundation+Vector3.BACK*4.
	w.book.open("station",{"id":mast})
	for i in w.book.rows.size():
		if w.book.rows[i].id=="mast":w.book.choose(i)
	verify(w.book.current().verb=="Local view" and w.book.current().details.has("relay"),"Station inspection uses the same camera checks")
	w.book.invoke("mast",false)
	verify(not w.book.visible and w.work.mast==mast and not w.work.remote,"Local camera from Operation")
	w.work.cancel()
	w.book.close()
	w.actor.position=outside

func link()->void:
	w.pilot.visited[mast]=true
	works.timers[front]=3.
	var q:=Access.report(w,mast)
	verify(q.issue=="research" and q.depot==rear and q.stores==1 and q.stock=={"frame":8},"Ignore a closer commissioning depot, an outlying depot and the field pack")
	verify(works.remote_ok(mast) and not w.work.survey(mast),"Link alone cannot start remote construction")
	w.net.machines[rear].powered=false
	q=select_mast()
	verify(q.issue=="depot" and q.depot==front and not q.powered and q.stock.is_empty(),"Closest offline store and no usable stock")
	w.net.machines[rear].powered=true
	w.book.secondary()
	verify(w.book.visible and not w.work.mast and w.pilot.pin.is_empty(),"A supply change cannot redirect a depot pin to another action")
	w.book.secondary()
	verify(w.book.page=="research" and w.book.current().id=="tech/robotics" and not w.career.has("robotics"),"Review Robotics without installing")
	w.book.back()
	w.career.tech.robotics=true
	w.book.secondary()
	verify(w.book.visible and w.book.current().details.relay.issue=="air","An outdoor operator still needs a breathable room")
	verify(not w.book.current().aux and w.book.current().description.contains("No usable airlock"),"Never direct an operator to a dead or absent lock")
	w.book.close()
	w.actor.comfortable=true
	w.net.machines[rear].stock={}
	w.work.select("selection")
	w.work.selection.append(front)
	verify(Access.report(w,mast).issue=="project" and not w.work.survey(mast) and w.work.selection==[front],"Protect an in-progress recording on foot")
	w.work.cancel()
	q=select_mast()
	verify(not q.issue and q.stores==1 and not q.stock and not q.designs,"Empty stock and no designs permit a remote survey")
	w.book.secondary()
	verify(not w.book.visible and w.work.remote==mast and w.work.mast==mast,"Open the selected camera")
	w.book.open("blueprints")
	verify(w.book.current().id=="blueprints","Explain how to record a first design on foot")
	w.actor.comfortable=false
	w.work.orbit(0.,false)
	verify(not w.work.mast and not w.work.remote,"Loss of atmosphere disconnects the camera")
	w.book.rebuild()
	verify(w.book.current().id=="disconnect" and not w.work.tool,"A vanished link cannot turn a remote preview into a local build")
	w.book.close()
	w.actor.comfortable=true
	w.career.tech.erase("robotics")
	w.sandbox=true
	verify(w.work.survey(mast),"Sandbox waives only the research gate")
	w.net.machines[rear].powered=false
	w.work.orbit(0.,false)
	verify(not w.work.mast and not w.work.remote,"Loss of the last powered supply disconnects the camera")
	q=select_mast()
	w.book.secondary()
	verify(not w.book.visible and w.pilot.pin.get("site")==front and w.pilot.pin.pos==works.sites[front].pos,"Mark precisely the closest in-range offline depot")
	w.net.machines[rear].powered=true
	works.timers.erase(front)

func billing()->void:
	var design:=[piece("deck",Vector3.RIGHT*17.)]
	var connected:Dictionary=w.net.machines[front]
	var distant:Dictionary=w.net.machines[rear]
	distant.stock={"frame":8}
	var q:=Access.report(w,mast)
	verify(q.stock=={"frame":12} and q.stores==2 and q.depot==front,"Sum each linked depot once")
	verify(q.origins.frame=={front:4,rear:8},"Show the split by physical store")
	verify(works.available(design[0].pos,mast)=={"frame":4},"Anchor must be in range of each charged depot")
	connected.stock={}
	verify(q.stock.frame==12 and Access.report(w,mast).stock.frame==8,"Reports are snapshots, refresh reads the physical stores")
	var no_stock:Dictionary=works.proposal(design,mast)
	verify(no_stock.get("supply_label")=="Depot %03d"%front,"The designated store is named when its supplies are short")
	reject(design,[],"Need",mast)
	connected.powered=false
	var out_of_reach:Dictionary=works.proposal(design,mast)
	verify(out_of_reach.get("supply_label","").contains("22 m"),"A linked depot can still be beyond the anchor's reach")
	connected.powered=true
	connected.stock={"frame":4}
	verify(w.work.survey(mast),"Return to the linked site")
	verify(works.place(design,mast)=="","Buy a remote deck")
	verify(connected.stock.is_empty() and distant.stock.frame==8 and w.net.machines[far].stock.frame==80 and w.pilot.cargo.frame==38,"Only the in-range local store pays")
	w.actor.position=foundation+Vector3.BACK*3.
	w.work.locked=true
	verify(not w.work.survey(next) and w.work.remote==mast,"Pinned geometry cannot follow a switch to another site")
	w.work.locked=false
	verify(w.work.survey(next) and w.work.mast==next and not w.work.remote,"Selecting a local view clears the old remote account")
	w.net.machines[next].powered=false
	w.work.orbit(0.,false)
	verify(not w.work.mast,"Mast power disconnects the local view")
	w.actor.position=foundation+Vector3.BACK*50.
	works.sites[front].pos=foundation+Vector3.RIGHT*22.
	works.sites[rear].pos=foundation+Vector3.LEFT*22.
	var exact:=Access.report(w,mast)
	verify(exact.depot==front and exact.stores==2,"22 m inclusive, stable tie by site number")
	works.sites[front].pos+=Vector3.RIGHT*.01
	works.sites[rear].pos+=Vector3.LEFT*.02
	q=select_mast()
	verify(not q.stores and q.depot==front and q.powered and q.issue=="depot","Powered but outside the radius")
	w.book.secondary()
	verify(w.book.page=="plan" and w.book.context.get("design")=="depot","Price a new depot without placing one")
	w.book.back()
	var old:Dictionary=w.pilot.pin.duplicate()
	var site:Dictionary=works.sites[mast]
	works.sites.erase(mast)
	w.book.invoke(str(mast),false)
	verify(w.book.visible and w.pilot.pin==old,"No stale navigation target after removal")
	works.sites[mast]=site

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.set_physics_process(false)
	await crossing()
	w.book.open("sites")
	w.book.change_tab(1)
	verify(w.book.current().get("id")=="design/mast","An empty registry explains local and remote access")
	w.book.invoke("design/mast",false)
	verify(w.book.page=="plan" and w.book.context.get("design")=="mast","Plan the first mast without placing it")
	w.book.close()
	if camera_sites():
		await camera_use()
		await camera_lines()
		local()
		link()
		billing()
	finish()

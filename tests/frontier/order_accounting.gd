extends SceneTree
## Real field book and bundle quote with a fixed stock snapshot.
const Book:=preload("res://scripts/frontier/ui/book.gd")
const Works:=preload("res://scripts/frontier/sim/works.gd")
const Net:=preload("res://scripts/frontier/industry/network.gd")

class QuotedWorks extends Works:
	var stock:Dictionary
	func workshop_stock(_pos:Vector3)->Dictionary:return stock

class Region:
	func texture():return null

class Yard extends Node:
	var works:=QuotedWorks.new()
	var net:=Net.new()
	var career:=preload("res://scripts/frontier/sim/career.gd").new()
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	var hab:=preload("res://scripts/frontier/hab/habitat.gd").new()
	var ops:=preload("res://scripts/frontier/sim/field_ops.gd").new()
	var controls:=preload("res://scripts/input/bindings.gd").new()
	var port:={"cards":{}}
	var freight:={"cards":{},"vehicle":0}
	var actor:={"position":Vector3.ZERO}
	var geo:=Region.new()
	var caches:={}
	var focus:={}
	var wheel:={"seam":false}
	var scouts:=0
	var audio=null
	var sandbox:=false
	func item(key:String)->String:return net.items[key].name
	func goods(parts:Dictionary)->String:
		var names:=PackedStringArray()
		for part in parts:names.append("%d × %s"%[parts[part],item(part)])
		return " · ".join(names)
	func era()->int:return 8
	func set_pointer(_on:bool)->void:pass
	func scan()->void:scouts+=1

var w:=Yard.new()
var b:=Book.new()
var checks:=0
var failures:=0

func _initialize()->void:exercise.call_deferred()

func verify(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
	return ok

func stock(free:Dictionary,arriving:Dictionary,pending:Dictionary,committed:Dictionary={})->void:
	var forecast:=free.duplicate()
	Net.merge(forecast,arriving)
	Net.merge(forecast,pending)
	w.works.stock={"free":free,"arriving":arriving,"pending":pending,"forecast":forecast,
		"immediate":free.duplicate(),"committed":committed,"ready":{},"cases":{}}

func select_row(id:String)->bool:
	var index:=b.rows.find_custom(func(e):return e.id==id)
	if not verify(index>=0,"Find "+id):return false
	b.choose(index)
	b._reveal()
	return true

func allocation(id:String,expected:Dictionary)->void:
	if not select_row(id):return
	verify(b.current().details.allocation==expected,id+" allocation "+str(b.current().details.allocation))

func tap(key:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	b.feed(event)

func pad(key:JoyButton)->void:
	var event:=InputEventJoypadButton.new()
	event.button_index=key
	event.pressed=true
	b.feed(event)

func painted()->void:
	b.queue_redraw()
	await process_frame
	await process_frame

func text_line(label:String)->Dictionary:
	for line in b.cap_texts:
		if line.s==label:return line
	return {}

func overlap_and_return()->void:
	stock({"wire":1,"ore":2},{"wire":1},{"wire":2},{"wire":2})
	var original:=w.works.stock.duplicate(true)
	w.pilot.packing={"item/cable":4,"item/coil":1,"item/cell":1,"item/wire":1}
	b.open("plan",{"packing":true,"portable":true})
	var quote:Dictionary=b.current().details.plan.duplicate(true)
	verify(quote.used.get("wire")==4,"One top-level wire and three input wire drawn from the snapshot")
	allocation("chain/wire/wire",{"free":1,"arriving":0,"pending":0,"planned":0})
	if not select_row("chain/coil/coil"):return
	tap(KEY_ENTER)
	# Cable is still closed, but has already consumed two forecast wire.
	allocation("chain/wire/coil/wire",{"free":0,"arriving":0,"pending":1,"planned":0})
	pad(JOY_BUTTON_A)
	if not select_row("chain/ore/coil/wire/ore"):return
	b.child("plan",{"item":"frame"})
	pad(JOY_BUTTON_B)
	verify(b.current().id=="chain/ore/coil/wire/ore","Return to the selected ingredient two levels deep")
	if not select_row("chain/cable/cable"):return
	tap(KEY_ENTER)
	allocation("chain/wire/cable/wire",{"free":0,"arriving":1,"pending":1,"planned":0})
	if not select_row("chain/cell/cell"):return
	tap(KEY_ENTER)
	allocation("chain/wire/cell/wire",{"free":0,"arriving":0,"pending":0,"planned":2})
	verify(b.rows[0].details.plan==quote and w.works.stock==original,"Opening branches leaves quote and supply unchanged")
	if not select_row("chain/ore/coil/wire/ore"):return
	stock({"wire":6,"ore":2},{},{})
	b.rebuild()
	verify(b.current().id=="chain/wire/coil/wire","A removed ingredient falls back to its nearest surviving parent")
	b.back()

func unowned()->void:
	stock({},{},{})
	b.open("plan",{"item":"inclusion"})
	if not select_row("chain/inclusion/inclusion"):return
	verify(b.current().verb=="Methods" and b.current().aux=="Sources","Unowned finds offer ways to look for the item")
	await painted()
	verify(not text_line("1 still needed").is_empty(),"No fabricated stock coverage for an unowned item")
	pad(JOY_BUTTON_X)
	verify(b.page=="sources" and b.context.item=="inclusion" and b.current().id=="empty","Sources keeps the requested item")
	pad(JOY_BUTTON_B)
	verify(b.current().id=="chain/inclusion/inclusion","Return from empty stock finder to the requested item")
	b.back()

func surplus()->void:
	stock({"wire":1},{"wire":5},{"wire":2})
	b.open("plan",{"item":"wire","n":2})
	b.change_tab(1)
	await painted()
	verify(b.current().note=="2 covered   /   2 required","The component list credits only the portion allocated to this order")
	verify(not text_line("Await 1").is_empty(),"Arriving wire cannot satisfy the build-ready count")
	verify(b.current().verb=="Find stock" and b.current().aux=="","One stock action replaces re-planning the same wire")
	tap(KEY_ENTER)
	verify(b.page=="sources" and b.context.get("item")=="wire","An incoming allocation opens its sources")
	b.back()
	verify(b.page=="plan" and b.tab==1 and b.current().id=="part/wire","Return to the covered component")
	b.change_tab(3)
	await painted()
	verify(not text_line("0 free after plan").is_empty(),"The plan allocates the one free wire")
	verify(not text_line("4 incoming   ·   2 funded after plan").is_empty(),"Future surplus keeps incoming and funded quantities distinct")
	b.back()

func compact()->void:
	stock({"wire":1000000},{"wire":1123456},{"wire":1234567},{"wire":345678})
	b.open("plan",{"item":"wire","n":4567890,"portable":true})
	for scale in [1.,1.25]:
		b.interface_scale=scale
		await painted()
		verify(b.get_window().size==Vector2i(960,540),"Headless book uses the 960 × 540 viewport")
		var end:=0.
		for label in ["1000000","1123456","1234567"]:
			var line:=text_line(label)
			if verify(not line.is_empty(),"Bill prints full %s at %.0f%%"%[label,scale*100.]):
				verify(line.x>=end,"Bill quantities have separate columns")
				end=line.x+line.w
		verify(not text_line("Incoming").is_empty() and not text_line("Funded").is_empty(),"Bill names the forecast sources")
		verify(text_line("345678").is_empty(),"Committed stock is absent from the bill allocations")
	var scan:=b.areas.filter(func(area):return area.id=="bill_scan/ore")
	if verify(scan.size()==1,"One mouse target for the missing mineral"):
		verify(b.hit(scan[0].rect.get_center()).id=="bill_scan/ore","Mineral scan cell is unobstructed")
		verify(Rect2(Vector2.ZERO,b.span).encloses(scan[0].rect),"Scan target fits the compact page")
	if select_row("chain/wire/wire"):
		await painted()
		verify(not text_line("3 per batch    ·    36.00 per min at nominal speed").is_empty(),"Branch shows product yield and rate")
		verify(b.cap_texts.any(func(line):return line.s.begins_with("403289 batches make 1209867")),"Large orders retain both batch count and total output at 125%")
		verify(not text_line("Committed to jobs").is_empty() and not text_line("345678").is_empty(),"Nearby committed stock has its own branch reading")
	b.change_tab(3)
	await painted()
	verify(not text_line("Runs/min").is_empty() and not text_line("12.00").is_empty(),"Capacity uses nominal runs per minute")
	b.change_tab(1)
	await painted()
	verify(not text_line("0 free after plan").is_empty(),"On-site surplus excludes quantities allocated in the forecast")
	b.change_tab(1)
	await painted()
	if scan.size()==1:
		var point:Vector2=scan[0].rect.get_center()
		var hit:=b.hit(point)
		if verify(hit.get("id")=="bill_scan/ore","Returning to the bill restores its mineral target"):
			w.wheel.seam=true
			w.focus={"item":"silica"}
			b._pointer_action(hit)
			verify(not b.visible and w.pilot.preferred=="ore" and w.scouts==1 and not w.wheel.seam and w.focus.is_empty(),"Bill mouse route scans the selected mineral")
	b.open("plan",{"item":"silica"})
	if select_row("chain/silica/silica"):
		w.wheel.seam=true
		w.focus={"item":"ore"}
		tap(KEY_ENTER)
		verify(not b.visible and w.pilot.preferred=="silica" and w.scouts==2 and not w.wheel.seam and w.focus.is_empty(),"Branch keyboard route scans the selected mineral")

func collection()->void:
	stock({"motor":2,"chassis":1,"traction":1},{},{})
	w.works.stock.immediate={"motor":1,"traction":1}
	w.works.stock.cases={"motor":1}
	b.open("plan",{"design":"kestrel","n":1})
	await painted()
	verify(b.current().details.goals=={"motor":2,"chassis":1,"traction":1},"Planner loaded the real Kestrel bill")
	verify(not text_line("2 of 4 ready to build").is_empty(),"Bill counts only stock the builder can draw")
	verify(b.current().details.pickups=={"motor":1,"chassis":1},"Only loose finished parts require collection")
	verify(not text_line("Finished parts to collect   ·   2").is_empty(),"Bill explains why the rover is not buildable yet")
	var find:=b.areas.filter(func(area):return area.id=="bill_find/chassis")
	if verify(find.size()==1,"A completed chassis has a single Find control"):
		var hit:=b.hit(find[0].rect.get_center())
		verify(hit.get("id")=="bill_find/chassis","No overlay covers the chassis action")
		b._pointer_action(hit)
		verify(b.page=="sources" and b.context.item=="chassis","Find opens chassis locations directly")
		b.back()
		verify(b.page=="plan" and b.current().id=="bill" and b.context.design=="kestrel","Back returns to the same bill")
	if select_row("chain/motor/motor"):
		await painted()
		verify(b.current().verb=="Find stock" and not text_line("Collect 1").is_empty(),"Show only the missing motor")
		tap(KEY_ENTER)
		verify(b.page=="sources" and b.context.item=="motor","Enter opens the same stock finder")
		pad(JOY_BUTTON_B)
		verify(b.current().id=="chain/motor/motor","Restore focus after checking a case")
	b.back()
	stock({"traction":1},{"chassis":1},{"motor":2},{"motor":5})
	b.open("plan",{"design":"kestrel","n":1})
	await painted()
	verify(b.current().details.pickups.is_empty(),"Immediate stock, committed jobs and forecast output are not pickups")
	verify(not b.areas.any(func(a):return a.id.begins_with("bill_find/")),"No pickup action for unmade or arriving parts")
	b.accept("bill_find/chassis")
	verify(b.page=="plan","An old click cannot open a superseded pickup")
	b.back()

func idle_batches()->void:
	var id:=48
	var old:Dictionary=w.pilot.cargo.duplicate()
	w.pilot.cargo={"ice":5}
	verify(w.net.add(id,"purifier",Vector3.ZERO,0.),"Place a walk-up ice purifier")
	w.works.sites[id]={"kind":"purifier","pos":Vector3.ZERO,"id":id,"yaw":0}
	var m:Dictionary=w.net.machines[id]
	m.recipe="clean_water"
	m.limited=true
	var options:Dictionary=b.stores._batch_choices(w,id)
	verify(options.get("ice","")=="purifier" and options.get("filter","")=="clean_water","Prefer the selected method, then a supplier for its ingredients")
	verify(not options.has("frame") and not options.has("water"),"Skip unrelated parts and liquids")
	verify(b.manifest.family_label(w,"ice")=="Samples" and b.manifest.family_label(w,"life_kit")=="Field kit","The stack heading follows its visible filter, not the art or production group")
	b.open("transfer",{"id":id})
	b.change_tab(1)
	if select_row("stack/ice"):
		await painted()
		verify(b.current().verb=="View batch" and not b.has_amount(),"Choose the batch before setting its quantity")
		verify(b.cap_texts.any(func(line):return line.s.begins_with("One batch")) and not text_line(w.goods(w.net.recipes.purifier.outputs)).is_empty(),"The purifier preview shows its single-batch yield")
		verify(b.cap_texts.any(func(line):return line.s.contains("Needs 1 × Water ice")),"Show the required input even at 125%")
		verify(w.pilot.cargo.ice==5 and m.jobs.is_empty(),"The preview does not edit inventory or release an order")
	b.close()
	verify(w.ops.transfer(1,id,"ice",5).begins_with("No active order") and not m.stock and w.pilot.cargo.ice==5,"Manual refusal identifies the idle queue")
	m.recipe="nitrogen"
	verify(b.stores._batch_choices(w,id).get("ice","")=="nitrogen","A repeat visit should keep the active compatible recipe")
	m.recipe="clean_water"
	m.limited=false
	verify(b.stores._batch_choices(w,id).is_empty(),"Continuous machines retain normal transfers")
	m.limited=true
	w.actor.position=Vector3(13.,0.,0.)
	verify(b.stores._batch_choices(w,id).is_empty(),"Walking away disables the batch link")
	w.actor.position=Vector3.ZERO
	var msg:String=w.net.enqueue_list(id,{"purifier":1},w.era())
	verify(msg=="" and b.stores._batch_choices(w,id).is_empty(),"Live orders go straight to loading")
	verify(w.net.manual_space(id,"ice")==1,"A single melt requires exactly one ice parcel")
	w.net.remove(id)
	w.works.sites.erase(id)
	w.pilot.cargo=old

func exercise()->void:
	root.disable_3d=true
	root.content_scale_size=Vector2i(960,540)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size=Vector2i(960,540)
	RenderingServer.render_loop_enabled=true
	root.add_child(w)
	# Use the real vehicle bill without creating a live rover or route.
	var fleet:=preload("res://scripts/frontier/play/freight.gd").new()
	w.freight.cards=fleet.cards.duplicate(true)
	fleet.free()
	w.works.setup(w)
	w.controls.configure()
	w.ops.w=w
	w.add_child(b)
	b.setup(w)
	b.set_process(false)
	b.interface_scale=1.25
	b.capturing=true
	var cargo:=w.pilot.cargo.duplicate()
	overlap_and_return()
	await unowned()
	await surplus()
	await collection()
	await compact()
	await idle_batches()
	verify(w.pilot.cargo==cargo and w.net.machines.is_empty() and w.ops.forge.is_empty() and w.pilot.checklist.is_empty(),"Planner actions never spend, queue or pin")
	w.free()
	await process_frame
	print("Order accounting   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)

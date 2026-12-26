extends "res://tests/sim/yard.gd"
const Orders:=preload("res://scripts/session/orders.gd")
const Line:=preload("res://scripts/sim/production.gd")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	var order:=Orders.new()
	order.setup(yard)
	yard.frames=18
	var h:=install("hearth",17.,-8.)
	var d:=install("depot",27.5,-14.)
	var home:Dictionary=yard.units[h]
	var depot:Dictionary=yard.units[d]
	var goods:Dictionary=depot.stock
	var far:=Vector3.ZERO
	var feet:Vector3=home.position.lerp(depot.position,.5)
	var outside:=order.dock_preview(depot)
	check(not outside.direct and is_equal_approx(outside.metres,12.1),"Operator layout 12.11 m")
	check(order.dock_preview(home).gap==outside.gap,"Preview from either end")
	check(order.dock_distance(12.0001)>12.,"No misleading rounding at boundary")
	yard.phase=2
	Line.add(goods,order.stage().goods)
	check(order.deliver(h,feet,far)==0 and "12.1 m" in order.last_error,"Overlapping reach is not a direct payment")
	check(order.load_order(d,far,feet,false,false)==0 and yard.pack.is_empty(),"No remote pickup into pack")
	var quote:=order.lift(d,false)
	check(quote.count==4 and quote.available==14 and Line.mass(quote.load)==133.,"First load fits")
	check(goods==order.stage().goods,"Price check is read-only")
	check(order.load_order(d,feet,far,false,false)==4 and yard.pack==quote.load,"Execute quote")
	check(order.load_order(d,feet,far,false,false)==0 and "Unload" in order.last_error,"Full pack")
	check(order.deliver(h,feet,far)==4,"One hand-carried payment")
	var old:Vector3=depot.position
	depot.position=home.position+Vector3.RIGHT*12.
	check(order.dock_preview(depot).direct,"Inclusive boundary")
	check(order.deliver(h,feet,far)==10,"Identical range at payment")
	check(order.delivered==order.stage().goods and goods.is_empty(),"Exact stock and receipts")
	depot.position=old
	order.delivered.clear()
	yard.truck.ice=1
	check("Kestrel" in order.pickup_hint(h,"",far),"Explain a distant rover")
	check("Kestrel" not in order.pickup_hint(h,"water",far),"Respect single-good transfer")
	yard.truck.clear()
	yard.phase=1
	yard.printed.frame=11
	yard.frames=7
	goods.frame=8
	check(order.lift(d,false).load=={"frame":4},"Deduct portable build frames and cap by production")
	check(order.load_order(d,feet,far,false,false)==4 and yard.frames==11,"Use portable frame storage")
	check(order.load_order(d,feet,far,false,false)==0 and goods.frame==4,"Do not load portable frames twice")
	yard.phase=5
	var plan:={"kind":"launch","position":Vector3.ZERO,"yaw":PI*.5}
	var apron:=Catalog.receiving(plan.kind,plan.position,plan.yaw)
	depot.position=apron+apron.normalized()*10.
	check(depot.position.length()>12. and order.dock_preview(plan).direct,"Use the physical L01 receiving stand")
	depot.position=apron+Vector3(9.,8.,0.)
	check(not order.dock_preview(plan).direct,"Vertical separation counts")
	yard.sandbox=true
	check(order.dock_preview(plan).is_empty() and order.lift(d,false).count==0,"No order prompts in sandbox")
	print("Docking geometry and manifests. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))

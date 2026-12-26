extends "res://tests/visual/continuity.gd"
## Product markings are visible on a moving carrier, the rover rack and
## salvaged goods. Exercise the mass and state transitions in a sandbox.
const Freight:=preload("res://scripts/structures/freight.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Carrier:=preload("res://scripts/structures/sled.gd")
const PRODUCTS:=["pump","winding","cloth","wafer","resin","oxygen_liquid"]


func verify_marks() -> void:
	var car:=Carrier.new()
	game.add_child(car)
	car.make({},45.)
	car.position=Vector3(-10,10,10)
	for item:String in Catalog.CARGO:
		car.load_carrier(item)
		check(car.payload==item and car.boxes.size()==2,"Paired LODs "+item)
		check(car._crate_cache.size()<=3,"Cache bounded")
		var package:Node3D=car.boxes[0]
		if Catalog.CARGO[item].art.begins_with("cargo/"):
			var marks:=package.find_children("ProductStencil","Label3D",true,false)
			check(marks.size()==2 and marks[0].text==Catalog.CARGO[item].code,"Package ID "+item)
			check(car.boxes[1].find_child("ProductStencil",true,false)==null,"Skip distant labels "+item)
			var mat:Material=package.find_child("ColorBand",true,false).get_surface_override_material(0)
			check(mat==Freight._bands[item],"Product band assigned")
		car.observe(Vector3(20,5,-97))
		check(not car.car[0].visible and car.car[1].visible,"Distant package")
		car.observe(Vector3.ZERO)
		check(car.car[0].visible and not car.car[1].visible,"Near package")
		await tick(1)
	car.queue_free()


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	while root_app.loading: await tick(2)
	game=root_app.world
	game.visor.compact=true
	await tick(89)
	await verify_marks()
	var dock:int=game.yard.construct("depot",Vector3(-9.5,0.,-12.),0.)
	if dock<=0:
		fail("Loading site "+game.yard.last_error)
		await root_app.shutdown(1)
		return
	var u:Dictionary=game.yard.units[dock]
	var rover=game.pilot.rover
	var position:Vector3=rover.position
	var at:Vector3=u.position+Vector3(0,0,5.)
	for item in PRODUCTS: u.stock[item]=1
	await tick(207)
	check(position.distance_to(u.position)<game.yard.DOCK_RADIUS,"Dock radius")
	game.actor.warp(game.field.ground(Vector2(-11.4,.62))+Vector3.UP*.056)
	await tick(32)
	await face(rover.position+Vector3(0,1.58,1.78))
	capture("before")
	tap(KEY_F)
	await tick(4)
	check(game.lamp.visible,"Work light over shaded rack")
	for item:String in PRODUCTS:
		check(game.yard.take(dock,item,at,rover.position,true)==1,"Load "+item)
		await tick(5)
		check(rover.art.current_cargo==item,"Visible "+item)
		check(rover.art.stowed.global_position.distance_to(rover.art._part("CargoAnchor").global_position)<.004,"Loaded in rack")
		check(is_equal_approx(rover.load_kg,Line.mass(game.yard.truck)),"Actual mass")
		capture("load_"+item)
		check(game.yard.put(dock,item,at,rover.position,true)==1,"Unload "+item)
		await tick(2)
		check(rover.art.current_cargo=="" and rover.load_kg==0.,"Stow sample cases")
	var stash:=Vector3(-20.,0.,-14.)
	game.actor.warp(game.field.ground(Vector2(-18.,-10.))+Vector3.UP*.06)
	for i in PRODUCTS.size():
		var p:Vector3=game.field.ground(Vector2(stash.x+1.28*i,stash.z))
		var box:=Freight.item(PRODUCTS[i])
		game.add_child(box)
		box.position=p
		box.rotation.y=-.65
	await tick(24)
	await face(stash+Vector3(3.2,.71,0.))
	capture("packages")
	game.actor.warp(game.field.ground(Vector2(-18.3,-12.15))+Vector3.UP*.04)
	await tick(12)
	await face(stash+Vector3(1.3,.49,0.))
	capture("mark")
	print("Marked freight and Kestrel rack. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))

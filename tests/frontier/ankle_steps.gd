extends "res://tests/frontier/clasts.gd"
## Reproduce a blocked sprint with the actual Frost Basin rock, then isolate
## the boot, helmet and service pack against controlled contact surfaces.
const Suit:=preload("res://scripts/actors/eva.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const FRAME:=1./60.
var actor:=Suit.new()
var jumps:=0

func _advance(start:Vector3,ticks:int,run:=false,yaw:=0.,low:=false,indoors:=false)->Dictionary:
	actor.warp(start,yaw)
	actor.comfortable=indoors
	actor.resume_crouch(low)
	for i in 12:
		await physics_frame
		actor.travel(FRAME,Vector2.ZERO,false,false,low,true)
	expect(actor.is_on_floor(),"Grounded before moving")
	var result:={"crest":-INF,"high":actor.position.y,"stall":0,"lift":0.,"first_air":-INF,"toe":0.,"camera":0.}
	for i in ticks:
		await physics_frame
		var old:=actor.position
		var lens:=actor.eye_transform().origin
		actor.travel(FRAME,Vector2.UP,run,false,low,true)
		var change:=actor.position-old
		result.high=maxf(result.high,actor.position.y)
		if absf(actor.position.z+3224.854)<.08:result.crest=maxf(result.crest,actor.position.y)
		result.lift=maxf(result.lift,change.y)
		result.toe=maxf(result.toe,-change.z)
		result.camera=maxf(result.camera,absf(actor.eye_transform().origin.y-lens.y))
		if not actor.is_on_floor():result.first_air=maxf(result.first_air,actor.position.z)
		if i>14 and absf(change.z)<.001:result.stall+=1
		if result.stall>12:break
	result.end=actor.position
	return result

func _basin()->void:
	var region:=Region.new()
	region.configure(798855,2)
	region.set_quality(0)
	root.add_child(region)
	var patch:=region.ground(Vector2(3949,-3224))
	region.follow(patch)
	for i in 2:await physics_frame
	var stone:=region.target_rock(patch+Vector3(-.34,1.,-.85),Vector3.DOWN)
	var live:bool=stone.get("id")==Vector3i(3936,-3232,0)
	expect(live,"Selected the region's original hull")
	if live:
		var start:=region.ground(Vector2(3948.651,-3219.854))+Vector3.UP*.022
		var reference:=region.ground(Vector2(3950.651,-3219.854))+Vector3.UP*.022
		var clear:=await _advance(reference,135,true,deg_to_rad(1.))
		for run in [true,false]:
			if not run:start=Vector3(3948.571,-94.70858,-3224.461)
			var r:=await _advance(start,135 if run else 68,run,deg_to_rad(1.))
			print("Sprint" if run else "Walk"," · ",r.end," · ",r.stall," stalls · %.3f m camera rise"%r.camera)
			expect(r.end.z< -3226. and r.stall<3,"Pass the pilot's contact on 359 degrees")
			expect(r.crest> -94.59 and r.lift<=Suit.STEP_HEIGHT,"Step on the real crest")
			if run:expect(absf(clear.end.z-r.end.z)<.14,"Keep pace with the adjacent clear ground")
			expect(r.first_air==-INF and r.toe<.13,"Feet stay planted through the step")
			expect(r.camera<.1,"No camera jump")
	region.free()
	await process_frame

func _stone(parent:Node3D,height:float,steep:bool)->void:
	var hull:=ConvexPolygonShape3D.new()
	var points:=PackedVector3Array()
	var half:=.09 if steep else .28
	for x in [-.5,.5]:
		for z:float in [-half,half]:
			points.append(Vector3(x,-.08,z))
			points.append(Vector3(x,height+z if steep else height,z))
	hull.points=points
	var body:=Solid.fixed(parent,"Outcrop")
	var shape:=Solid.piece(body,Vector3.ZERO,hull)
	shape.set_meta(&"clast",Vector3i(1,1,1))

func _fixture(kind:String)->void:
	var stage:=Node3D.new()
	root.add_child(stage)
	Solid.box(Solid.fixed(stage,"Floor"),Vector3.DOWN*.5,Vector3(6,1,12))
	if kind=="wall" or kind=="Track":
		Solid.box(Solid.fixed(stage,kind),Vector3.UP*.1,Vector3(3,.2,.56))
	elif kind=="Line":
		Solid.strut(Solid.fixed(stage,kind),Vector3(-2,.106,.20),Vector3(2,.106,.20),.098)
	else:
		_stone(stage,.245 if kind=="high" else .122 if kind=="steep" else .195,kind=="steep")
	match kind:
		"helmet":Solid.box(Solid.fixed(stage,"Line"),Vector3(0,2.04,.5),Vector3(3,.2,4))
		"backpack":Solid.box(Solid.fixed(stage,"Line"),Vector3(0,1.914,1.02),Vector3(2,.074,.08))
		"barrier":Solid.box(Solid.fixed(stage,"Wall"),Vector3(0,1.35,.15),Vector3(3,2.7,.04))
		"cable":Solid.strut(Solid.fixed(stage,"Line"),Vector3(-2,2.,.4),Vector3(2,2.,.4),.055)
	var r:=await _advance(Vector3(0,.019,.66),85,false,0.,kind=="crouch",kind=="cabin")
	match kind:
		"step":
			expect(r.end.z< -1.5 and r.high>.18 and r.lift<=Suit.STEP_HEIGHT,"Walkable low solid cap")
			# At the sharp far edge the ordinary descent can take over.
			expect(r.first_air<-.28 and r.camera<.09,"Feet stay grounded through the crest")
			actor.warp(Vector3(0,.019,.66))
			for i in 12:
				await physics_frame
				actor.travel(FRAME,Vector2.ZERO,false,false)
			for i in 45:
				await physics_frame
				actor.travel(FRAME,Vector2.UP,false,i==0)
			expect(not actor.is_on_floor() and actor.position.y>.80 and actor.position.z>.58,"An intentional jump keeps its ballistic arc")
			expect(jumps==1 and actor.rail_step==Vector3.ZERO,"No vault impulse from a stone")
		"barrier":expect(r.end.z>=.17+Suit.RADIUS-.006,"Wall behind the toe remains solid")
		_:expect(r.end.z>.35 and r.high<.05,"No assisted step for "+kind)
	if kind in ["helmet","backpack","cable"]:
		stage.get_node("Line").free()
		for i in 60:
			await physics_frame
			actor.travel(FRAME,Vector2.UP,false,false,false,true)
		expect(actor.position.z<-.5,"Resume from rest after clearing "+kind)
	stage.free()
	await process_frame

func _run()->void:
	actor.make()
	root.add_child(actor)
	actor.push_off.connect(func():jumps+=1)
	await _basin()
	for kind in ["step","high","steep","wall","Track","Line","helmet","backpack","barrier","cable","cabin","crouch"]:
		await _fixture(kind)
	expect(jumps==1,"Only the requested jump pushes off")
	actor.free()
	await process_frame
	print("%d low rock checks · %d failures"%[checks,errors])
	quit(1 if errors else 0)

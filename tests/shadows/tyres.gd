extends "res://tests/soil/service.gd"
## Inspect real struts and the triangle directly under each rolling wheel.
## Replay with --approach in an isolated copy of the on-road campaign.
const Art:=preload("res://scripts/vehicles/hauler_art.gd")
var samples:=0
var contact_error:=0.
var grid_error:=0.
var min_contact:=0.
var max_contact:=0.


func triangle(point:Vector2,cell:float) -> float:
	var southwest:Vector2=(point/cell).floor()*cell
	var f:Vector2=(point-southwest)/cell
	if f.x+f.y>1.:
		southwest+=Vector2.ONE*cell
		f=Vector2.ONE-f
		cell=-cell
	return game.field.height(southwest.x,southwest.y)*(1.-f.x-f.y) \
		+game.field.height(southwest.x+cell,southwest.y)*f.x+game.field.height(southwest.x,southwest.y+cell)*f.y


func meter() -> void:
	var ground=game.valley.terrain
	for wheel:Node3D in truck.art.wheels:
		var footprint:=wheel.global_position-truck.global_basis.y*Art.RADIUS
		var at:=Vector2(footprint.x,footprint.z)
		var key:=Vector3i(floori(at.x/64.)*64,64,floori(at.y/64.)*64)
		if not ground._chunks.has(key):
			fail("Missing the wheel tile")
			return
		var cell:float=1. if ground._chunks[key].mesh==ground._detail else 64./ground._division
		var mesh_y:=triangle(at,cell)
		var gap:=footprint.y-mesh_y
		min_contact=minf(min_contact,gap)
		max_contact=maxf(max_contact,gap)
		grid_error=maxf(grid_error,absf(mesh_y-triangle(at,1.)))
		contact_error+=absf(gap)
		samples+=1


func inspect() -> void:
	await super.inspect()
	if failed:return
	expect(not task.loads.is_empty(),"Loaded truck")
	for i in 180:
		var eye:Vector3=game.yard.fleet.pose(task,game.yard._accum)*Vector3(4.,1.3,3.)
		game.camera.position=eye
		game.valley.update_view(eye,eye)
		game._advance_colony(1./60.)
		game.tracks.update(1./60.,game.camera.global_transform,game.pilot.rover,game.camp.trucks)
		meter()
		if i%6==0:await tick(1)
		if i==16:await watch(Vector3(-5.,.48,-3.13),Vector3(-1.82,.48,-1.9),37.,"tread")
		if i==133:await watch(Vector3(5.1,.62,3.54),Vector3(1.78,.5,.4),37.,"hubs")
	print("Contact  ",samples,"  resolution error ",grid_error,"  mean absolute gap ",contact_error/maxi(samples,1),
		"  range ",min_contact,"  ",max_contact,"  current loads ",task.loads)
	expect(samples==1440,"Check all eight tyres over three seconds")
	expect(grid_error<.0001,"Nearby tyres keep the one metre surface on all settings")

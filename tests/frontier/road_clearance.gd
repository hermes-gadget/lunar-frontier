extends "res://tests/frontier/return_freight.gd"
## Apply obstacles to the metered yard without creating a rendered vehicle.
const Watch:=preload("res://scripts/frontier/transit/road_clearance.gd")
var lot:Array=[]
func bodies()->Array:return lot

func _park(at:Vector3,yaw:=0.,name:="Kestrel")->void:
	lot=[Watch.shape(Transform3D(Basis(Vector3.UP,yaw),at),Watch.CAB,name)]

func _geometry()->void:
	_yard("terminal","wire")
	d.road_obstacles=bodies
	var line:Dictionary=d.lines[service]
	_park(Vector3(150.,0.,0.))
	var forward:Dictionary=d.road_ahead(line,0.,false,300.)
	var reverse:Dictionary=d.road_ahead(line,300.,true,300.)
	expect(forward.distance>142. and forward.distance<144. and absf(forward.distance-reverse.distance)<.1,"Symmetric headroom for a side-on rover")
	expect(d.road_ahead(line,0.,false,90.).is_empty(),"Do not stop for a vehicle beyond the braking horizon")
	_park(Vector3(150.,0.,5.),PI/2.)
	expect(d.road_ahead(line,0.,false,300.).is_empty(),"Parallel parking on the shoulder")
	_park(Vector3(150.,0.,5.),PI/4.)
	expect(not d.road_ahead(line,0.,false,300.).is_empty(),"The corner of a diagonal truck still crosses the lane")
	_park(Vector3(150.,-6.,0.))
	expect(d.road_ahead(line,0.,false,300.).is_empty(),"A tunnel below does not occupy the road above it")
	_park(Vector3(150.,6.,0.))
	expect(d.road_ahead(line,0.,false,300.).is_empty(),"A raised platform has its own level")
	_park(Vector3.ZERO)
	var cost:Dictionary=d.VEHICLE.terminal.duplicate()
	w.pilot.cargo=cost.duplicate()
	expect("loading bay" in d.add_vehicle(service) and w.pilot.cargo==cost and d.fleet.size()==1,"No second cab or debit on an occupied berth")

func _round_trip()->void:
	_yard("terminal","wire")
	d.road_obstacles=bodies
	var line:Dictionary=d.lines[service]
	expect(d.set_return(service,"ice")=="","Book the return direction")
	w.net.deposit(3,"wire",7)
	w.net.deposit(4,"ice",13)
	var v:Dictionary=d.fleet[car]
	_park(Vector3(15.,0.,0.),PI*.43)
	for i in 3000:
		_tick()
		if v.has("road_hold"):break
	expect(v.get("road_hold")=="Kestrel" and v.load==7 and v.mode=="home" and v.s==0.,"Occupied apron retains a paid load")
	var energy:float=v.battery_kj
	_tick(12)
	expect(not v.has("used_kj") and is_equal_approx(energy,v.battery_kj),"No traction charge taken while held")
	_save()
	d.road_obstacles=bodies
	w.transit=d
	line=d.lines[service]
	v=d.fleet[car]
	_tick(3)
	expect(v.get("road_hold")=="Kestrel" and v.load==7,"Reload while held on the socket")
	_park(Vector3(180.,0.,0.),PI*.27)
	if not _until("out"):return
	var peak:=0.
	var last:=0.
	var worst:=0.
	for t in 900:
		_tick()
		peak=maxf(peak,v.speed)
		worst=maxf(worst,last-v.speed)
		last=v.speed
		if v.speed==0. and v.get("road_hold")=="Kestrel":break
	print("STOP   ",v.s," m, peak ",peak," m/s, largest tick loss ",worst," m/s")
	expect(peak>12. and v.speed==0. and v.s>170. and v.s<174. and v.mode=="out","Brake on approach from cruise")
	expect(worst<=.28,"Controlled braking, including the last step")
	expect(not Watch.touches(d.pose(car),lot.front()),"No swept cab overlap at rest")
	var at:float=v.s
	var energy_after:float=v.used_kj
	_tick(160)
	expect(v.s==at and v.load==7 and v.used_kj==energy_after and not d.trips,"Preserve energy and cargo through a prolonged hold")
	_save()
	d.road_obstacles=bodies
	w.transit=d
	line=d.lines[service]
	v=d.fleet[car]
	_tick(2)
	expect(v.s==at and v.has("road_hold"),"Rebuild the stop after a mid-road save")
	lot.clear()
	if not _until("away"):return
	expect(v.used_kj==energy_after,"Resume without buying another outward trip")
	if not _until("return",true):return
	expect(d.trips==1 and line.delivered==7,"Unload once")
	_park(Vector3(100.,0.,0.),-.73,"Outrider")
	for i in 700:
		_tick()
		if v.has("road_hold") and v.speed==0.:break
	expect(v.get("road_hold")=="Outrider" and v.s>106. and v.s<110. and v.load==13,"Trailer blocks the return leg independently")
	lot.clear()
	if not _until("home"):return
	_tick(40)
	expect(d.trips==2 and d.delivered=={"wire":7,"ice":13},"Stable round trip without loss or duplication")

func _run():
	_geometry()
	_round_trip()
	w.free()
	print("Road clearance   ",checks," checks   ",faults," failures")
	quit(int(faults>0))

extends "res://tests/frontier/hab_pressure.gd"
## Test delivered services on the physical floor, independently of the
## control book. A label or an empty shell cannot grant a work bonus.
const Housing:=preload("res://scripts/frontier/sim/housing.gd")
var home:=Vector3(0.,.9,0.)
var room:=home+Vector3.BACK*9.
var power:={1:true}
var water:=0.

func irrigate(sources:Array,amount:float)->bool:
	if 1 not in sources or water<amount:return false
	water-=amount
	return true

func install(id:int,kind:String,at:Vector3,yaw:=0)->void:
	var part:={"id":id,"kind":kind,"pos":at,"yaw":yaw}
	var issue:String=h.validate(part)
	check(issue=="","Install "+kind+"   "+issue)
	h.place(part)

func extension()->void:
	h=Hab.new()
	h.water_supply=irrigate
	install(1,"hearth",home)
	h.tick(8.,power)
	check("workbench" in h.room_functions(1) and h.stations_at(home,"workbench")==[1],"Starter research remains available")
	check(h.fabrication_rate(home)==1. and h.recovery_rate(home)==1.,"Starter speeds")
	var hold:={"kw":5.21,"dock_paused":true}
	check(h.site_hint(1,hold)=="Breathable · Refill paused · 5.21 kW","Explain a held compressor at the dock")
	check(h.site_hint(1,{"kw":5.71})=="Breathable · 144 m³ · 5.71 kW","The paid load includes oxygen production")
	check(h.site_hint(1,{"kw":0.})==h.inspect(1).status,"Do not invent a zero reading before dispatch")
	install(2,"room",room)
	install(3,"workbench",room+Vector3(2.25,0.,-2.5),2)
	install(4,"clinic",room+Vector3(-2.25,0.,-2.5),2)
	install(5,"greenhouse",room+Vector3(2.25,0.,3.25))
	h.tick(124.,power)
	check(not h.working(2) and h.galley.beds[5].growth==0.,"No crops in a partly filled room")
	check(h.fabrication_rate(room)==1. and h.recovery_rate(room)==1.,"No service during filling")
	check(is_equal_approx(h.zones[2].air+h.zones[1].air+h.state[1].reserve,300.),"No fill gas from plants")
	h.supply(1,"cartridge",1)
	h.tick(126.,power)
	check(h.working(2) and h.galley.beds[5].growth==0.,"No credit for time before commissioning")
	check(h.site_hint(2,hold)==h.inspect(2).status,"Connected rooms keep their own readout")
	h.tick(3.,power)
	check(h.galley.beds[5].growth==0. and h.site_hint(5).contains("water"),"No crops without water")
	water=10.
	h.tick(1.,power)
	check(is_equal_approx(10.-water,.25/120.),"Metered irrigation")
	check(h.galley.beds[5].growth==1. and h.site_hint(5).contains("119 s"),"First active second")
	check(h.fabrication_rate(room)==1.5 and h.recovery_rate(room)==3.,"Local services active")
	check(h.fabrication_rate(home)==1. and h.recovery_rate(home)==1.,"Services do not leak across a hatch")

func cultivation()->void:
	var empty:float=h.demand()[1]
	var occupied:=[home,room,room+Vector3.RIGHT]
	var total:float=h.zones[2].air+h.zones[1].air+h.state[1].reserve
	h.zones[1].co2=.006
	h.zones[1].oxygen=.198
	h.tick(1.,power)
	check(is_equal_approx(h.zones[1].co2,.00594) and is_equal_approx(h.zones[1].oxygen,.19806),"Connected filtration, 60 ppm per second")
	h.tick(1.,power,occupied)
	check(is_equal_approx(h.demand()[1],empty+3.*.37),"One rack saves 120 W per person")
	install(6,"greenhouse",room+Vector3(-2.25,0.,3.25))
	h.tick(1.,power,occupied)
	check(is_equal_approx(h.demand()[1],empty+3.*.25),"Two racks save 240 W per person")
	install(7,"greenhouse",room+Vector3(0.,0.,.75))
	h.tick(1.,power,occupied)
	check(is_equal_approx(h.demand()[1],empty+3.*.25),"A third tray has no extra power credit")
	h.zones[1].co2=.006
	h.tick(1.,power)
	check(is_equal_approx(h.zones[1].co2,.00592),"Filtration caps at 80 ppm per second")
	check(is_equal_approx(h.demand()[1],empty),"Unoccupied systems draw their normal power")
	check(is_equal_approx(h.zones[2].air+h.zones[1].air+h.state[1].reserve,total),"Planting conserves air")
	var saved:Dictionary=h.save()
	h.tick(0.,{},occupied)
	check(h.save()==saved,"A zero step has no side effects")
	for pair in [["oxygen",.16],["co2",.012],["temperature",37.],["temperature",1.],["air",118.]]:
		h.restore(saved)
		h.zones[2][pair[0]]=pair[1]
		check(h.fabrication_rate(room)==1. and h.recovery_rate(room)==1.,"Suspend services   "+str(pair))
		h.tick(.1,power,occupied)
		check(h.galley.snapshot()==saved.galley,"Suspend growth   "+str(pair))
		if pair[0]!="air":check(is_equal_approx(h.demand()[1],empty+3.*.49),"No scrubber credit   "+str(pair))
	h.restore(saved)
	h.state[1].charge=0.
	h.tick(1.)
	check(h.breathable(room) and not h.working(2) and h.stations_at(room,"clinic").is_empty(),"An unpowered room is briefly breathable but offline")
	check(h.galley.snapshot()==saved.galley,"No crops through a blackout")
	h.restore(h.save())
	check(not h.working(2) and h.galley.snapshot()==saved.galley,"Load without consuming power or air")
	h.tick(.5,power)
	check(h.working(2) and h.galley.beds[5].growth==saved.galley.beds[5].growth+.5,"Growth resumes from its saved fraction")
	h.tick(3500.,power)
	check(h.galley.ripe(5) and h.galley.ripe(7) and not h.galley.harvests,"Ripe plants wait without automatic harvests")
	var retained:=water
	h.tick(55.,power)
	check(water==retained,"Mature crops do not waste water")
	saved.galley={"beds":{5:{"growth":NAN,"crop":"old"}},"servings":{3:{}}}
	h.restore(saved)
	check(h.galley.beds[5].growth==0. and not h.galley.servings,"Ignore damaged optional tray records and obsolete tables")

func access()->void:
	h=Hab.new()
	h.water_supply=irrigate
	install(1,"hearth",home)
	install(2,"room",room)
	install(3,"workbench",room+Vector3(2.75,0.,3.25),2)
	install(4,"lamp",room+Vector3(1.5,0.,3.25))
	h.tick(10.,power)
	h.supply(1,"cartridge",1)
	h.tick(16.,power)
	check(h.fittings.blocked.has(3) and h.fabrication_rate(room)==1.,"No repair bonus with the front and both ends blocked")
	h.remove(4)
	check(h.fabrication_rate(room)==1.5,"A cleared end restores access without a simulation tick")
	install(5,"greenhouse",room+Vector3(-2.25,0.,3.25))
	install(6,"lamp",room+Vector3(-2.25,0.,2.25))
	h.tick(10.,power,[home])
	var housing:=Housing.new()
	housing.survey(h,[1,2])
	check(h.fittings.blocked.has(5) and not housing.rooms.has("greenhouse"),"Crew and pilot agree on a blocked long edge")
	check(h.galley.beds[5].growth==0.,"An inaccessible rack earns no harvest")
	h.remove(6)
	h.tick(1.,power,[home])
	housing.survey(h,[1,2])
	check(housing.rooms.get("greenhouse")==2 and h.galley.beds[5].growth==1.,"Real access through the same aisle")
	h=Hab.new()
	h.water_supply=irrigate
	install(1,"hearth",home)
	install(2,"workshop",home+Vector3.BACK*10.)
	h.tick(10.,power)
	h.supply(1,"cartridge",1)
	h.tick(12.,power)
	var point:=home+Vector3.BACK*10.
	check(h.fabrication_rate(point)==1.5 and h.stations_at(point,"lab")==[2],"W03 has a full bench and analysis station")
	check(h.stations_at(point,"greenhouse")==[2] and h.galley.beds.has(2),"W03 supports a crop of its own")

func hall()->void:
	h=Hab.new()
	var id:=1
	for x in 3:
		for kind in ["pressure_floor","pressure_roof"]:
			h.place({"id":id,"kind":kind,"pos":Vector3(x*8,0. if kind=="pressure_floor" else 8.,0.)})
			id+=1
		for y in 2:
			for z in [-4,4]:
				h.place({"id":id,"kind":"pressure_wall","pos":Vector3(x*8,y*4,z)})
				id+=1
	for y in 2:
		for x in [-4,20]:
			h.place({"id":id,"kind":"pressure_wall","pos":Vector3(x,y*4,0.),"yaw":1})
			id+=1
	h.place({"id":31,"kind":"air_plant","pos":Vector3.ZERO})
	h.place({"id":32,"kind":"lab","pos":Vector3(14,0,0)})
	h.place({"id":33,"kind":"bunk","pos":Vector3(11,0,3.25)})
	h.drawers.deposit(33,"wire",1)
	h.supply(31,"air",19)
	h.tick(70.,{31:true})
	check(h.breathable(Vector3.RIGHT*2.) and h.zone_at(Vector3.ZERO)<0,"An active, rated hall")
	check(h.stations_at(Vector3.RIGHT*2.,"lab").is_empty(),"No lab at the opposite end of a factory")
	check(h.stations_at(Vector3(14.,4.,-1.5),"lab").is_empty(),"No lab through a floor")
	check(h.stations_at(Vector3(14.,0.,-1.5),"lab")==[32],"Walk up to the real hall bench")
	check(h.drawers.accessible(h,33,Vector3(11.,0.,2.2)) and not h.drawers.accessible(h,33,Vector3(11.,0.,4.7)),"Access from inside the hall only")
	h.remove(7)
	h.tick(.1,{31:true})
	check(h.stations_at(Vector3(14.,0.,-1.5),"lab").is_empty(),"A breach immediately disconnects the bench")
	check(h.drawers.holds[33]=={"wire":1} and h.drawers.accessible(h,33,Vector3(11.,0.,2.2)),"Walk up to the same drawer after losing the hull")
	check(not h.drawers.accessible(h,33,Vector3(11.,0.,4.7)) and not h.drawers.accessible(h,33,Vector3(11.,4.,2.2)),"No access through a wall or across a storey in vacuum")

func _initialize()->void:
	extension()
	cultivation()
	access()
	hall()
	print("Room services   ",n," checks   ",failures," failures")
	quit(int(failures>0))

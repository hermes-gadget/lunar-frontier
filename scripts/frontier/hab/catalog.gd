extends RefCounted
## Nominal sizes are in metres. Floor centres are on their walk surface.
## The port mask, in order, is forward (-Z), right, rear (+Z) and left.
const PAINT := ["#ed6b28","#48a799","#6aa6d6","#d2a444","#955f89","#e2ddcb","#344353"]
const N := 1
const E := 2
const S := 4
const W := 8
const DOCKS:=["bulkhead","half_bulkhead"]
const FEEDS:=["pressure_port","pressure_half_port"]
const LINERS:={"deck":"pressure_floor","half_deck":"pressure_half_floor","quarter_deck":"pressure_quarter_floor",
	"roof":"pressure_roof","half_roof":"pressure_half_roof","quarter_roof":"pressure_quarter_roof",
	"wall":"pressure_wall","half_wall":"pressure_half_wall","window":"pressure_glass"}

static func build() -> Dictionary:
	var d := {}
	_add(d,"hearth","Hearth H01","Home",0,Vector3(8,4,18),{"frame":4,"plate":4,"seal":4,"tiles":4,"liner":1,"regulator":1,"cartridge":1},"Home, suit rack and battery. Approach the striped ramp opposite its rear expansion collar.","module",S)
	_add(d,"corridor","Pressure corridor","Home",1,Vector3(4,4,4),{"frame":2,"plate":2,"seal":2},"Straight sealed passage with interlocked collars at both ends.","module",N|S)
	_add(d,"bend","Elbow corridor","Home",1,Vector3(4,4,4),{"frame":2,"plate":2,"seal":2},"Front and right collars turn the pressure line through 90 degrees.","module",N|E)
	_add(d,"crossway","Cross junction","Home",1,Vector3(4,4,4),{"frame":3,"plate":2,"seal":4},"Four automatic pressure collars. Unused faces stay sealed.","module",15)
	_add(d,"room","Living module","Home",1,Vector3(8,4,8),{"frame":4,"plate":4,"seal":4,"tiles":4},"Furnish freely. Inspect the room to name it, set its lighting and check walking space.","module",15)
	_add(d,"control","Control room","Home",2,Vector3(8,4,8),{"frame":4,"plate":4,"seal":4,"glass":4,"cable":2},"Panoramic observation room. Connect another module to its rear.","module",S)
	_add(d,"airlock","Auxiliary lock","Home",2,Vector3(4,4,4),{"frame":2,"plate":4,"seal":4,"wire":2},"Rear joins a collar or rated bulkhead. Front opens to vacuum.","lock",S)
	_add(d,"shaft","Pressure lift","Home",4,Vector3(4,8,4),{"frame":6,"motor":1,"steel":2,"seal":4},"Two connected levels. Call the carriage from either landing.","module",N|S)
	_add(d,"concourse","Glasshouse concourse","Home",3,Vector3(8,4,8),{"frame":6,"plate":2,"seal":5,"glass":7},"Daylit public hall with a glass roof and two opposite pressure collars. Furnish as a kitchen, garden or waiting room.","module",N|S)
	_add(d,"skybridge","Enclosed bridge","Home",3,Vector3(4,4,12),{"frame":6,"plate":2,"seal":6,"glass":6},"Twelve metre covered crossing with a glazed truss and pressure doors. Align with a collar at either end.","module",N|S)
	_add(d,"portico","Public entrance","Home",3,Vector3(8,4,8),{"frame":5,"plate":4,"seal":6,"glass":4,"wire":1},"Furnishable entrance hall with three pressure collars and a picture window. Add an airlock to reach the surface.","module",E|S|W)
	_add(d,"crew_wing","Crew quarters C02","Home",3,Vector3(8,4,10),{"frame":8,"plate":6,"glass":3,"seal":6,"cloth":4},"Shared galley, three berths and furnished workspaces. Attach in line.","module",N|S)
	_add(d,"workshop","Research wing W03","Home",4,Vector3(8,4,10),{"steel":4,"frame":6,"glass":4,"seal":6,"processor":2},"Laboratory, repair stations and propagation trays. Attach in line.","module",N|S)
	for data in [["deck","Factory plate",8,8,4],["half_deck","Half plate",4,8,2],["quarter_deck","Quarter plate",4,4,1]]:
		_add(d,data[0],data[1],"Structure",1,Vector3(data[2],.24,data[3]),{"frame":data[4]},"Walkable deck. Adjustable foundation shoes extend to the surface.","floor")
	_add(d,"wall","Wall","Structure",1,Vector3(8,4,.2),{"plate":4},"Factory cladding. Enclosed sheds remain in vacuum.","wall")
	_add(d,"half_wall","Half wall","Structure",1,Vector3(4,4,.2),{"plate":2},"Short factory wall on a four metre grid.","wall")
	_add(d,"window","Glazed wall","Structure",1,Vector3(8,4,.2),{"frame":1,"glass":2},"Observation glazing for an unpressurised building.","wall")
	_add(d,"gate","Hangar shutter","Structure",2,Vector3(8,4,.2),{"frame":2,"plate":2,"wire":1},"Raise the shutter for vehicles and freight.","wall")
	_add(d,"roof","Roof","Structure",1,Vector3(8,.24,8),{"plate":4},"Supported factory cap at wall-top height.","roof")
	_add(d,"half_roof","Half roof","Structure",1,Vector3(4,.24,8),{"plate":2},"Close a four metre bay. Upgrade the roof in place for pressure.","roof")
	_add(d,"quarter_roof","Quarter roof","Structure",1,Vector3(4,.24,4),{"plate":1},"Close a small service bay or a corner of a larger hall.","roof")
	_add(d,"foot","Foundation jack","Structure",1,Vector3(.64,4,.64),{"frame":1},"A four metre load-bearing jack.","column")
	_add(d,"beam","Truss beam","Structure",1,Vector3(8,.5,.48),{"frame":1},"Carries the floor above across an eight metre span.","beam")
	_add(d,"ramp","Vehicle ramp","Access",1,Vector3(8,4,8),{"frame":3,"plate":2},"Drive up one deck in the forward direction.","slope")
	_add(d,"stairs","Stairs","Access",1,Vector3(4,4,8),{"frame":2,"plate":1},"Climb four metres to the next deck.","slope")
	_add(d,"walkway","Catwalk","Access",1,Vector3(2,.24,8),{"plate":1},"Two metre inspection walkway.","floor")
	_add(d,"rail","Safety rail","Access",1,Vector3(4,1.1,.14),{"wire":2},"Edge protection for elevated floors.","rail")
	_add(d,"lift","Personnel lift","Access",3,Vector3(4,4,4),{"frame":3,"motor":1,"wire":2},"Stand on the carriage to change levels.","lift")
	for row in [
		["pressure_floor","Pressure deck",Vector3(8,.24,8),"floor",{"frame":4,"plate":4,"seal":4}],
		["pressure_half_floor","Half pressure deck",Vector3(4,.24,8),"floor",{"frame":2,"plate":2,"seal":2}],
		["pressure_quarter_floor","Quarter pressure deck",Vector3(4,.24,4),"floor",{"frame":1,"plate":1,"seal":1}],
		["pressure_roof","Pressure canopy",Vector3(8,.24,8),"roof",{"plate":4,"seal":4}],
		["pressure_half_roof","Half pressure canopy",Vector3(4,.24,8),"roof",{"plate":2,"seal":2}],
		["pressure_quarter_roof","Quarter pressure canopy",Vector3(4,.24,4),"roof",{"plate":1,"seal":1}],
		["pressure_wall","Pressure wall",Vector3(8,4,.2),"wall",{"plate":4,"seal":2}],
		["pressure_half_wall","Half pressure wall",Vector3(4,4,.2),"wall",{"plate":2,"seal":1}],
		["pressure_glass","Pressure glazing",Vector3(8,4,.2),"wall",{"glass":4,"seal":2}],
		["pressure_port","Sealed feed-through",Vector3(8,4,.2),"wall",{"plate":3,"seal":4,"cable":1}],
		["pressure_half_port","Half feed-through",Vector3(4,4,.2),"wall",{"plate":2,"seal":3,"cable":1}],
		["half_bulkhead","Half docking wall",Vector3(4,4,.2),"wall",{"plate":2,"seal":3,"motor":1}],
		["bulkhead","Lock docking wall",Vector3(8,4,.2),"wall",{"plate":3,"seal":4,"motor":1}]]:
		_add(d,row[0],row[1],"Pressure",5,row[2],row[4],"Rated boundary. Seal all six faces and install an air plant.",row[3])
		d[row[0]].rated=true
	for kind in DOCKS:d[kind].description="Fit an auxiliary lock outside this docking wall to enter a pressurised hall."
	for kind in FEEDS:d[kind].description="Rated crossing for cables, conveyors and pipes through a pressure wall."
	_furniture(d,"air_plant","Air plant",5,Vector3(2,2.4,1),{"pump":1,"scrubber":1,"steel":2},"Feed breathing air to fill a sealed factory. Escrow 25% for emergencies.")
	_furniture(d,"air_reservoir","Air reservoir",3,Vector3(1,2,1),{"frame":1,"seal":2,"plate":2},"Adds 1,000 units of reserve to a sealed room.")
	_furniture(d,"bunk","Berth",2,Vector3(2.25,1,.9),{"tiles":1,"plate":1},"A crew bed with a 12-slot personal drawer. Leave a clear path through a breathable room to Hearth.")
	_furniture(d,"mess","Galley table",2,Vector3(2,.92,1.5),{"plate":2},"Four places for tea or supper. Leave an aisle beside each bench for the crew.")
	_furniture(d,"workbench","Work bench",1,Vector3(2,1.5,.8),{"frame":1,"wire":2},"Fabricate 50% faster in this room. Supply power, air and a clear aisle to the bench.")
	_furniture(d,"lab","Analysis bench",4,Vector3(2,1.6,.9),{"glass":1,"processor":1},"Study field samples and recovered instruments.")
	_furniture(d,"clinic","Recovery cot",3,Vector3(2.25,1.5,1),{"medical":1,"cloth":1},"Use medical supplies to restore full health. Charge the suit battery three times faster in this powered room.")
	_furniture(d,"greenhouse","Cultivation rack",3,Vector3(2,2,.9),{"grow_bed":1,"nutrient":1},"Scrub carbon dioxide across connected rooms. Save 120 W per person with each of the first two racks.")
	_furniture(d,"observatory","Survey terminal",4,Vector3(1.6,1.6,.75),{"camera":1,"lenses":1},"Spend a survey credit from the lab to mark the nearest uncharted find of your chosen type.")
	_furniture(d,"recreation","Reading sofa",3,Vector3(2,1,1),{"cloth":2,"plate":1},"A quiet spot for two specialists between watches. Leave room in front of the seat.")
	_furniture(d,"chair","Chair",1,Vector3(.68,1,.7),{"plate":1},"Compact seat with colour-matched fabric.")
	_furniture(d,"lamp","Task light",1,Vector3(.42,1.6,.42),{"wire":1,"glass":1},"Warm floor light with a copper reflector.")
	_furniture(d,"plant","Planter",3,Vector3(.64,1,.64),{"nutrient":1},"A small reminder of Earth.")
	_furniture(d,"sign","Wayfinding sign",1,Vector3(1.6,1.6,.28),{"plate":1},"Identify a work area. Choose a colour for each route.")
	return d

static func _add(d:Dictionary,key:String,title:String,category:String,era:int,size:Vector3,cost:Dictionary,desc:String,shape:String,ports:=0)->void:
	d[key]={"name":title,"category":category,"era":era,"size":size,"cost":cost,"description":desc,"shape":shape,"ports":ports,"rated":false}

static func _furniture(d:Dictionary,key:String,title:String,era:int,size:Vector3,cost:Dictionary,desc:String)->void:
	_add(d,key,title,"Pressure" if key in ["air_plant","air_reservoir"] else "Furnishings",era,size,cost,desc,"furniture")

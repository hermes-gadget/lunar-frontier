extends RefCounted
## The cell remains a flexible, low-power starter. Specialists pay in floor
## space, sustained electrical demand and larger lots. Their dies use the
## same mass and the same material IDs as hand and short-run fabrication.
const Parts:=preload("res://scripts/frontier/industry/processes.gd")
const LINES:={
	"mill":["Rolling mill",2,"frame:3 plate:6 gear:2 bearing:2",7.2,Vector3(7.4,3.5,4.2),
		"Feed billets through powered rolls. Run paired lots of flat stock or roll structural channel with a return lane for offcuts."],
	"foundry":["Induction foundry",2,"frame:3 ceramic:4 coil:2 glass:2",11.4,Vector3(6.1,5.9,5.3),
		"Pour metal and ceramic batches. Cast rails and transfer the trimmed edges to a reclaim line."],
	"machine_shop":["Machine shop",2,"channel:2 motor gear:2 cable",8.6,Vector3(6.3,4.4,4.8),
		"Mill and fit drives, pumps and machine tools. Choose a short run at a cell or cut paired lots here."],
	"reclaimer":["Materials recovery",3,"frame:3 mesh:2 motor seal:3",4.2,Vector3(5.8,4.1,4.6),
		"Separate skins, offcuts and used parts. Sort metal for remelting or supply the settlement with recovered filters."],
	"pressure_shop":["Pressure vessel shop",3,"channel:2 cylinder:2 motor hose:2",8.9,Vector3(7.9,4.4,4.8),
		"Spin and weld a vessel, then test it under load. Produce airlocks, tanks and service kits."],
	"autoclave":["Composite autoclave",3,"channel:2 glass:2 heat_pipe:2 seal:3",9.8,Vector3(7.5,4.7,5.4),
		"Cure fibre and resin under pressure. Produce load-bearing skins for cabins, rovers and spacecraft."],
	"cleanroom":["Microelectronics lab",4,"panel:3 filter:4 glass:3 circuit:2",10.8,Vector3(6.6,4.8,5.6),
		"A sealed process chamber keeps dust off wafers. The surrounding hall may stay in vacuum. Batch sensors and navigation computers."],
	"coachworks":["Vehicle hall",4,"channel:4 drive_table:2 skin:2 harness:3",14.4,Vector3(10.8,6.3,7.4),
		"Mate running gear to a chassis. Build pressurised cabs, bogies and freight equipment for long routes."],
	"shipworks":["Spacecraft hall",6,"channel:6 drive_table:3 controller:2 superalloy:2",22.5,Vector3(13.4,9.8,9.4),
		"Fit propulsion, test the pressure shell and prepare modules for the ascent vehicle. A complete section takes a whole cargo slot."]
}
# Only normal dies can be transferred to a specialist. Recovered and
# expedition methods always honour their separate discovery requirements.
const DIES:={
	"mill":"plate tube foil mesh rope fasteners fin bracket grating strut spring pin extrusion wire truss railstock clad bellows",
	"foundry":"iron steel alloy fibre glass ceramic mirror_blank porcelain anode nickel_bar invar cermet superalloy silicon titanium",
	"machine_shop":"gear bearing axle stator coil winding motor drive impeller pump coupling manifold servo spindle gimbal blade bit",
	"reclaimer":"kit_recovery fines_filter",
	"pressure_shop":"drum cylinder hose seal_kit heat_pipe condenser heat_sink air_loop scrubber oxygen_pack vacuum_jacket valves cryoloop relief jacketed_line dewar",
	"autoclave":"panel felt sleeve cloth seal gasket dust_boot blanket vacuum_foil membrane separator_film graphite aerogel insulation shield tps",
	"cleanroom":"wafer circuit chip processor diode sensor memory board inverter oscillator transceiver encoder encoder_disc controller avionics camera tracker guidance radiation_chip beacon imu",
	"coachworks":"suspension rim chassis hauler traction alternator armature crawler stirling turbine",
	"shipworks":"flight_rack nozzle throat umbilical bulkhead flange coupler turbopump injector chamber engine tank adapter transfer launch_core service tanker"
}
# Code, label, maker, phase, seconds, inputs, count, shipping kg, family, optional co-product.
const PARTS:=[
	["offcut","Metal offcuts","mill",2,8,"plate",3,.85,"cast"],
	["channel","Rolled channel","mill",2,15,"steel:2",2,5.,"cast","offcut:2"],
	["spool","Strip coil","mill",2,11,"alloy:2",2,4.,"cast","offcut:2"],
	["die_set","Casting dies","foundry",2,19,"silica:2 ceramic:2",3,4.,"refractory"],
	["cast_bed","Machine bed","foundry",2,28,"die_set iron:2",1,13.,"cast","offcut:2"],
	["gear_train","Reduction gearbox","machine_shop",2,19,"gear:2 bearing:2 plate",1,3.4,"cast"],
	["drive_table","Indexing table","machine_shop",2,30,"cast_bed gear_train motor",1,16.,"cast"],
	["screening","Graded scrap","reclaimer",3,10,"offcut:6",1,4.5,"cast"],
	["filter_mat","Filter mat","reclaimer",3,13,"spent_kit:2 felt",2,.45,"refractory"],
	["honeycomb","Honeycomb core","mill",3,18,"spool adhesive",3,1.2,"cast"],
	["adhesive","Bonding film","autoclave",3,12,"resin fibre",3,.2,"refractory"],
	["layup","Fibre layup","autoclave",3,17,"cloth:2 adhesive:2",2,.6,"refractory"],
	["skin","Sandwich skin","autoclave",3,22,"layup:2 honeycomb",1,2.1,"refractory"],
	["weld_ring","Weld ring","pressure_shop",3,14,"spool seal:2",2,2.2,"cast"],
	["vessel","Proof-tested vessel","pressure_shop",3,25,"cylinder:2 weld_ring:2 plate",1,7.5,"cast"],
	["service_hatch","Pressure hatch","pressure_shop",3,28,"skin weld_ring:2 gear_train seal:2",1,8.8,"cast"],
	["recirc","Air return unit","pressure_shop",3,22,"vessel filter:2 impeller",1,9.2,"reservoir"],
	["ward","Clinical cabinet","pressure_shop",3,20,"cylinder gauze:2 medical glass",1,4.2,"reservoir"],
	["filter_bank","Laminar flow hood","cleanroom",4,24,"filter:3 glass:2 sensor",1,9.4,"electronics"],
	["busbar","Instrument bus","cleanroom",4,18,"board contact:2 wire",2,.55,"electronics"],
	["link_chip","Signal relay","cleanroom",4,20,"busbar sensor transceiver",2,.31,"electronics"],
	["spectrometer","Rock spectrometer","cleanroom",4,28,"camera diode:2 link_chip",1,.78,"electronics"],
	["bogie","Rail bogie","coachworks",4,25,"axle:2 suspension drive_table",1,19.,"cast"],
	["winch","Cable winch","coachworks",4,22,"motor gear_train rope:3",1,4.,"cast"],
	["cab","Pressure cab","coachworks",4,34,"skin:2 glass service_hatch recirc",1,26.,"cast"],
	["flatbed","Container chassis","coachworks",4,32,"channel:4 bogie:2",1,54.,"cast"],
	["crawler_hull","Crawler hull","coachworks",5,50,"chassis:2 cab winch skin:2",1,34.,"cast"],
	["tank_liner","Cryogenic membrane","autoclave",5,26,"insulation laid_foil:2 tps",1,2.,"dewar"],
	["laid_foil","Diffusion barrier","mill",4,15,"vacuum_foil:2 adhesive",1,.65,"dewar"],
	["flight_tank","Flight pressure tank","pressure_shop",6,36,"vessel:2 tank_liner:2 relief",1,17.,"dewar"],
	["umbilical_bus","Docking umbilical","shipworks",6,29,"umbilical busbar:2 coupler",1,2.4,"electronics"],
	["keel","Orbital keel","shipworks",6,45,"channel:4 truss:2 superalloy:2",1,27.,"cast"],
	["saddle","Payload saddle","shipworks",6,36,"keel coupler:2 drive_table",1,39.,"cast"],
	["docking_port","Docking collar","shipworks",6,45,"service_hatch flange:2 umbilical_bus",1,10.,"cast"],
	["cold_package","Orbital cold store","shipworks",6,49,"flight_tank cryoloop jacketed_line:2",1,18.,"dewar"],
	["service_spine","Station service spine","shipworks",6,58,"keel docking_port recirc link_chip:2",1,42.,"cast"]
]
const EXTRA:=[
	["remelt","Remelt graded scrap","foundry",3,16,"screening:3","steel:2"],
	["screen_tiles","Recast broken tiles","reclaimer",3,14,"tiles:2","aggregate:3"],
	["salvage_sheet","Shear pressed sheet","reclaimer",3,11,"plate:3","offcut:10"],
	["retire_drive","Strip redundant drives","reclaimer",3,16,"motor:2","wire"],
	["renew_filters","Recover filter pack","reclaimer",3,12,"filter_mat:3 basalt","filter:4"],
	["pressure_plate","Roll pressure plate","mill",3,18,"spool:2","plate:2 offcut:2"],
	["closed_frame","Bolt rolled frame","machine_shop",2,14,"channel:2 bracket","frame"],
	["tile_core","Bond insulation board","autoclave",3,15,"skin:2 tiles","panel:2"],
	["stock_hatch","Cut gasket strip","pressure_shop",3,11,"adhesive:2 rubber:3","gasket:2"]
]

static func populate(c)->void:
	for id:String in LINES:
		var p:Array=LINES[id]
		c._card(id,p[0],"Production",id,p[1],Parts._parts(p[2]),p[3],p[5],128,p[4])
	for part in PARTS:c.item(part[0],part[1],part[7],part[8])
	for part in PARTS:
		var out:={part[0]:part[6]}
		if part.size()>9:out.merge(Parts._parts(part[9]))
		c.process(part[0],part[2],part[3],part[4],Parts._parts(part[5]),out)
	for r in EXTRA:
		c.process(r[0],r[2],r[3],r[4],Parts._parts(r[5]),Parts._parts(r[6]),r[1])
	for id:String in DIES:
		for key:String in DIES[id].split(" "):
			var standard:Dictionary=c.recipes[key]
			assert(not standard.alternate)
			var era:=maxi(LINES[id][1],standard.era)
			var rate:=1.08 if id=="shipworks" else 1.18
			var duration:=ceilf(standard.seconds*rate*2.)*.5
			var code:String=id+"_"+key
			c.process(code,id,era,duration,_pair(standard.inputs),_pair(standard.outputs),standard.name+" · Pair")
			c.recipes[code].die=key

static func _pair(goods:Dictionary)->Dictionary:
	var result:={}
	for key in goods:result[key]=goods[key]*2
	return result

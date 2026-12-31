extends RefCounted
## 2.0 works. Quantities count parcels, the manifest carries their individual masses.
const Book = preload("res://scripts/sim/process_book.gd")
const Old = preload("res://scripts/sim/catalog.gd")
const Extra = preload("res://scripts/frontier/industry/processes.gd")
const RAW := {"ore":0,"basalt":0,"silica":0,"ice":1,"ilmenite":2,"sulphur":2,"nickel":3,"zircon":3}
const PULSE_ERA:={"ore":0,"basalt":0,"silica":0,"ice":2,"ilmenite":3,"sulphur":3,"nickel":4,"zircon":4}
const FLUIDS := ["brine","water","hydrogen","oxygen","air","coolant","spent_coolant","oxygen_liquid","hydrogen_liquid","argon","distillate","nitrogen","helium","warm_water"]
const MASS := {"ore":8.,"basalt":9.,"silica":6.,"ice":11.,"ilmenite":12.,"frame":8.,"plate":3.,
	"wire":1.,"tiles":4.,"seal":.5,"filter":1.,"cable":2.,"glass":4.,"steel":6.,"iron":6.,"alloy":5.,
	"water":4.5,"oxygen":4.,"hydrogen":.5,"oxygen_liquid":4.,"hydrogen_liquid":.5,"brine":1.,
	"ceramic":2.,"salts":.2,"carbon":.5,"titanium":3.,"silicon":2.,"resin":1.}
const VARIANTS := ["snipe","kite","plover","fast_ceramic","dry_ti","iron_recovery","fast_plate","reinforced","regolith_o2","split_clean","rich_ice"]
const EARLY := ["ore","silica","basalt","press","tiles","ceramic","anchor","filter","pad","wire"]
const METAL := ["smelter","iron","alloy","steel","fibre","glass","plate","tube","foil","rope","mesh","fasteners","fin","assembler","bearing","impeller","manifold","pump","coupling","drive","coil","winding","motor","drum","railstock","truss","toolkit","breaker","capacitor","traction","bus","cable","seal","cloth","jacket","blanket"]
const AVIONICS := ["wafer","circuit","chip","processor","encoder","servo","controller","avionics","optic","lenses","mirror","camera","tracker","collector","tracking_kit","hauler","ilmenite","titanium","silicon","stirling","heat_core","alternator"]
const AERO := ["regenerator","clad","bellows","rotor","vacuum_jacket","valves","cryoloop"]
const ORBIT := ["turbopump","injector","chamber","engine","tank","adapter","transfer","oxygen_liquid","hydrogen_liquid","guidance"]
var items := {}
var cards := {}
var recipes := {}


func _init() -> void:
	for key:String in Old.CARGO:
		var p:Dictionary=Old.CARGO[key]
		item(key,p.name,MASS.get(key,p.kg*.1),p.get("group","cast"))
	var portable:={"liner":"Pressure liner","cell":"Emergency cell","cartridge":"Gas cartridge",
			"regulator":"Suit regulator","crystal":"Resonant crystal","inclusion":"Refractory inclusion",
			"instrument":"Scientific instrument","log":"Expedition log"}
	items.ore.name="Iron breccia"
	items.basalt.name="Dense basalt"
	items.silica.name="Silica glass"
	items.ice.name="Water ice"
	for key:String in portable:item(key,portable[key],1.,"field")
	item("nickel","Nickel ore",12.)
	item("sulphur","Sulphur fines",8.,"refractory")
	item("zircon","Zircon sand",10.,"refractory")
	# Shallow ice has a survey label but is never an inventory yield or a
	# source of credit towards industrial extraction.
	item("frost","Shallow ice",1.,"field")
	item("oxy_housing","Electrolyser housing",5.,"field")
	item("morrow_probe","Morrow Traverse probe",1.,"field")
	item("sable_probe","Sable Survey probe",1.,"field")
	item("ration","Emergency ration",.25,"field")
	item("produce","Fresh produce",.25,"field")
	item("meal","Prepared meal",.25,"field")
	item("tank_mk2","Extended EVA tank",8.,"field")
	item("tank_mk3","Traverse EVA tank",6.,"field")
	item("life_kit","Life-support kit",2.7,"field")
	item("spent_kit","Spent life-support kit",1.,"field")
	item("warm_water","Return water",4.5,"reservoir")
	item("mineral_fines","Mineral fines",1.,"refractory")
	_buildings()
	for key:String in Book.RULES:
		var row:Array=Book.RULES[key]
		var era:=1 if key in EARLY else 2 if key in METAL else 4 if key in AVIONICS else 5 if key in AERO else 6 if key in ORBIT else 3
		process(key,row[0],era,row[2],row[3].duplicate(),row[4].duplicate(),row[5] if row.size()>5 else "",key in VARIANTS)
	# Unit loads are sized for EVA handling. Keep byproducts on real, separate ports.
	recipes.ore.seconds=4.
	recipes.press.seconds=8.
	recipes.filter.outputs={"filter":2}
	recipes.seal.outputs={"seal":2}
	recipes.cable.inputs={"rope":2,"fibre":1}
	recipes.kite.outputs={"cable":1}
	recipes.split_clean.inputs={"clean_water":4}
	recipes.tiles.outputs={"tiles":2}
	recipes.tiles.name="Sintered tiles · Iron"
	# Separate recipe ID keeps fitted iron dies and in-flight batches intact.
	process("basalt_tiles","press",1,10.,{"basalt":1},{"tiles":2},"Sintered tiles · Basalt")
	recipes.glass.outputs={"glass":1}
	recipes.plate.outputs={"plate":2}
	recipes.smelter.outputs={"iron":1,"alloy":1}
	recipes.rotor.inputs={"titanium":1,"bearing":2,"superalloy":1}
	recipes.iron_recovery.outputs={"iron":2}
	recipes.rich_ice.outputs={"water":4,"carbon":1}
	recipes.fast_plate.outputs={"plate":2}
	recipes.reinforced.outputs={"frame":2}
	recipes.steel.inputs={"iron":2,"basalt":1}
	recipes.seal.inputs={"fibre":1,"mesh":1}
	recipes.stirling.era=5
	recipes.hauler.era=3
	recipes.wire.era=2
	recipes.fast_plate.era=5
	recipes.reinforced.era=2
	recipes.dry_ti.era=4
	recipes.iron_recovery.era=4
	recipes.plover.era=5
	recipes.kite.era=2
	recipes.regolith_o2.era=3
	recipes.split_clean.era=3
	recipes.fast_ceramic.era=2
	recipes.ice.era=3
	process("sulphur","digger",4,24.,{},{"sulphur":1})
	process("nickel","bore",5,19.,{},{"nickel":1})
	process("zircon","bore",5,27.,{},{"zircon":1})
	for key:String in RAW:
		if RAW[key]<3:process("deep_"+key,"bore",5,recipes[key].seconds*.95,{}, {key:3},"High-yield "+items[key].name)
	_field("frame",{"ore":2},1,9.)
	_field("plate",{"ore":1},2,5.)
	_field("tiles",{"basalt":1},2,4.)
	_field("seal",{"basalt":1,"silica":1},2,6.)
	_field("wire",{"ore":1},3,5.)
	_field("glass",{"silica":2},2,7.)
	_field("filter",{"basalt":1},2,5.)
	_field("cable",{"wire":1,"basalt":1},2,6.)
	_field("cell",{"wire":3,"plate":1,"silica":1},1,15.)
	_field("cartridge",{"ore":2,"seal":1},1,18.)
	_field("regulator",{"wire":2,"filter":1,"plate":2},1,13.)
	_field("liner",{"seal":3,"tiles":2,"plate":1},1,16.)
	_field("oxy_housing",{"plate":2,"wire":1},1,8.)
	Extra.populate(self)
	process("field_tank_mk2","field",2,20.,{"steel":2,"seal":2,"regulator":1},{"tank_mk2":1})
	process("field_tank_mk3","field",4,25.,{"suit_pack":1,"titanium":2,"regulator":1},{"tank_mk3":1})
	process("life_kit","assembler",3,20.,{"clean_water":1,"filter":1,"seal":1},{"life_kit":1})
	process("kit_recovery","purifier",3,16.,{"spent_kit":1},{"filter":1},"Recondition filter")
	process("fines_filter","purifier",3,11.,{"mineral_fines":2},{"filter":1},"Sinter reclaimed fines")
	process("water_rejection","radiator",3,8.,{"warm_water":1},{"water":1},"Cool return water")
	process("counterflow","heat_exchanger",3,15.,{"warm_water":1},{"distillate":3},"Heat-assisted distillation")
	process("fluxed_nickel","smelter",5,45.,{"nickel":2,"silica":1},{"nickel_bar":5},"Fluxed nickel",true)
	recipes.fluxed_nickel.expedition=true
	process("recovered_silica","purifier",3,30.,{"mineral_fines":6,"water":1},{"silica":1},"Wash recovered silica",true)
	recipes.recovered_silica.expedition=true
	# Packaging consumes a real drum. The matching unpack returns that drum
	# and its payload, so freight shuttles can circulate their empties.
	for key:String in FLUIDS:
		# Hot parcels carry their own measured kJ in the pipe. Bottling
		# these as ordinary cargo would lose their thermal state.
		if key=="warm_water":continue
		var era:=6 if key in ["oxygen_liquid","hydrogen_liquid"] else 4 if key in ["argon","helium"] else 3
		var case_id:="bottled_"+key
		item(case_id,"Sealed "+items[key].name.to_lower(),items[key].kg+items.drum.kg,"dewar")
		process(case_id,"chemical",era,9.,{key:1,"drum":1},{case_id:1},"Bottle "+items[key].name.to_lower())
		process("open_"+key,"chemical",era,8.,{case_id:1},{key:1,"drum":1},"Unpack "+items[key].name.to_lower())
	preload("res://scripts/frontier/industry/specialists.gd").populate(self)
	preload("res://scripts/frontier/industry/concentrates.gd").populate(self)
	preload("res://scripts/frontier/industry/utilities.gd").populate(self)
	preload("res://scripts/frontier/range/reliefs.gd").populate(self)
	preload("res://scripts/frontier/orbit/manifest.gd").populate(self)
	preload("res://scripts/frontier/orbit/trade.gd").populate(self)
	# Derive the upper bound for the packed load after instrument methods and
	# co-products have been added. No process can regenerate its raw feedstock.
	for pass_id in 40:
		var changed:=false
		for rule:Dictionary in recipes.values():
			if rule.inputs.is_empty():continue
			var mass_in:=mass(rule.inputs)
			var mass_out:=mass(rule.outputs)
			if mass_out<=mass_in+.000001:continue
			for key:String in rule.outputs:
				if key in MASS:continue
				items[key].kg=items[key].kg*mass_in/mass_out
				changed=true
		if not changed:break
	# All byproducts (including empty containers) retain their own mass.
	# Only the balance may feed a refractory recovery stage.
	for rule:Dictionary in recipes.values():
		var waste:=mass(rule.inputs)-mass(rule.outputs)
		rule.waste_kg=waste if waste>.000001 else 0.


func mass(stock:Dictionary)->float:
	var total:=0.
	for key:String in stock:total+=stock[key]*items[key].kg
	return total


func item(key:String,label:String,kg:float,group:="cast")->void:
	items[key]={"name":label,"kg":kg,"group":group,"fluid":key in FLUIDS}


func _field(key:String,parts:Dictionary,n:int,duration:float)->void:
	process("field_"+key,"field",0,duration,parts,{key:n})


func process(id:String,maker:String,era:int,seconds:float,inputs:Dictionary,outputs:Dictionary,
		label:="",alternate:=false,power_scale:=1.)->void:
	var result:String=outputs.keys()[0]
	var kw:float=cards.get(maker,{}).get("kw",0.)*power_scale
	recipes[id]={"id":id,"maker":maker,"era":era,"seconds":seconds,"inputs":inputs,
		"outputs":outputs,"name":label if label!="" else items[result].name,
		"alternate":alternate,"kw":kw}


func _card(key:String,label:String,family:String,art:String,era:int,cost:Dictionary,kw:float,
		detail:String,capacity:=48,size:=Vector3.ZERO)->void:
	if size==Vector3.ZERO:
		var source:Dictionary=Old.CARDS[art]
		size=Vector3(source.size.x,source.height,source.size.y)
	cards[key]={"name":label,"category":family,"art":art,"era":era,"cost":cost,"kw":kw,
		"size":size,"capacity":capacity,"description":detail}


func _buildings()->void:
	preload("res://scripts/frontier/industry/holds.gd").catalogue(self)
	_card("oxy_station","Oxygen station","Production","oxy_station",0,{"frame":1,"filter":2,"oxy_housing":1},.35,
		"Place on shallow ice. Dock at the valve and crank by hand, or connect power to pump water to Hearth.",2,Vector3(2.3,2.1,2.3))
	_card("solar","Sundial array","Power","solar",0,{"frame":1,"glass":1,"wire":2},0.,
		"4.6 kW peak. Connect a power line and leave a clear view of the Sun.",0)
	_card("battery","Reserve bank","Power","battery",0,{"plate":2,"wire":2,"silica":1},0.,
		"Stores 1.4 kWh of surplus generation. Delivers up to 6 kW through shade.",0)
	_card("mast","Survey relay","Logistics","mast",1,{"frame":1,"wire":2},.14,
		"Power a survey camera at this site for an elevated build view.",0)
	_card("digger","Surface miner","Production","digger",1,{"frame":2,"wire":2,"plate":1},1.42,
		"Site on a seam. Extraction time depends on the mineral. Connect a belt on the right to clear the output.",16)
	_card("press","Sintering press","Production","press",1,{"frame":2,"tiles":2,"wire":1},2.55,
		"Feed from the left. Two ore make a frame every eight seconds. Select another die to switch.")
	_card("depot","Construction depot","Logistics","depot",1,{"frame":1,"plate":2},.18,
		"Stores 240 solid cargo units. Supply nearby builds and connect incoming freight.",240)
	_card("junction","Smart splitter / merger","Logistics","junction",1,{"plate":1,"wire":1},.08,
		"Balance lanes or choose filters, overflow and priority by inspecting each outgoing belt.",6)
	_card("pylon","Step-up substation","Power","pylon",1,{"frame":1,"wire":3},.08,
		"Connect two transformers up to 1,400 m apart. Switch off to isolate the high-voltage span.",0)
	_card("smelter","Vacuum furnace","Production","smelter",2,{"frame":3,"tiles":4,"wire":3},5.8,
		"Recover metals and glass. A second outlet can route mixed recovery byproducts.")
	_card("assembler","Precision cell","Production","assembler",2,{"frame":3,"cable":2,"glass":1},3.2,
		"Machine and assemble components. Use separate delivery lanes for different inputs.",80)
	_card("purifier","Ice purifier","Production","purifier",3,{"frame":3,"filter":3,"cable":1},2.15,
		"Wash ice into water. Fit a pipe and leave room for co-products.")
	_card("electrolyser","Electrolyser","Production","electrolyser",3,{"frame":3,"mesh":2,"cable":2},8.,
		"Split water into oxygen and hydrogen. Route both outlets separately or select a venting method.")
	_card("tank","Fluid reservoir","Logistics","tank",3,{"plate":2,"seal":2,"tube":1},.12,
		"Stores 180 units of one fluid. Drain fully to change product. Powered insulation limits boil-off.",180,Vector3(3.6,4.2,3.6))
	_card("pump","Booster pump","Logistics","pump",3,{"pump":1,"tube":2},1.2,
		"Adds 72 m of head downstream. Refill and empty through pipes.",12,Vector3(2.6,2.1,2.4))
	_card("manifold","Valve manifold","Logistics","manifold",3,{"manifold":1,"seal":1},.06,
		"Meter one fluid to multiple outlets. Toggle individual pipes to shut off branches.",8,Vector3(2.4,1.9,2.4))
	_card("thermal","Thermal store","Power","thermal",3,{"frame":3,"ceramic":4,"tube":2},0.,
		"Buffers 6 kWh in hot rock. Delivers up to 9 kW, with conversion losses.",0)
	_card("fuel_cell","Regenerative fuel cell","Power","cell",3,{"frame":3,"fuel_cell":1,"tube":2},0.,
		"Recombine hydrogen and oxygen when the grid falls short. Recover water from the outlet.",32)
	_card("tracking","Tracking array","Power","solar",4,{"frame":2,"tracking_kit":1},0.,
		"Servo-driven array tracks low sunlight for up to 8.8 kW. Keep clear of shade.",0)
	_card("separator","Isotope separator","Production","separator",4,{"frame":3,"motor":1,"filter":2},7.4,
		"Concentrate rare feedstocks or reclaim process gases. Many batches yield two products.",64,Vector3(4.4,5.1,3.8))
	_card("chemical","Chemical works","Production","chemical",3,{"frame":2,"tube":2,"filter":1},4.7,
		"Blend breathing gases, package fluid loads and make coolant for demanding machinery.",64,Vector3(4.8,4.3,4.2))
	_card("radiator","Radiator field","Power","radiator",3,{"radiator":1,"frame":1},.34,
		"Serves the local power island. Route hot coolant in and recovered coolant out for extra rejection.",64,Vector3(5.8,3.1,3.6))
	_card("heat_exchanger","Heat exchanger","Production","heat_exchanger",3,{"frame":2,"tube":2,"heat_sink":1},2.15,
		"Run return water from a machine jacket through the plate stack. Stored heat cuts the power needed to make distilled water.",16,Vector3(3.8,3.,3.6))
	_card("bore","Gallery borer","Production","borer",5,{"truss":1,"motor":1,"controller":1},12.,
		"Deep extraction and triple-yield shallow mining. Monitor heat and connect radiators.",48,cards.digger.size)
	_card("roadheader","Mole roadheader","Production","roadheader",5,{"truss":2,"motor":2,"cable":2,"controller":1},18.,
		"Face the cut. Supply 18 kW from behind and fit radiators. Inspect to tunnel or grade up to 192 m. Loose spoil returns to Earthworks.",0,Vector3(4.8,3.4,5.2))
	_card("iris","Iris concentrator","Power","iris",5,{"frame":5,"mirror":3,"servo":1,"stirling":1},0.,
		"Charge a thermal core in sunlight. Discharge up to 16 kW during shade.",0)
	_card("fission","Modular fission unit","Power","fission",5,{"frame":6,"radiator":2,"breaker":1,"shield":1},0.,
		"40 kW continuous per core, subject to heat rejection. Commission first and add radiator fields.",0)
	_card("cold","Cryogenic plant","Production","cold",6,{"frame":4,"cryoloop":1,"valves":1},13.,
		"Liquefy gases. Keep storage powered or cryogenic cargo boils back into gas.",64)
	_card("receiver","Meridian receiver","Power","receiver",6,{"frame":4,"tracking_kit":1,"lenses":2,"capacitor":2},0.,
		"Receive scheduled bursts of orbital power in shade. Reserve storage buffers gaps between passes.",0)

class_name ProcessBook
extends RefCounted
## Load quantities are unit loads, not kilograms. Each load carries a measured
## mass so a rover has a reason to refine feedstock before the return journey.
## Provisioning data lives outside the processing state and the interfaces.
const MAKERS := {"digger":"Surface miner","press":"Sintering press","smelter":"Vacuum furnace",
	"assembler":"Precision cell","purifier":"Ice purifier","electrolyser":"Electrolyser",
	"workshop":"Workshop","cold":"Cryogenic works"}
const GROUPS := {"cast":"Stock","electronics":"Avionics","cable":"Connections",
	"refractory":"Ceramics","reservoir":"Process","dewar":"Cold stores"}
const COLORS := {"cast":Color("cbdbde"),"electronics":Color("9dd4fb"),"cable":Color("f3b878"),
	"refractory":Color("f7dab4"),"reservoir":Color("8edac9"),"dewar":Color("bdacf5")}
# Display name, net kg, cargo family, physical case stencil
const PARTS := {
	"basalt":["Basalt rubble",82.,"refractory","BAS"],
	"tiles":["Sintered tiles",14.,"refractory","S01"],
	"ceramic":["Fired ceramic",20.,"refractory","S02"],
	"anchor":["Ground anchors",12.,"cast","S03"],
	"filter":["Porous filters",3.,"refractory","S04"],
	"iron":["Iron blooms",28.,"cast","Fe"],
	"alloy":["Aluminium bars",18.,"cast","Al"],
	"carbon":["Carbon concentrate",2.,"refractory","C"],
	"brine":["Brine",14.,"reservoir","B01"],
	"salts":["Mineral salts",2.,"reservoir","B02"],
	"steel":["Steel billets",26.,"cast","STL"],
	"plate":["Pressed plate",8.,"cast","P01"],
	"tube":["Drawn tube",4.,"cast","P02"],
	"foil":["Barrier foil",3.,"refractory","P03"],
	"wire":["Aluminium wire",4.,"cable","P04"],
	"rope":["Stranded cable",7.,"cable","P05"],
	"mesh":["Woven mesh",3.,"refractory","P06"],
	"coil":["Field coil",7.,"cable","E01"],
	"fibre":["Basalt fibre",8.,"refractory","B03"],
	"cloth":["Thermal cloth",6.,"refractory","B04"],
	"resin":["Sealant resin",3.,"reservoir","B05"],
	"seal":["Pressure seals",1.,"cast","B06"],
	"hose":["Transfer hose",5.,"cable","B07"],
	"jacket":["Insulation jacket",10.,"refractory","B08"],
	"bearing":["Dry bearings",2.,"cast","M01"],
	"fasteners":["Fastener set",2.,"cast","M02"],
	"housing":["Machined casing",8.,"cast","M03"],
	"drive":["Reduction drive",15.,"cast","M04"],
	"motor":["Hub motor",25.,"electronics","M05"],
	"impeller":["Impeller",4.,"cast","M06"],
	"pump":["Pressure pump",26.,"cast","M07"],
	"manifold":["Flow manifold",12.,"cast","M08"],
	"coupling":["Hose coupling",4.,"cast","M09"],
	"radiator":["Radiator panel",18.,"cast","T01"],
	"heat_pipe":["Heat pipe",6.,"cast","T02"],
	"fin":["Cooling fins",7.,"cast","T03"],
	"seal_kit":["Airlock overhaul kit",12.,"cast","H01"],
	"blanket":["Impact blanket",16.,"refractory","H02"],
	"pad":["Foundation pack",64.,"refractory","H03"],
	"railstock":["Rail pack",31.,"cast","H04"],
	"truss":["Truss bundle",46.,"cast","H05"],
	"drum":["Storage drum",22.,"reservoir","H06"],
	"scrubber":["CO2 scrubber",17.,"reservoir","L01"],
	"air_loop":["Air circulation unit",55.,"cast","L02"],
	"nutrient":["Nutrient solution",18.,"reservoir","L03"],
	"grow_bed":["Hydroponic tray",40.,"reservoir","L04"],
	"clean_water":["Sterile water",12.,"reservoir","L05"],
	"oxygen_pack":["Oxygen cartridge",7.,"reservoir","L06"],
	"membrane":["Separation membrane",2.,"refractory","L07"],
	"fuel_cell":["Fuel cell",17.,"electronics","L08"],
	"cable":["Insulated harness",8.,"cable","E02"],
	"bus":["Distribution bar",13.,"cast","E03"],
	"breaker":["Circuit breaker",13.,"electronics","E04"],
	"winding":["Stator winding",14.,"cable","E05"],
	"capacitor":["Ceramic capacitor",4.,"electronics","E06"],
	"battery_cell":["Storage cells",17.,"electronics","E07"],
	"pack":["Drive battery",53.,"electronics","E08"],
	"glass":["Fused glass",20.,"refractory","SiO"],
	"silicon":["Silicon ingot",15.,"cast","Si"],
	"titanium":["Titanium billets",22.,"cast","Ti"],
	"wafer":["Polished wafers",2.,"electronics","A01"],
	"circuit":["Printed circuits",3.,"electronics","A02"],
	"chip":["Control chips",1.,"electronics","A03"],
	"processor":["Flight computer",10.,"electronics","A04"],
	"encoder":["Position encoder",5.,"electronics","A05"],
	"servo":["Precision servo",24.,"electronics","A06"],
	"controller":["Drive controller",14.,"electronics","A07"],
	"avionics":["Avionics rack",38.,"electronics","A08"],
	"optic":["Lens blanks",6.,"refractory","O01"],
	"lenses":["Guidance lenses",4.,"electronics","O02"],
	"mirror":["Front-surface mirror",9.,"refractory","O03"],
	"camera":["Survey optics",14.,"electronics","O04"],
	"tracker":["Star tracker",27.,"electronics","O05"],
	"guidance":["Guidance package",81.,"electronics","O06"],
	"collector":["PV laminate",13.,"electronics","O07"],
	"tracking_kit":["Tracking array kit",62.,"electronics","O08"],
	"clad":["Titanium cladding",10.,"cast","T04"],
	"bellows":["Metal bellows",9.,"cast","T05"],
	"rotor":["Turbine rotor",24.,"cast","T06"],
	"vacuum_jacket":["Vacuum sleeve",24.,"refractory","T07"],
	"valves":["Cryogenic valves",11.,"cast","T08"],
	"cryoloop":["Cryocooler",65.,"cast","T09"],
	"regenerator":["Wire regenerator",14.,"refractory","D01"],
	"alternator":["Linear alternator",28.,"electronics","D02"],
	"heat_core":["Phase change core",36.,"refractory","D03"],
	"stirling":["Stirling converter",80.,"cast","D04"],
	"turbopump":["Turbopump",79.,"cast","F01"],
	"injector":["Injector plate",38.,"cast","F02"],
	"chamber":["Thrust chamber",82.,"refractory","F03"],
	"engine":["Tanker engine",126.,"cast","F04"],
	"tank":["Insulated tank",82.,"dewar","F05"],
	"adapter":["Docking collar",114.,"cast","F06"],
	"oxygen_liquid":["Liquid oxygen",32.,"dewar","LOX"],
	"hydrogen_liquid":["Liquid hydrogen",4.,"dewar","LH2"],
	"transfer":["Transfer skid",117.,"dewar","F07"],
	"hauler":["Tern drive kit",126.,"cast","R01"],
	"traction":["Rim upgrade",47.,"cast","R02"],
	"toolkit":["Field service kit",14.,"cast","R03"],
	"suit_pack":["Long-range EVA pack",37.,"reservoir","R04"]
}

# The first recipe for a station is its default. Alternatives let a remote
# installation trade distance, co-products, energy or machine time for throughput.
# Station, phase, seconds, input, output. An optional final name distinguishes variants.
const RULES := {
	"ore":["digger",1,9.,{},{"ore":1}],
	"ice":["digger",2,14.,{},{"ice":1}],
	"basalt":["digger",3,17.,{},{"basalt":1}],
	"silica":["digger",3,19.,{},{"silica":1}],
	"ilmenite":["digger",3,22.,{},{"ilmenite":1}],

	"press":["press",1,18.,{"ore":2},{"frame":1}],
	"tiles":["press",1,10.,{"ore":1},{"tiles":6}],
	"ceramic":["press",1,13.,{"ore":1},{"ceramic":4}],
	"anchor":["press",1,12.,{"ceramic":2},{"anchor":3}],
	"filter":["press",2,8.,{"ceramic":1},{"filter":5}],
	"pad":["press",2,18.,{"tiles":4,"anchor":1},{"pad":1}],
	"plate":["press",2,11.,{"steel":1},{"plate":3}],
	"tube":["press",2,12.,{"steel":1},{"tube":6}],
	"foil":["press",2,11.,{"alloy":1},{"foil":5}],
	"wire":["press",2,10.,{"alloy":1},{"wire":4}],
	"mesh":["press",2,10.,{"wire":2},{"mesh":2}],
	"rope":["press",2,8.,{"wire":2},{"rope":1}],
	"fasteners":["press",2,8.,{"plate":1},{"fasteners":4}],
	"fin":["press",2,11.,{"alloy":1},{"fin":2}],
	"seal":["press",2,9.,{"resin":1,"mesh":1},{"seal":5}],
	"cloth":["press",3,10.,{"fibre":1,"foil":2},{"cloth":2}],
	"jacket":["press",3,14.,{"cloth":1,"foil":2},{"jacket":1}],
	"blanket":["press",3,12.,{"mesh":2,"cloth":2},{"blanket":1}],
	"membrane":["press",3,12.,{"filter":1,"mesh":1,"resin":1},{"membrane":3}],
	"clad":["press",4,14.,{"titanium":1},{"clad":2}],
	"bellows":["press",4,17.,{"clad":1},{"bellows":1}],
	"reinforced":["press",3,20.,{"basalt":2,"fibre":1},{"frame":1},"Fibre-reinforced frame"],
	"fast_plate":["press",4,12.,{"titanium":1,"alloy":1},{"plate":5},"Rolled alloy plate"],

	"smelter":["smelter",2,20.,{"ore":2},{"iron":2,"alloy":1},"Mixed metal recovery"],
	"iron":["smelter",2,15.,{"ore":1},{"iron":1}],
	"alloy":["smelter",2,17.,{"ore":1},{"alloy":1}],
	"steel":["smelter",2,19.,{"iron":2,"carbon":1},{"steel":2}],
	"fibre":["smelter",3,22.,{"basalt":1},{"fibre":8}],
	"glass":["smelter",3,21.,{"silica":1},{"glass":4}],
	"silicon":["smelter",3,27.,{"silica":1,"carbon":2},{"silicon":2}],
	"titanium":["smelter",3,32.,{"ilmenite":1,"hydrogen":1},{"titanium":2,"iron":1},"Hydrogen reduction"],
	"dry_ti":["smelter",4,47.,{"ilmenite":1},{"titanium":1},"Vacuum reduction"],
	"iron_recovery":["smelter",3,19.,{"ilmenite":1},{"iron":3},"Ilmenite separation"],
	"optic":["smelter",4,20.,{"glass":1},{"optic":3}],
	"fast_ceramic":["smelter",3,16.,{"basalt":1,"ore":1},{"ceramic":8},"Basalt ceramic"],

	"purifier":["purifier",2,26.,{"ice":1},{"water":2}],
	"brine":["purifier",2,31.,{"ice":1},{"water":2,"brine":1},"Deep fraction wash"],
	"carbon":["purifier",2,16.,{"ice":1},{"carbon":2},"Trapped volatiles"],
	"salts":["purifier",2,14.,{"brine":1},{"salts":4}],
	"resin":["purifier",2,23.,{"carbon":2,"water":1},{"resin":4}],
	"clean_water":["purifier",2,14.,{"water":1,"filter":1},{"clean_water":3}],
	"nutrient":["purifier",3,15.,{"clean_water":2,"salts":1},{"nutrient":1}],
	"rich_ice":["purifier",3,27.,{"ice":2,"filter":1},{"water":5,"carbon":1},"Filtered recovery"],

	"electrolyser":["electrolyser",3,48.,{"water":1},{"oxygen":1,"hydrogen":1}],
	"regolith_o2":["electrolyser",4,48.,{"ore":2},{"oxygen":1,"alloy":1},"Oxide electrolysis"],
	"split_clean":["electrolyser",4,36.,{"clean_water":3},{"oxygen":1,"hydrogen":1},"Low-loss electrolysis"],
	"hydrogen_only":["electrolyser",4,35.,{"water":1},{"hydrogen":1},"Hydrogen priority · vent oxygen"],
	"oxygen_only":["electrolyser",4,30.,{"water":1},{"oxygen":1},"Oxygen priority · vent hydrogen"],

	"assembler":["assembler",2,12.,{"plate":1,"fasteners":1},{"housing":1}],
	"bearing":["assembler",2,8.,{"ceramic":1},{"bearing":6}],
	"impeller":["assembler",2,10.,{"alloy":1},{"impeller":4}],
	"manifold":["assembler",2,13.,{"tube":2,"plate":1},{"manifold":1}],
	"pump":["assembler",2,18.,{"impeller":1,"manifold":1,"housing":1,"bearing":2},{"pump":1}],
	"coupling":["assembler",2,10.,{"tube":1,"seal":1},{"coupling":1}],
	"hose":["assembler",2,9.,{"mesh":1,"resin":1},{"hose":1}],
	"heat_pipe":["assembler",2,14.,{"tube":2,"water":1},{"heat_pipe":3}],
	"radiator":["assembler",2,20.,{"fin":2,"heat_pipe":1},{"radiator":1}],
	"drive":["assembler",2,16.,{"plate":2,"bearing":1},{"drive":1}],
	"coil":["assembler",2,8.,{"wire":2},{"coil":1}],
	"winding":["assembler",2,14.,{"coil":2,"seal":1},{"winding":1}],
	"motor":["assembler",2,18.,{"winding":1,"housing":1,"bearing":2},{"motor":1}],
	"drum":["assembler",2,15.,{"plate":3,"seal":1},{"drum":1}],
	"seal_kit":["assembler",2,17.,{"hose":2,"seal":3},{"seal_kit":1}],
	"railstock":["assembler",2,19.,{"plate":3,"anchor":1,"fasteners":2},{"railstock":1}],
	"truss":["assembler",2,22.,{"tube":6,"plate":3,"fasteners":2},{"truss":1}],
	"toolkit":["assembler",2,11.,{"anchor":1,"fasteners":2,"seal":2},{"toolkit":1}],
	"cable":["assembler",2,10.,{"rope":1,"resin":1},{"cable":1}],
	"bus":["assembler",2,14.,{"alloy":1,"cable":1},{"bus":1}],
	"breaker":["assembler",2,17.,{"coil":1,"housing":1},{"breaker":1}],
	"capacitor":["assembler",2,11.,{"foil":2,"ceramic":1},{"capacitor":5}],
	"battery_cell":["assembler",2,18.,{"capacitor":3,"salts":1,"resin":1},{"battery_cell":1}],
	"pack":["assembler",2,20.,{"battery_cell":2,"bus":1,"breaker":1},{"pack":1}],
	"hauler":["assembler",2,35.,{"drive":2,"motor":2,"pack":1,"truss":1},{"hauler":1}],
	"traction":["assembler",3,22.,{"drive":1,"rope":3,"anchor":1},{"traction":1}],
	"scrubber":["assembler",3,16.,{"filter":2,"salts":2,"housing":1},{"scrubber":1}],
	"air_loop":["assembler",3,24.,{"scrubber":1,"motor":1,"tube":4},{"air_loop":1}],
	"grow_bed":["assembler",3,24.,{"nutrient":1,"tiles":2,"hose":1},{"grow_bed":1}],
	"oxygen_pack":["assembler",3,13.,{"oxygen":1,"seal":2},{"oxygen_pack":4}],
	"fuel_cell":["assembler",3,23.,{"membrane":2,"cable":1,"housing":1},{"fuel_cell":1}],
	"suit_pack":["assembler",3,25.,{"oxygen_pack":2,"fuel_cell":1,"jacket":1},{"suit_pack":1}],

	"wafer":["assembler",3,18.,{"silicon":1,"clean_water":1},{"wafer":6}],
	"circuit":["assembler",3,21.,{"wafer":2,"wire":2},{"circuit":3}],
	"chip":["assembler",4,15.,{"wafer":1,"foil":1},{"chip":4}],
	"processor":["assembler",4,18.,{"chip":3,"circuit":2,"capacitor":1},{"processor":1}],
	"encoder":["assembler",4,16.,{"circuit":1,"coil":1},{"encoder":1}],
	"servo":["assembler",4,21.,{"motor":1,"encoder":1},{"servo":1}],
	"controller":["assembler",4,15.,{"processor":1,"cable":1},{"controller":1}],
	"avionics":["assembler",4,22.,{"controller":1,"processor":2,"housing":1},{"avionics":1}],
	"lenses":["assembler",4,21.,{"optic":2,"clean_water":1},{"lenses":2}],
	"mirror":["assembler",4,18.,{"optic":1,"foil":1},{"mirror":1}],
	"camera":["assembler",4,22.,{"lenses":1,"circuit":1,"housing":1},{"camera":1}],
	"tracker":["assembler",4,27.,{"camera":1,"mirror":1,"processor":1},{"tracker":1}],
	"guidance":["assembler",5,35.,{"tracker":1,"avionics":1,"servo":1},{"guidance":1}],
	"collector":["assembler",4,19.,{"wafer":3,"glass":1,"mesh":1},{"collector":2}],
	"tracking_kit":["assembler",4,27.,{"collector":2,"servo":1,"cable":2},{"tracking_kit":1}],

	"rotor":["assembler",4,23.,{"titanium":1,"bearing":2},{"rotor":1}],
	"vacuum_jacket":["assembler",4,22.,{"clad":1,"jacket":2},{"vacuum_jacket":1}],
	"valves":["assembler",4,18.,{"bellows":1,"seal":2,"encoder":1},{"valves":1}],
	"cryoloop":["assembler",4,34.,{"pump":1,"radiator":1,"vacuum_jacket":1,"valves":1},{"cryoloop":1}],
	"regenerator":["assembler",4,20.,{"mesh":3,"bellows":1},{"regenerator":1}],
	"alternator":["assembler",4,25.,{"winding":1,"coil":1,"housing":1},{"alternator":1}],
	"heat_core":["assembler",4,24.,{"salts":3,"ceramic":1,"heat_pipe":3,"jacket":1},{"heat_core":1}],
	"stirling":["assembler",4,35.,{"regenerator":1,"alternator":1,"heat_core":1,"bearing":2},{"stirling":1}],
	"turbopump":["assembler",5,35.,{"rotor":1,"pump":1,"motor":1,"valves":1},{"turbopump":1}],
	"injector":["assembler",5,23.,{"manifold":2,"valves":2},{"injector":1}],
	"chamber":["assembler",5,32.,{"ceramic":3,"clad":3,"jacket":1},{"chamber":1}],
	"engine":["assembler",5,54.,{"injector":1,"turbopump":1,"chamber":1},{"engine":1}],
	"tank":["assembler",5,42.,{"drum":2,"vacuum_jacket":2,"valves":1},{"tank":1}],
	"adapter":["assembler",5,34.,{"truss":1,"clad":3,"servo":2,"coupling":2},{"adapter":1}],
	"transfer":["assembler",5,37.,{"cryoloop":1,"coupling":2,"hose":3,"pump":1,"cable":1},{"transfer":1}],
	"oxygen_liquid":["cold",5,26.,{"oxygen":1},{"oxygen_liquid":1}],
	"hydrogen_liquid":["cold",5,32.,{"hydrogen":1},{"hydrogen_liquid":1}],

	# Recorder alternatives follow the standard routes so recovering one
	# never changes a workshop order that is already under way.
	"snipe":["purifier",2,35.,{"ice":1},{"water":2,"carbon":1},"Cold trap wash"],
	"kite":["assembler",3,17.,{"fibre":1,"wire":2},{"cable":2},"Basalt loom"],
	"plover":["press",4,24.,{"titanium":1,"alloy":1},{"clad":4},"Bonded cladding"]
}


static func compile() -> Dictionary:
	var out := {}
	for key: String in RULES:
		var row: Array = RULES[key]
		out[key]={"id":key,"machine":row[0],"phase":row[1],"time":row[2],"input":row[3],
			"output":row[4],"name":row[5] if row.size()>5 else ""}
	return out


static func for_station(machine: String, phase := 5) -> Array[String]:
	var list: Array[String] = []
	for id: String in RULES:
		var spec: Array = RULES[id]
		if spec[0]==machine and spec[1]<=phase: list.append(id)
	return list


static func sources(item: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in RULES:
		if item in RULES[id][4]: result.append(id)
	return result


static func uses(item: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in RULES:
		if item in RULES[id][3]: result.append(id)
	return result

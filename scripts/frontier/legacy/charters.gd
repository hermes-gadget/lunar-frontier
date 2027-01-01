extends RefCounted
## Permanent local works. The installation receipt, measured operations
## and ongoing service are separate. The orbital exchange pays for service.
const KEYS:=["vault","rail","array"]
const TABS:=["Town","Railway","Sky","Exchange"]
const NAMES:={"vault":"Lantern Deep","rail":"Meridian Line","array":"Long Night Array"}
const ANCHORS:={"vault":"hearth","rail":"station","array":"mast"}
const SITE_NAMES:={"vault":"Hearth","rail":"rail station","array":"survey relay"}
const MARKS:={"vault":"LD","rail":"ML","array":"LN"}
const INSTALL:={
	"vault":[
		["Airtight concourse",{"panel":24,"liner":8,"seal":16,"pump":4},45.],
		["Market and infirmary",{"glass":18,"biomat":6,"oxygenator":4,"medical":6},120.],
		["Civic laboratories",{"truss":12,"controller":6,"life_kit":12,"sensor":4},240.]
	],
	"rail":[
		["Transfer platforms",{"railstock":12,"truss":6,"cable":12,"harness":4},20.],
		["Through ticketing",{"panel":12,"controller":4,"sensor":4,"contact":8},45.],
		["Regional dispatch",{"railstock":24,"motor":6,"beacon":3,"flight_rack":2},90.]
	],
	"array":[
		["Azimuth drive",{"truss":12,"bearing":8,"motor":4,"gimbal":2},40.],
		["Segmented mirror",{"mirror_blank":36,"vacuum_foil":18,"lenses":6,"sensor":4},90.],
		["Long baseline",{"camera":6,"radiation_chip":4,"imu":2,"harness":12},180.]
	]
}
const SITING:={
	"vault":"Fit a Hearth at least 8 m below the surface. Connect pressurised rooms below the rock. Keep a clear walking route from the airlock.",
	"rail":"Choose a rail station. Run enabled lines between powered platforms. Freight counts at delivery and rides count on arrival at a terminus.",
	"array":"Choose a survey relay under open sky. Leave a clear 20 m span over the aerial. Power distant relays to extend the baseline."
}
const SERVICE:={
	"vault":"The night shift supplies two medical packs with each exchange. Keep the town occupied, pressurised and running.",
	"rail":"Regional dispatch returns four sections of track with each exchange. Keep the connected timetable powered.",
	"array":"The array can locate rich seams from the field book. Each exchange also returns a range sensor while the array is online."
}
const PREMIUM:={"vault":{"medical":2},"rail":{"railstock":4},"array":{"sensor":1}}
const TOWN:=[[3,3],[6,5],[12,8]]
const TRACK:=[[2,800,1,12],[3,2200,2,60],[4,4000,4,180]]
const BASE:=[0,400,1500]
const TENDERS:=[
	["Night shift bunks","A new sleeping ring needs quiet, insulated cabins.",{"panel":12,"liner":6,"life_kit":4},{"controller":2,"sensor":1}],
	["Dock seven","The tug crews are opening a berth on the dark side of the hub.",{"bulkhead":2,"harness":8,"beacon":2},{"gimbal":2,"bearing":4}],
	["Sky survey","An occultation camera will fly on the outboard boom.",{"lenses":6,"camera":2,"gimbal":2},{"radiation_chip":2,"medical":3}],
	["Coolant loop","Replace the exposed feed before the next work shift.",{"jacketed_line":6,"relief":3,"pump":4},{"imu":1,"controller":2}],
	["Lunar return","Flight control wants a second independent approach channel.",{"flight_rack":2,"beacon":3,"harness":6},{"oxygenator":3,"life_kit":8}],
	["Orchard deck","A pair of pressure gardens will feed the crews between flights.",{"biomat":8,"glass":12,"oxygenator":3},{"camera":2,"sensor":3}]
]

static func stage(key:String,index:int)->Array:
	return INSTALL[key][mini(index,2)]

static func contract(number:int)->Dictionary:
	# Rotate the brief after each accepted delivery. Repeat commissions
	# grow to a three-lot run and then stay within finite cargo holds.
	var entry:Array=TENDERS[number%TENDERS.size()]
	var lots:=mini(3,1+floori(float(number)/TENDERS.size()))
	var bill:={}
	var fees:={}
	for item:String in entry[2]:bill[item]=entry[2][item]*lots
	for item:String in entry[3]:fees[item]=entry[3][item]*lots
	return {"number":number,"title":entry[0],"text":entry[1],"bill":bill,"fees":fees,"lots":lots}

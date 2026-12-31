extends RefCounted
## Both routes use the same finite tools. None of the five licences is a
## dependency of a campaign order. The licence controls *which* retrofit
## or alternate recipe is available, never how much stock a tick creates.
const CAR:="wayfarer"
const AIR:=1800.
const CHARGE:=48.
const TONNES:=1650.
const VEHICLE:={"name":"Wayfarer W8","era":5,"category":"Vehicles",
	"cost":{"crawler_hull":1,"traction":2,"recirc":1,"service_hatch":1,"cell":2,"oxygen_pack":3},
	"size":Vector3(5.8,5.02,12.2),"kw":0.,
	"description":"Eight powered wheels, a sealed cabin, bunks, lab and two module sockets. Approach the rear hatch or inspect the running gear. Carries 1,650 kg."}
const KIT:={
	"survey_lamp":["Tripod lamp",2,"assembler",12.,{"plate":1,"wire":2,"silica":2},1.6,"Lamp","A freestanding floodlight. Aim before deploying. Runs for 30 minutes per charge."],
	"drop_anchor":["Descent winch",2,"assembler",21.,{"motor":1,"gear":1,"rope":4},4.2,"Winch","Stand at the lip and aim into the drop. Clip in here or at the lower end. Hoist, brake or pay out up to 75 m."],
	"strata_probe":["Seismic staff",3,"assembler",23.,{"sensor":1,"tube":2,"wire":1,"cell":1},3.1,"Staff","Locate archived transponders and check the roof at an investigation. Plant close to the source."],
	"field_tent":["Folded refuge",3,"pressure_shop",27.,{"skin":2,"air_loop":1,"seal":2,"oxygen_pack":1},9.6,"Refuge","A portable shelter with a scrubber. Enter through the fabric lock. Bring oxygen packs to refill."],
	"rock_jack":["Roof prop",3,"pressure_shop",19.,{"tube":2,"plate":2,"seal":1},6.4,"Prop","Shore an unstable passage within 20 m of an archived recorder. Deploy after a seismic survey."],
	"storm_lining":["Storm liner",4,"autoclave",27.,{"shield":2,"skin":2,"filter":1},19.,"Shield","Cabin radiation protection, plus a cooler electronics bay."],
	"jump_seats":["Rescue pallet",4,"coachworks",36.,{"skin":3,"medical":2,"recirc":1,"blanket":2},14.4,"Medical","Two isolation seats for the last team. Leave the module fitted until the pair are home."],
	"outrigger":["Field array",4,"coachworks",26.,{"mirror":2,"servo":2,"tracking_kit":1},12.6,"Array","Deploy an extra 3.8 kW of collectors when parked. Direct sunlight required."],
	"field_rack":["Mobile assay rack",4,"cleanroom",31.,{"spectrometer":1,"processor":1,"sensor":2},4.9,"Lab","Analyse field cores and expedition flight records in the mobile lab. Each job draws 0.25 kWh."]}
const HARDPOINTS:=["storm_lining","jump_seats","outrigger","field_rack"]
const EQUIPMENT:=["survey_lamp","drop_anchor","strata_probe","field_tent","rock_jack"]
const TITLES:=["Silver Lung","The Orrery","Relay Eight","Ember Vein","The Long Night"]
const GALLERIES:=[7,14,19,13,18]
const BRANCHES:=[0,1,0,0,0]
const BADGES:=["S-12","O-03","R-08","E-67","N-20"]
const ROLES:=["Intake manifold","Transit clock","Points cabinet","Turbine trip","Refuge uplink"]
const TASKS:=["Defrost the intake","Align the array","Throw the relay","Isolate the turbine","Power the rescue lock"]
const REPAIR:=[{"tube":2,"plate":2,"cell":1},{"mirror":2,"servo":1,"lenses":1},{"controller":1,"wire":4,"gear":2},{"hose":2,"heat_sink":2,"cell":1},{"recirc":1,"seal":2,"cell":2}]
const LINK:=[["Wet return","Laminar recovery"],["Depth survey","Orbit clock"],["South crossing","Exchange yard"],["Hot return","Armoured feeders"],["Bring them home"]]
const RESULT:=[
	["Recover a second water parcel by processing spent brine at a purifier.","Strip mineral fines into industrial filters at a reclaimer."],
	["See grade and buried deposit positions on Map → Regions. Track the surface above each seam.","Restore optical tracking. Advance scheduled orbital departures by opening a second window each revolution."],
	["Open a 484 m crossing under the southern ridge. The old bore will cut a clear passage for heavy vehicles or your own track.","Put Relay Eight back into service. Sell deliveries here for rolling stock, cell packs or cryogenic parts. Choices renew every shift."],
	["Reclaim 95% of the paid jacket heat at district heating plants.","Field-fit a substation for a wider feeder. Each upgraded link can pass up to 240 kW."],
	["Take both surveyors to a staffed Hearth. They can help keep field equipment and your medical station running."]]
const BILLS:=[
	[{"filter":4,"hose":3},{"impeller":1,"filter":2}],
	[{"spectrometer":1,"cable":2},{"link_chip":1,"transceiver":1}],
	[{"bit":2,"shield":2,"cell":3},{"bogie":1,"winch":1,"controller":1}],
	[{"condenser":2,"pump":1},{"breaker":2,"busbar":3}],
	[{"medical":2,"oxygen_pack":2,"cell":2}]]
const LEADS:=[
	"Sable's last pressure trace points to the Silver Lung ice vault. The return line froze from the inside. Look for the paired copper drums above the entrance.",
	"An independent clock at The Orrery still ticks at twice the posted duty rate. A surface telescope overlooks the old skylight.",
	"A duplicate waybill names a freight deck beyond the southern rim. Find the striped points cabinet over Relay Eight.",
	"The Ember Vein trip unit opened twelve seconds before the public alarm. The black turbine frame above the adit should hold the reason.",
	"Two heartbeats share one transmitter. Follow the carrier over The Long Night. The emergency habitat can keep recycling air until you start the transfer."]
const OLD:=[
	"2038 · Shift 76   /   Both pressure taps return the same serial. The foreman ordered the spare sensor wired across the live one. No independent alarm remains.",
	"2038 · Meridian transit   /   Star fixes show the shift clock ran slow. Someone copied yesterday's safe pressure trace onto the day of the rupture.",
	"2038 · Cargo receipt   /   Six return tickets charged. Four passengers cleared the scale. Two suits were charged as freight to hide a recovery flight.",
	"2038 · Local trip   /   Operator I. Wren cut the feed by hand. The heat spike was real. Head office removed the second sensor and blamed the operator for abandoning the shift.",
	"2038 · Shelter register   /   Two engineers reached the cold refuge. A rescue left without them. Their initials are still on the secondary bottle."]
const NEW:=[
	"2071 · Sable   /   I found the jumper behind the plate. It carried the same false reading into every district. We left one sample with the clock crew and sent a copy south by rail.",
	"2071 · Sable   /   I time-stamped the two archives against the limb of Earth. Check the actuator in Ember Vein. It tripped before anyone could have issued the order.",
	"2071 · Morrow   /   An old capsule went north with a false freight label. We followed it. The tower above Ember still has an independent trip recorder.",
	"2071 · Morrow   /   We found Wren's cut lever. The board called this a rescue, then erased her report. Sable and I followed the old line towards the north refuge. The roof came down behind us.",
	"2071 · Sable   /   We are both here. Morrow keeps winding the scrubber. Keep the old pump on until the transport is ready. Once you break the seal we must get both of us into the crawler."]
const VOICE:=["The return is frozen solid. Both gauges show the same pressure, down to the last digit.","Check the clock against Earthrise. Someone moved the emergency call by eleven minutes.","Four walked out. The other two left as cargo. Look at the scale ticket.","Wren pulled the lever herself. She saved everyone on the lower shift.","We can hear you through the pipe. Both of us. Tell us when the crawler is ready."]

static func populate(c)->void:
	for key:String in KIT:
		var g:Array=KIT[key]
		c.item(key,g[0],g[5],"electronics" if key in ["strata_probe","field_rack","survey_lamp"] else "cast")
		c.process(key,g[2],g[1],g[3],g[4],{key:1})
	for step in [["brine_return","purifier",26.,{"brine":3,"filter":1},{"water":2},"Closed brine return"],
		["fines_return","reclaimer",23.,{"mineral_fines":6,"fibre":1},{"filter":3},"Filter recovery"]]:
		c.process(step[0],step[1],4,step[2],step[3],step[4],step[5],true)
		c.recipes[step[0]].expedition=true

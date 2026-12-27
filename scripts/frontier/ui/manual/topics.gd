extends RefCounted
## Each step names the part of the drawing to inspect. The optional key
## legends always refer to a binding in the field or a fixed menu control.
const CHAPTERS:=["Field","Home","Build","Factory","Routes"]

# Match "ore" and "orebody", but not "before". A leading space also
# makes the first word of a title behave like any other word.
static func terms(text:String)->String:
	var words:=text.to_lower().replace("aluminum","aluminium").replace("sulfur","sulphur").replace("autoland","auto land")
	for mark in ["_","-","/","(",")",",","."]:words=words.replace(mark," ")
	return " "+words

static func contains_words(subject:String,words:PackedStringArray)->bool:
	for word in words:
		if not subject.contains(" "+word):return false
	return true

const ARTICLES:={
	"breath":{"chapter":0,"title":"First breath","note":"Your first Hearth","icon":"home","link":"craft",
		"terms":"starter supplies landing ore basalt silica field fabricator frame plate tile seal raw materials",
		"keys":[["survey","Survey"],["use","Interact"],["build","Construction"]],
		"steps":[
			["Gather","Collect the three minerals shown. The wreck is empty. Start crafting as you walk so the raw load never has to fit in your pack."],
			["Fabricate","Set the number of runs in the field fabricator. A single run makes one frame or a pair of plates, tiles or seals."],
			["Set down","Keep the liner, regulator and one gas cartridge for Hearth. Place the shell with its striped ramp clear, then use the ramp console."]]},
	"scan":{"chapter":0,"title":"Scanner returns","note":"Samples, seams and pins","icon":"scanner","link":"locator",
		"terms":"geology deposit rock mining outcrop bearing underground depth radar ore stock mineral atlas",
		"keys":[["survey","Hold to choose"],["use","Hold to mine"],["map","Atlas"]],
		"steps":[
			["Choose","Hold Survey, point at a mineral and release. Tap Survey again to refresh the returns. The pulse also records the sites on your atlas."],
			["Read","A loose sample runs out. A seam can support a miner. Switch the open scanner to industrial seams when choosing a factory site.",[["seams","Seams only"],["stock","Find stock"]]],
			["Reach","Follow the bearing and check depth before digging. Use the atlas to mark a return. At an exposed deposit, hold Interact to collect."]]},
	"reserve":{"chapter":0,"title":"Suit reserves","note":"Air, power and recovery","icon":"helmet","link":"inventory",
		"terms":"oxygen o2 suit battery recharge walk emergency cache rescue breakdowns lamp",
		"keys":[["inventory","Inventory"],["tabs","Equipment tab"]],
		"steps":[
			["Air","Check the oxygen gauge before leaving shelter. Use a gas cartridge under Equipment to refill your suit. Keep one for the first Hearth."],
			["Charge","The lamp and cutter draw suit power. Fit an emergency cell under Equipment or recharge in a powered, breathable room."],
			["Return","Recovery leaves a marked case. Allow five minutes, or three with a staffed recovery cot at your return site."]]},
	"work":{"chapter":0,"title":"Finding work","note":"Objectives and deliveries","icon":"orders","link":"orders",
		"terms":"goals objective current job next task progression research shipment hand over programme mission orders unlocks",
		"keys":[["log","Field desk"],["tabs","Change tab"]],
		"steps":[
			["Objectives","Open Programme and look for unfinished objectives. Check the requirement underneath each one. Earlier work already counts."],
			["Shipment","Check quantities before making more. Hand over supplies within 13 m of Hearth or a construction depot. Partial deliveries count."],
			["Unlocks","Check Unlocks for the equipment each era adds. For upgrades, open Research from the field desk and check the required bench."]]},
	"controls":{"chapter":0,"title":"Field controls","note":"Your current bindings","icon":"settings","link":"inventory",
		"terms":"controller gamepad keyboard mouse remap key bindings movement controls change settings crouch buttons hotkeys",
		"keys":[["pause","Pause and settings"]],
		"steps":[
			["On foot","The active device sets the prompts. Put the tool away to crouch with Precision. Stand up again once you are clear of the obstruction."],
			["Projector","With a projection active, Survey locks your aim. The tool wheel opens options instead. Put away backs out one step at a time."],
			["Desk","Menu navigation stays available after a rebind. Select a row to inspect it. Use the action shown on its page to confirm."]]},
	"seal":{"chapter":1,"title":"Commission Hearth","note":"At the ramp console","icon":"pressure","link":"craft",
		"terms":"pressure liner seat regulator gas cartridge seal startup commissioning test backup cell first habitat home h01",
		"keys":[["use","Ramp console"]],
		"steps":[
			["Liner","In a campaign, approach the striped ramp from outside. Fit the pressure liner and let the mount finish. The kit already includes this part."],
			["Regulator","Use the same console to seat the regulator. The first home has launch power. Supply later homes from a grid or an emergency cell."],
			["Seal test","Admit air and wait for full pressure and the seal check. If the test stops, restore power at the ramp. Cycle the lock after the test."]]},
	"lock":{"chapter":1,"title":"Airlock cycle","note":"Outside to cabin","icon":"airlock","link":"inventory",
		"terms":"pressure interlocks enter exit doors outer inner closed hatch airlock chamber atmosphere suit stuck",
		"keys":[["use","Operate hatch"]],
		"steps":[
			["Outer hatch","From outside, operate the ramp control. Wait for the outer hatch to open fully, then walk inside the chamber."],
			["Pressurise","Stand between the two hatches and operate the lock again. The outer door closes first. The chamber fills before the inner door opens."],
			["Inner hatch","When the inner hatch opens, walk into the cabin. To leave, enter the lock from inside and cycle it to recover air before opening outside."]]},
	"interlock":{"chapter":1,"title":"A hatch won’t open","note":"Check the interlock","icon":"lock","link":"inventory",
		"terms":"stuck door blocked airlock cannot enter hand crank inner hatch sealed air reserve power obstruction vacuum",
		"keys":[["use","Operate hatch"],["inventory","Check supplies"]],
		"steps":[
			["Obstruction","If the display asks you to step clear, move off the threshold. Stand in the middle of the lock so the first door can finish closing."],
			["Unsafe room","A disconnected rear collar or an unsafe cabin blocks entry. Check air and power. From inside, you can still use the hand crank to exit."],
			["Low reserve","An empty chamber needs 18 units of air. At Hearth or an air plant, open Air reserve and use a cartridge or pump from a tank within 22 m."]]},
	"rooms":{"chapter":1,"title":"Sealed rooms","note":"Where air can stay","icon":"structure","link":"build",
		"terms":"oxygen atmosphere leaks ordinary floor ceiling wall air plant pressure port room size gas pump tank",
		"keys":[["build","Construction"],["use","Inspect"]],
		"steps":[
			["Shell","An ordinary factory remains in vacuum. Use pressure-rated floors, walls and a continuous roof to close a room."],
			["Access","Use a lock docking wall for access. Join the rear of the auxiliary lock to the wall and leave its front facing vacuum."],
			["Supply","Power the air plant. Each 8 × 8 m deck in this example has a 4 m ceiling. The cartridge count includes a 25% reserve."]]},
	"refit":{"chapter":1,"title":"Pressure refit","note":"Rebuild a working hall","icon":"pressure","link":"build",
		"terms":"industrial upgrade conversion convert factory deck seal pressure port feed-through panels door reserve fill gas power isolation drain pump down recover reclaim empty change atmosphere",
		"keys":[["use","Inspect panel"],["build","Construction"]],
		"steps":[
			["Survey","Inspect a ground-level wall. Choose Pressure refit to price the hall. Lines use sealed ports. Fit a separate lock at the amber mark."],
			["Size","Try a different hall size. The pumps draw extra power while filling. The figures assume an empty building and a 25% emergency reserve."],
			["Recover","Clear the hall and lock. Use Recover atmosphere on the docking wall. Work in a suit at zero pressure. Resume filling when sealed."]]},
	"crew":{"chapter":1,"title":"Crew paths","note":"Berths and meals","icon":"crew","link":"orders",
		"terms":"crew housing living module control room berth galley table blocked path cabin c02 corridor quarters",
		"keys":[["log","Field desk"],["tabs","Crew tab"]],
		"steps":[
			["Connect","Connect crew quarters to a free pressure collar, or use a living module or control room. Supply the connected rooms with power and air."],
			["Furnish","Hearth’s bunk is private. Fit a berth and a galley table in a living module or control room. Keep the table out of the doorway."],
			["Walk through","Trace a clear path from the collar to each fixture. Check Programme under Crew for the missing rooms, fittings and parts plans."]]},
	"furnish":{"chapter":1,"title":"Making a home","note":"Storage, care and meals","icon":"home","link":"build",
		"terms":"quarters berth drawer private locker storage lights wall art print lighting colour nameplate clinic work bench fabrication tea galley table recovery cot hospital greenhouse basil radish sorrel crop harvest",
		"keys":[["use","Inspect room"],["build","Furnish"]],
		"steps":[
			["Settle in","Inspect a living module to name it, set the lights and hang a print. Goods left in a berth drawer stay out of construction stock."],
			["Work and rest","Keep a clear aisle to each fitting. Work benches speed up fabrication. A recovery cot restores suit air and charge faster in a powered room."],
			["Share a meal","Choose the next crop at a cultivation rack. Use the galley table to serve a ripe tray or call a tea break and keep the harvest."]]},
	"project":{"chapter":2,"title":"Place a projection","note":"Aim, turn and offset","icon":"build","link":"build",
		"terms":"build construction blueprint rotation placement precision fine alignment controls east north vertical offsets pattern floor section cut",
		"keys":[["left","Rotate left"],["right","Rotate right"],["action","Place"]],
		"steps":[
			["Orient","Choose a design and turn its projection to face the work. Check the clearance in the visor before placing."],
			["Align","Lock the aim point. In Tool options, move the projection east, north or vertically in quarter-metre steps.",[["survey","Lock aim"],["wheel","Tool options"]]],
			["Repeat","For modular pieces choose a line, rectangle or perimeter. Set the anchor first and place the far end second. Put away releases the anchor.",[["action","Set anchor or end"],["back","Step back"]]]]},
	"supply":{"chapter":2,"title":"Local supply","note":"Pack, rover and depot","icon":"packing","link":"packing",
		"terms":"missing parts material stock case locator transfer inventory backpack construction range 22 m shortage packing list trip track once",
		"keys":[["inventory","Inventory"],["log","Field desk"]],
		"steps":[
			["Pack","Packing list combines buildings and spare parts. Choose One trip to check off supplies as you use them and keep the original list."],
			["Nearby","Park the rover near the anchor. The build checks its hold and nearby depots after your pack. Distant stock stays at the other site."],
			["Collect","Goods inside a machine or a field case must be collected first. Use Stock finder to mark them and Inventory under Nearby to inspect local cases."]]},
	"earth":{"chapter":2,"title":"Cut, fill and grade","note":"Balance loose spoil","icon":"earth","link":"earth",
		"terms":"geology excavate terraforming cutter dig grade pad level width spoil earthworks charge",
		"keys":[["action","Apply brush"],["wheel","Tool options"]],
		"steps":[
			["Cut","Aim the spherical cutter at bare terrain. The hatched volume becomes loose spoil. Check suit charge before a long excavation."],
			["Fill","Fill raises the surface. Check your loose balance in Earthworks. If you run short, cut material from higher ground first."],
			["Grade","The pad cuts high ground and fills the low side. Height limits how far it reaches above and below the bed. Check the grade before cutting."]]},
	"passage":{"chapter":2,"title":"Tunnel clearance","note":"Grade and headroom","icon":"utilities","link":"earth",
		"terms":"mole roadheader excavation slope profile height factory passages crouch rail tunnel headroom",
		"keys":[["survey","Lock aim"],["wheel","Set profile"]],
		"steps":[
			["Profile","Aim into the entrance. Check the end view for walking clearance and leave space for services. Width and height are independent."],
			["Gradient","A negative grade descends away from you. A 10% grade changes height by one metre in ten. Keep a rail approach within 14%."],
			["Passage","Hold Precision to crouch. Your knees tuck under low pipes and cables. Leave over 1.12 m for the pack or 1.9 m to walk upright. Back out if the gap narrows.",[["back","Put away"],["slow","Hold to crouch"]]]]},
	"plans":{"chapter":2,"title":"Save a design","note":"What moves with a copy","icon":"blueprints","link":"blueprints",
		"terms":"blueprint template anchor design library selection sample copy layout reconnect materials storage",
		"keys":[["action","Select piece"],["survey","Review selection"]],
		"steps":[
			["Select","Start a design in the Design library. Select the anchor first, then the other installed pieces. Choose a selected piece again to remove it from the group."],
			["Review","Review the group before recording it. Recipes and internal connections travel with the design. Stored cargo, charge, air and upgrades stay put."],
			["Reconnect","Project the saved design with local supplies. Reconnect the external terminals at the new site. The original assembly stays in place.",[["action","Place"],["wheel","Tool options"]]]]},
	"hotbars":{"chapter":2,"title":"Named hotbars","note":"Assign and recall designs","icon":"favourites","link":"hotbar",
		"terms":"shortcuts construction quick build wheel dial field kit slots keyboard controller gamepad numbers clear replace switch",
		"keys":[["build","Construction"],["bar_edit","Hotbars"],["choose","Assign"]],
		"steps":[
			["Assign","In Construction, select a design. Click a numbered slot or press its number. On a controller, open Hotbars and choose a slot. This saves a shortcut."],
			["Organise","Use left or right in Hotbars to switch sets. Rename each set for the job. Clearing a slot leaves every installed piece in place.",[["adjust","Switch"],["bar_name","Rename"],["bar_clear","Clear slot"]]],
			["Recall","With tools stowed, open Quick build. A filled slot starts a projection. An empty slot opens Construction. Try slot 3 on this practice dial."]]},
	"ports":{"chapter":3,"title":"Machine ports","note":"From seam to depot","icon":"links","link":"links",
		"terms":"flow production raw ore source intake output input terminal press miner seam depot conveyor machine side",
		"keys":[["action","Choose terminal"],["survey","Add support"],["back","Undo step"]],
		"steps":[
			["Source","Place a miner on an ore seam. Start the conveyor at its output. In the drawing a filled socket sends material and a hollow one receives it."],
			["Process","Finish at the press input. Match the recipe to the incoming ore. The example uses a single miner at normal speed with no interruptions."],
			["Store","Connect a second line from the press output to the depot. Supply electricity separately to the miner, press and depot."]]},
	"lines":{"chapter":3,"title":"Belts, lifts and pipes","note":"Route the right line","icon":"belt","link":"links",
		"terms":"conveyor tier vertical line filter product per minute head pressure booster pump transport supports waypoints",
		"keys":[["action","Choose terminal"],["survey","Add support"],["wheel","Tier and filter"]],
		"steps":[
			["Belt","Start at an output. Add supports to steer around obstacles and finish at an input. Both ends must accept the filter you choose."],
			["Lift","Use a vertical conveyor if a belt would climb too steeply. Choose the output first, even when the load travels down."],
			["Pipe","Carry one fluid per pipe. Check the highest point of the route. Use a booster pump to raise the available head from 12 m to 84 m."]]},
	"orders":{"chapter":3,"title":"Workshop orders","note":"Choose how much to run","icon":"queue","link":"catalog",
		"terms":"production recipes repeat batch tracked queue process run jobs output manufacture order continuous cycles",
		"keys":[["use","Inspect machine"],["tabs","Change tab"]],
		"steps":[
			["Repeat","Use Repeat for continuous production. Check the queue first. Switching to Repeat replaces the waiting orders after confirmation."],
			["Batch","Set the number of cycles on Batch. Multiply the recipe inputs and outputs by that count. The order ends after its last cycle."],
			["Tracked","Track a design or delivery. At a machine, use Tracked to queue one step or all listed steps. Check Queue for missing inputs."]]},
	"power":{"chapter":3,"title":"Power islands","note":"Supply and protection","icon":"power","link":"grid",
		"terms":"grid troubleshooting outage blackout shed battery bank generation surge circuit priority transmission wire pylon substation",
		"keys":[["log","Field desk"],["use","Inspect station"]],
		"steps":[
			["Connect","An island shares power through connected leads. Check for a missing span before adding generation. Join two substations for a long trunk."],
			["Store","Connect a reserve bank to the same island. Check Power forecast for a drop in generation and make sure the bank has time to charge."],
			["Prioritise","If demand exceeds supply, check the loads that lost power. Priority 0 is served first. Set priority on the station’s Service tab."]]},
	"stalls":{"chapter":3,"title":"Stalled machinery","note":"Read the symptoms","icon":"warning","link":"grid",
		"terms":"broken idle not working stalled machine troubleshoot overheating heat radiator coolant thermal trip missing inputs blocked output full filter",
		"keys":[["use","Inspect machine"],["log","Field desk"]],
		"steps":[
			["No feed","Check that the source has stock and a matching output. Inspect the filter, the receiver’s current recipe and any earlier jobs in its queue."],
			["Output full","Follow the outgoing line to the receiver. Free storage there or route the product elsewhere. Check every output of a multi-product process."],
			["Too hot","A thermal trip pauses work. Connect a radiator on the same circuit. Check the heat margin and slow the machine if it heats up again."]]},
	"automatic":{"chapter":3,"title":"Automatic loads","note":"Reserve and heat guards","icon":"switch","link":"grid",
		"terms":"keep 25 50 75 bank auto surplus idle power not running reserved automatic loads service heat guard wait held cool restart fuel cell",
		"keys":[["use","Inspect machine"],["tabs","Service tab"]],
		"steps":[
			["Reserve","Choose Automatic loads under Service on a production machine. Keep 25%, 50% or 75% protects each bank. Restarting on storage needs five extra points."],
			["Surplus","Surplus only waits for spare generation. Both protected modes wait for priority loads and avoid fuel cells. Direct generation can restart a paused drive."],
			["Heat guard","Enable Heat guard separately. The machine rests at 75 °C and resumes at 55 °C. Your current batch stays in the machine while it cools."]]},
	"relay":{"chapter":4,"title":"Survey relays","note":"Build from above","icon":"mast","link":"sites",
		"terms":"remote site overhead camera robotics survey mast above plan settlement depots saved designs",
		"keys":[["log","Field desk"],["camera","Leave mast"]],
		"steps":[
			["Visit","Within 36 m of a powered mast, choose Local view in Settlements → Masts. Approach within 16 m to register your visit for remote use."],
			["Pan","Move to pan and look to orbit. Lower the camera for precise work. Keep the entire design within 36 m of the mast.",[["jump","Raise view"],["slow","Lower view"]]],
			["Remote","Research Robotics. From a breathable room, choose Remote view. Project a saved design. Stock a powered depot within 22 m of both the mast and the first piece.",[["build","Design library"],["camera","Leave mast"]]]]},
	"tern":{"chapter":4,"title":"Tern service","note":"Record a rover trail","icon":"vehicles","link":"dispatch",
		"terms":"freight driver dispatch route truck shuttle Kestrel trail recording exchange cargo depot Tern kit vehicle road",
		"keys":[["log","Field desk"],["use","Inspect stop"]],
		"steps":[
			["Stops","Place powered Tern exchanges at least 48 m apart. Keep a powered depot within 22 m of each. Stock one and leave room at the other."],
			["Drive","Record in Kestrel within 40 m of each exchange. Either direction works. To resume after a stop, park within 3 m of the last sample."],
			["Dispatch","Supply one Tern drive kit per vehicle at the cargo origin. In Freight, select the exchange and choose New service. Allow time to recharge."]]},
	"rail":{"chapter":4,"title":"Rail paths","note":"Signals and grades","icon":"dispatch","link":"dispatch",
		"terms":"Switchback rail train signal track crossing occupancy block path route passenger freight 14% incline",
		"keys":[["log","Field desk"],["tabs","Change tab"]],
		"steps":[
			["Alignment","Power both stations. Place signals before laying track. In a new service, add the signals in order, then choose the destination."],
			["Signals","A block signal divides the line. A path signal protects the route up to the next block signal. Red means the reservation is occupied."],
			["Grade","A climb of 14 m in 100 m is the maximum grade. Lengthen the approach or excavate a gentler cut. Keep buildings clear of the track."]]},
	"hopper":{"chapter":4,"title":"Hopper freight","note":"Fuel and landing space","icon":"port","link":"dispatch",
		"terms":"Skipjack pad air freight hydrogen liquid oxygen fuel cargo manifest propellant sky route return",
		"keys":[["log","Field desk"],["use","Inspect stop"]],
		"steps":[
			["Pads","Power both pads and place a powered depot within 22 m of each. Check the sky above each pad for overhead cables and buildings."],
			["Fuel","At the origin, supply liquid hydrogen and liquid oxygen in separate powered reservoirs within 22 m of the pad."],
			["Load","A hopper carries up to eight parcels or 96 kg, whichever comes first. Leave enough space at the receiver and check the next scheduled load."]]},
	"flight":{"chapter":4,"title":"Flight pack","note":"Thrust and landing","icon":"jet","link":"research",
		"terms":"orbital engineering jet pack propellant hydrogen fly climb descend takeoff weight limit brake hover",
		"keys":[["wheel","Tool wheel"],["inventory","Check mass"]],
		"steps":[
			["Prepare","Research orbital engineering. Within 12 m of a hydrogen tank open Inventory, Equipment, Flight pack. X refuels. Take off with over 12 s."],
			["Climb","Stand outside with a load of 90 kg or less. Enable thrust from the tool wheel. Use Jump to climb and Precision to descend.",[["jump","Climb"],["slow","Descend"]]],
			["Land","Release to brake. AGL is height above ground. Auto-land starts at the white flight reserve mark. With unlimited fuel, land manually.",[["slow","Descend"],["wheel","Tool wheel"]]]]},
}

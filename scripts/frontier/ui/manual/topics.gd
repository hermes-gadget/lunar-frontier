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
	"breath":{"chapter":0,"title":"First Breath","note":"Your first Hearth","icon":"home","link":"craft",
		"terms":"starter supplies landing ore basalt silica field fabricator frame plate tile seal raw materials",
		"keys":[["survey","Survey"],["use","Interact"],["build","Construction"]],
		"steps":[
			["Gather","Hold Survey and select Iron breccia. At an exposed sample, aim and hold Interact. Two iron make one frame."],
			["Fabricate","In Orders, open a part’s Recipe. Craft uses supplies from your pack. While a batch runs, open another recipe and select Scan for a missing mineral."],
			["Set down","When the Hearth kit is complete, choose Place in Orders. Keep the striped ramp clear. Use the ramp console to fit the supplied liner and regulator and admit air."]]},
	"scan":{"chapter":0,"title":"Scanner returns","note":"Samples, seams and pins","icon":"scanner","link":"locator",
		"terms":"geology deposit rock mining outcrop bearing underground depth radar ore stock mineral atlas busy crafting scan while fabricating running batch",
		"keys":[["survey","Hold to choose"],["use","Hold to mine"],["map","Atlas"]],
		"steps":[
			["Choose","With tools stowed, hold Survey, choose a mineral and release. Tap to scan again. A suit batch keeps running while you scan."],
			["Read","A loose sample runs out. Use Seams only when siting a miner. Choose Find stock in the scanner wheel to locate stored material of the selected kind.",[["seams","Seams only"],["stock","Find stock"]]],
			["Reach","Follow the focused bearing or mark a return on the atlas. Check its depth. Aim at exposed ore and hold Interact until a piece comes loose."]]},
	"reserve":{"chapter":0,"title":"Suit reserves","note":"Air, power and recovery","icon":"helmet","link":"inventory",
		"terms":"oxygen o2 suit battery recharge walk emergency cache rescue breakdowns lamp",
		"keys":[["inventory","Pack"],["tabs","Equipment tab"]],
		"steps":[
			["Air","Check the oxygen gauge before leaving shelter. Use a gas cartridge under Equipment to refill your suit. Keep one for the first Hearth."],
			["Charge","The lamp and cutter draw suit power. Use an emergency cell in Pack → Equipment or recharge in a powered, breathable room."],
			["Return","Use Return on foot in Equipment to check the route and mark shelter. If rescued, look for the marked recovery case."]]},
	"work":{"chapter":0,"title":"Finding work","note":"Objectives and deliveries","icon":"orders","link":"orders",
		"terms":"goals objective current job next task progression research shipment hand over programme mission orders unlocks",
		"keys":[["log","Orders"],["tabs","Change tab"]],
		"steps":[
			["Orders","Open Orders for the active job. Programme shows all checks and unlocks. Tools opens the Field manual, Shift clock and Stock finder."],
			["Shipment","Within 13 m of Hearth or a construction depot, choose Review on the shipment in Orders. Check quantities and sources. Partial deliveries count."],
			["Unlocks","Open Programme → Unlocks to see what each era adds. Use Research to check the technology, parts and workbench requirements."]]},
	"controls":{"chapter":0,"title":"Field controls","note":"Your current bindings","icon":"settings","link":"inventory",
		"terms":"controller gamepad keyboard mouse remap key bindings movement controls change settings crouch buttons hotkeys",
		"keys":[["pause","Pause and settings"]],
		"steps":[
			["On foot","Use the bindings shown below for your active device. Put the tool away, then hold Precision to crouch under an obstruction."],
			["Projector","With a projection active, Survey locks or unlocks its position. Field kit opens Tool options. Put away backs out one step at a time."],
			["Desk","Up and Down select a row. Use the displayed action to confirm. Open Pause → Settings to change your field bindings."]]},
	"continuity":{"chapter":0,"title":"Saves and sandbox","note":"Resume or start a new colony","icon":"home","link":"orders",
		"terms":"2.0 2.1 upgrade update continuity continue load game save game campaign sandbox unlimited materials free play post launch old colony",
		"keys":[["pause","Pause menu"]],
		"steps":[
			["Resume 2.0","In the same profile, choose Load game and select your existing 2.0 colony. Open Orders for the current job and Programme → History for past milestones."],
			["Sandbox","Choose New expedition → Sandbox. All designs are unlocked. Set Unlimited on the mode screen for free materials. Facilities still need power."],
			["Free play","After Mars departure, save and resume the same campaign. Programme has surface contracts. Spaceport → Service trials tracks optional tanker runs."]]},
	"seal":{"chapter":1,"title":"Commission Hearth","note":"Campaign ramp console","icon":"pressure","link":"craft",
		"terms":"pressure liner seat regulator gas cartridge seal startup commissioning test backup cell first habitat home h01",
		"keys":[["use","Ramp console"]],
		"steps":[
			["Liner","At Hearth’s striped ramp, use the console to fit the supplied pressure liner. Wait for the mount to finish."],
			["Regulator","At the same console, fit the regulator. The first Hearth has launch power. Later homes need grid power or an emergency cell."],
			["Seal test","Choose Admit air and test. After the test, open the outer hatch and cycle the lock. Walk through the inner hatch into the cabin to finish First Breath."]]},
	"lock":{"chapter":1,"title":"Airlock cycle","note":"Outside to cabin","icon":"airlock","link":"inventory",
		"terms":"pressure interlocks enter exit doors outer inner closed hatch airlock chamber atmosphere suit stuck",
		"keys":[["use","Operate hatch"]],
		"steps":[
			["Outer hatch","Use the ramp control from outside. Wait for the outer hatch to open fully, then walk to the middle of the chamber."],
			["Pressurise","From inside the chamber, operate the lock. The outer hatch closes and the chamber fills before the inner hatch opens."],
			["Inner hatch","Walk into the cabin when the inner hatch opens. To leave, enter the chamber from the cabin and cycle the lock back to vacuum."]]},
	"interlock":{"chapter":1,"title":"A hatch won’t open","note":"Check the interlock","icon":"lock","link":"inventory",
		"terms":"stuck door blocked airlock cannot enter hand crank inner hatch sealed air reserve power obstruction vacuum",
		"keys":[["use","Operate hatch"],["inventory","Check supplies"]],
		"steps":[
			["Obstruction","If the display asks you to step clear, move off the threshold. Stand in the middle of the lock so the first door can finish closing."],
			["Unsafe room","A disconnected rear collar or an unsafe cabin blocks entry. Check air and power. From inside, you can still use the hand crank to exit."],
			["Low reserve","An empty chamber needs 18 air units. At Hearth or an air plant, open Air reserve. Use a cartridge or pump breathing air from a tank within 22 m."]]},
	"rooms":{"chapter":1,"title":"Sealed rooms","note":"Where air can stay","icon":"structure","link":"build",
		"terms":"oxygen atmosphere leaks ordinary floor ceiling wall air plant pressure port room size gas pump tank",
		"keys":[["build","Construction"],["use","Inspect"]],
		"steps":[
			["Shell","To hold air, enclose the room with pressure-rated floors, walls and a continuous roof. Use sealed crossings where lines pass through."],
			["Access","Place a lock docking wall. Join the rear of the auxiliary lock to it with the outer hatch facing vacuum. Keep both approaches clear."],
			["Supply","Power and supply the air plant. This example uses 8 × 8 m decks and a 4 m ceiling. It includes one lock or 25% spare air, whichever needs more."]]},
	"refit":{"chapter":1,"title":"Pressure refit","note":"Rebuild a working hall","icon":"pressure","link":"build",
		"terms":"industrial upgrade conversion convert factory deck seal pressure port feed-through panels door reserve fill gas power isolation drain pump down recover reclaim empty change atmosphere",
		"keys":[["use","Inspect panel"],["build","Construction"]],
		"steps":[
			["Survey","Inspect a wall. Open Pressure refit → Whole enclosure. Use Mark opening if shown. Review sealed crossings, air and the bill before fitting panels."],
			["Size","The room’s volume sets the air and circulation needed. Allow extra power while filling. Use the enclosure survey for your hall’s actual figures."],
			["Recover","Clear the hall and lock. At the docking wall, choose Isolate hall, then Start recovery. Work in a suit at zero pressure. Choose Resume filling once resealed."]]},
	"crew":{"chapter":1,"title":"Crew paths","note":"Berths and meals","icon":"crew","link":"orders",
		"terms":"crew housing living module control room berth galley table blocked path cabin c02 corridor quarters",
		"keys":[["log","Orders"],["tabs","Crew tab"]],
		"steps":[
			["Connect","Connect crew quarters to a free pressure collar, or use a living module or control room. Supply the connected rooms with power and air."],
			["Furnish","Hearth’s bunk is private. Fit a berth and a galley table in a living module or control room. Keep the table out of the doorway."],
			["Walk through","Keep a clear path from the collar to each fixture. Programme → Crew shows missing rooms, fittings and supplies."]]},
	"furnish":{"chapter":1,"title":"Making a home","note":"Storage, care and meals","icon":"home","link":"build",
		"terms":"quarters berth drawer private locker storage lights wall art print lighting colour nameplate clinic work bench fabrication tea galley table recovery cot hospital greenhouse basil radish sorrel crop harvest",
		"keys":[["use","Inspect room"],["build","Furnish"]],
		"steps":[
			["Settle in","Inspect a living module to name it, set the lights and hang a print. Goods left in a berth drawer stay out of construction stock."],
			["Work and rest","Keep a clear aisle to each fitting. Craft beside a work bench to finish faster. Recharge faster by a recovery cot in a powered, breathable room."],
			["Share a meal","Choose the next crop at a cultivation rack. Use the galley table to serve a ripe tray or call a tea break and keep the harvest."]]},
	"project":{"chapter":2,"title":"Place a projection","note":"Aim, turn and offset","icon":"build","link":"build",
		"terms":"build construction blueprint rotation placement precision fine alignment controls east north vertical offsets pattern floor section cut",
		"keys":[["left","Rotate left"],["right","Rotate right"],["action","Place"]],
		"steps":[
			["Orient","Choose a design and rotate its projection. Check the clearance in the visor. Hold Precision while aiming to release nearby snapping."],
			["Align","Lock the aim point. In Tool options, move the projection east, north or vertically in quarter-metre steps.",[["survey","Lock aim"],["wheel","Tool options"]]],
			["Repeat","In Tool options, choose a line, rectangle or perimeter. Mark two corners, then review the pattern and bill. Put away releases the first corner.",[["action","Set anchor or end"],["back","Step back"]]]]},
	"supply":{"chapter":2,"title":"Local supply","note":"Pack, rover and depot","icon":"packing","link":"packing",
		"terms":"missing parts material stock case locator transfer inventory backpack construction range 22 m shortage packing list trip track once",
		"keys":[["inventory","Pack"],["log","Orders"]],
		"steps":[
			["Pack","Select a missing part in Build to open its recipe or process. Use Packing list to combine parts for several designs and load them for a trip."],
			["Nearby","Construction uses your pack first, then a parked Kestrel and construction depots within 22 m of the build site. Suit recipes use your pack."],
			["Collect","Open Orders → Tools → Stock finder to locate stored parts. Mark a location and collect the goods there. Pack → Nearby lists reachable cases."]]},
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
	"relocate":{"chapter":2,"title":"Move or dismantle","note":"Connected equipment","icon":"rotate","link":"build",
		"terms":"relocate rotate connected machine move moving position reroute belt pipe cable dismantle dismantling salvage remove recover refund cargo parts",
		"keys":[["build","Construction"],["action","Apply"]],
		"steps":[
			["Select","In Build → Utilities, equip Move equipment. Aim at an installed machine and apply. Rotate in place, or tap Survey to unlock and aim at a new spot.",[["left","Turn left"],["right","Turn right"],["survey","Unlock aim"]]],
			["Review move","Apply to review line changes, parts costs and returned cargo. Stock, recipe and jobs move with the machine. If you see Review changed, check the bill again."],
			["Dismantle","Equip Dismantle in Build → Utilities or Salvage in Field kit. Review lost links, recovered stock and vented air. Overflow goes in a case on site.",[["wheel","Field kit"],["action","Apply"]]]]},
	"ports":{"chapter":3,"title":"Machine ports","note":"From seam to depot","icon":"links","link":"links",
		"terms":"flow production raw ore source intake output input terminal press miner seam depot conveyor machine side",
		"keys":[["action","Choose terminal"],["survey","Add support"],["back","Undo step"]],
		"steps":[
			["Source","Survey Iron breccia with Seams only. Place a surface miner on an exposed seam. Start a conveyor at its output.",[["survey","Survey"],["seams","Seams only"]]],
			["Process","Connect to the press input and select Structural frame on the press. Wire the miner, press and depot to power separately."],
			["Store","Belt frames from the press output to the depot. Foundations needs one belt arrival, 12 press-made frames and a shipment of 12 frames plus 8 tiles."]]},
	"lines":{"chapter":3,"title":"Belts, lifts and pipes","note":"Route the right line","icon":"belt","link":"links",
		"terms":"conveyor tier vertical line filter product per minute head pressure booster pump transport supports waypoints",
		"keys":[["action","Choose terminal"],["survey","Add support"],["wheel","Tier and filter"]],
		"steps":[
			["Belt","Start at an output. Use Survey to add supports and Put away to undo the last one. Finish at an input that accepts the product.",[["action","Connect"],["survey","Add support"],["back","Undo support"]]],
			["Lift","Use a vertical conveyor if a belt would climb too steeply. Choose the output first, even when the load travels down."],
			["Pipe","Carry one fluid per pipe. Check the route’s highest point. A plain pipe lifts up to 12 m. A booster pump lifts up to 84 m above its outlet."]]},
	"orders":{"chapter":3,"title":"Workshop orders","note":"Choose how much to run","icon":"queue","link":"catalog",
		"terms":"production recipes repeat batch tracked queue process run jobs output manufacture order continuous cycles",
		"keys":[["use","Inspect machine"],["tabs","Change tab"]],
		"steps":[
			["Repeat","On the machine’s recipe panel, use Repeat for continuous production. Switching to Repeat replaces queued orders after confirmation."],
			["Batch","Set the number of cycles on Batch. Multiply the recipe inputs and outputs by that count. The order ends after its last cycle."],
			["Tracked","Track a design or shipment. At the machine, use Tracked to review and queue work for it. Use Queue to find missing inputs."]]},
	"power":{"chapter":3,"title":"Electrical grids","note":"Supply and protection","icon":"power","link":"grid",
		"terms":"grid troubleshooting outage blackout shed battery bank generation surge circuit priority transmission wire pylon substation",
		"keys":[["log","Orders"],["use","Inspect station"]],
		"steps":[
			["Connect","Equipment shares power through connected leads. Check for a missing cable before adding generation. Use linked substations for long spans."],
			["Store","Connect a reserve bank to the same grid as the load. Check Power forecast for the next drop in generation and time for the bank to charge."],
			["Prioritise","If a grid cannot meet demand, check which machines lost power. Set Priority in the station’s Service tab. Priority 0 gets power first."]]},
	"stalls":{"chapter":3,"title":"Stalled machinery","note":"Read the symptoms","icon":"warning","link":"grid",
		"terms":"broken idle not working stalled machine troubleshoot overheating heat radiator coolant thermal trip missing inputs blocked output full filter",
		"keys":[["use","Inspect machine"],["log","Orders"]],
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
	"forecast":{"chapter":3,"title":"Forecasts and time","note":"Power forecast, Shift clock and Grid watch","icon":"grid","link":"grid",
		"terms":"solar shadow shade sunrise sunlight blackout demand reserve battery wait fast forward time compression industrial cryoplant qualification 75 kw grid watch",
		"keys":[["log","Orders"]],
		"steps":[
			["Forecast","In Orders → Tools → Power forecast, choose the grid that feeds your load. Compare generation, demand and reserve. Check for shade and solar events."],
			["Advance time","Start shift pauses for shade. Grid watch checks the next six minutes before continuing. Both pause for solar alerts, outages or low air.",[["use","Stop early"]]],
			["Grid trial","Run a cryogenic plant. To qualify, its grid must generate at least 75 kW and supply every load for 60 continuous seconds. Check the trial at the plant."]]},
	"relay":{"chapter":4,"title":"Survey relays","note":"Build from above","icon":"mast","link":"sites",
		"terms":"remote site overhead camera robotics survey mast above plan settlement depots saved designs",
		"keys":[["log","Orders"],["camera","Leave mast"]],
		"steps":[
			["Visit","In Settlements → Masts, choose Local view within 36 m of a powered mast. Approach within 16 m to register it for remote use."],
			["Pan","Move to pan and look to orbit. Lower the camera for precise work. Keep the entire design within 36 m of the mast.",[["jump","Raise view"],["slow","Lower view"]]],
			["Remote","Research Robotics. From a breathable room, choose Remote view. Project a saved design. Stock a powered depot within 22 m of both the mast and the first piece.",[["build","Design library"],["camera","Leave mast"]]]]},
	"tern":{"chapter":4,"title":"Tern service","note":"Record a rover trail","icon":"vehicles","link":"dispatch",
		"terms":"freight driver dispatch route truck shuttle Kestrel trail recording exchange cargo depot Tern kit vehicle road",
		"keys":[["log","Orders"],["use","Inspect stop"]],
		"steps":[
			["Stops","Power two Tern exchanges at least 48 m apart and a depot within 22 m of each. Check Kestrel’s Trip cargo and traction charge before driving."],
			["Drive","In Kestrel, open Orders for the Route recorder. Start and stop within 40 m of the exchanges. Use Inspect recording to check or re-drive a stretch."],
			["Dispatch","In Freight, select the cargo origin and choose New service. Supply a drive kit per Tern. Check receiving room and charge. Recall before replacing a route."]]},
	"rail":{"chapter":4,"title":"Rail paths","note":"Signals and grades","icon":"dispatch","link":"dispatch",
		"terms":"Switchback rail train signal track crossing occupancy block path route passenger freight 14% incline",
		"keys":[["log","Orders"],["tabs","Change tab"]],
		"steps":[
			["Alignment","Power both stations. In Freight, start a new service at the origin. If you installed signals, add them in route order before choosing the destination."],
			["Signals","A block signal divides the line. A path signal protects the route up to the next block signal. Red means the reservation is occupied."],
			["Grade","A climb of 14 m in 100 m is the maximum grade. Lengthen the approach or excavate a gentler cut. Keep buildings clear of the track."]]},
	"hopper":{"chapter":4,"title":"Hopper freight","note":"Fuel and landing space","icon":"port","link":"dispatch",
		"terms":"Skipjack pad air freight hydrogen liquid oxygen fuel cargo manifest propellant sky route return",
		"keys":[["log","Orders"],["use","Inspect stop"]],
		"steps":[
			["Pads","Power both pads and place a powered depot within 22 m of each. Check the sky above each pad for overhead cables and buildings."],
			["Fuel","At the origin, supply liquid hydrogen and liquid oxygen in separate powered reservoirs within 22 m of the pad."],
			["Load","A hopper carries up to eight parcels or 96 kg, whichever comes first. Leave enough space at the receiver and check the next scheduled load."]]},
	"flight":{"chapter":4,"title":"Flight pack","note":"Thrust and landing","icon":"jet","link":"research",
		"terms":"orbital engineering jet pack propellant hydrogen fly climb descend takeoff weight limit brake hover",
		"keys":[["wheel","Tool wheel"],["inventory","Check mass"]],
		"steps":[
			["Prepare","Research Orbital engineering. Within 12 m of a hydrogen tank, use Refuel in Pack → Equipment → Flight pack. Take off with more than 12 s of fuel."],
			["Climb","Stand outside with a load of 90 kg or less. Enable thrust from the tool wheel. Use Jump to climb and Precision to descend.",[["jump","Climb"],["slow","Descend"]]],
			["Land","Release to brake. AGL is height above ground. Auto-land starts at the white flight reserve mark. With unlimited fuel, land manually.",[["slow","Descend"],["wheel","Tool wheel"]]]]},
	"launch":{"chapter":4,"title":"Launch Harrier","note":"Flight checks and turnaround","icon":"port","link":"port",
		"terms":"mars gateway launch tanker ground service flight checks checklist clearance hold apron pad integration hall telemetry reservoir cryogen loaded oxygen hydrogen crew turnaround docking trials",
		"keys":[["log","Orders"]],
		"steps":[
			["Check the pad","Open the flight Checklist in Orders or Flight checks at the Spaceport. Check the selected pad, powered facilities and clear ascent. Follow the first hold."],
			["Load and launch","In Ground service, load one tanker and 24 each of liquid oxygen and hydrogen from powered stores within 110 m. When cleared, confirm Launch Harrier."],
			["Repeat flights","Flight 02 needs automatic turnaround. Keep all three specialists supplied for flights 02 and 03, with 300 s continuous service for 03. Use Service watch to check."]]},
}

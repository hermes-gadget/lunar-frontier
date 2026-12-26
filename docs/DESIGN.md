# Lunar Frontier · field manual

## The promise

Drive home along the track you surveyed. See the next load crossing the ridge without you. The press has finished making wall panels while you were away. Beyond the windows of an airlock you installed, someone has turned on the lights.

The first-person expedition spans a fictional six-kilometre polar district. EVA, cockpit, chase and local survey-mast cameras keep projects grounded in a place the player knows. A fresh sandbox opens all construction options and can waive costs. Campaign worlds remain playable after launch.

## Five construction orders

| Order | Work | Unlock |
|---|---|---|
| First Light | Unfold Shearwater 07 at Landing Bench. Harness Sun Saddle, connect Kiln Quarry and press 12 structural cassettes. The first three form a rover ramp. | Kestrel and thermal survey kit |
| Beneath the Ice | Drive to Cold Cut or either of two other ice deposits. Bring back ice. Purify water and finish the pressure wing. | Inez, road exchange, fuel cells and transmission |
| The Long Road | Establish life support, ship cargo on a route you drove and use basalt from Switchback Pass for insulation. | Sam, advanced optics and the surface power lander |
| Long Shadow | Extract silica and ilmenite from any of their six deposits. Make cryogenic hardware and prove power resilience. | Noor, launch works |
| Beyond the Moon | Sustain the crew and fuel a tanker at Departure Terrace. | Mars departure and continued play |

The target is three to five hours for a first campaign. Progress through deliveries and working systems. Keep several useful jobs available during construction. Credit earlier work and expose the next demand before the present one completes. Give each intermediate product a recurring use.

## Engineering principles

* Let players diagnose flow in the world. The stopped carrier, full hopper and gap before the press should tell the same story as the inspection panel. Printed chevrons align on coupled sockets.
* Teach one drive, then allow a player to register the corridor, adjust a segment, validate stops and dispatch a hauler. Preserve cargo ownership from reservation through delivery.
* Keep gravity at 1.62 m/s². The suit limits takeoff impulse. Soft landings, low traction, loaded chassis inertia and dust arcs matter. Exterior sound reaches the player through suit, radio and physical contact.
* Forecast low sunlight and moving terrain shadows on a compressed clock. Protect habitation. Provide rescue, lander emergency power and time advance with interruptible events.
* Avoid repeated busywork through reusable assemblies, upgrade-in-place, precise placement, deconstruction refunds and accessible local stores.

### References

[Moon measurements](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html) and [polar illumination](https://science.nasa.gov/svs/lunar-south-pole-illumination-with-earth-and-sun/) inform the physical setting. The region, calendar and industrial processes are designed for play. [Factory progression](https://factorio.com/blog/post/fff-284) and [exploration and onboarding](https://www.unrealengine.com/developer-interviews/how-satisfactory-is-combining-crafting-gunplay-and-vehicles-into-one-ambitious-building-simulator?lang=en-US) inform the pacing.

### The cost of distance

Kiln Quarry is the closest feed source, about 90 m from the lander. The short trip should make carrying one batch a practical way to understand the process. A sled conveyor to a local press or a field press returning frames is the first route decision. Cold Cut, Glass Flats and Far Spur hold different strategic inputs, approximately 0.91 km, 1.93 km and 2.53 km away in a straight line. Actual road lengths depend on grade and boulders. Ship frozen feed, silica and ilmenite to the machines that need them, or move processing out to the seams. The launch site lies a further 1.61 km from Landing Bench.

The map and communications system let an operator inspect remote stores. An item can only be processed or delivered at its physical location. Moving it requires a suit, a rover, a linked conveyor or a dispatched carrier. Use the first supply crossings to decide where to place transfers, which links to duplicate and how much of a distant operation to power independently.

### Trading power for range

The expedition's lost survey rigs offer two ways to reduce the cost of distance. Bring back a recorder and its spare generator can run an isolated depot and relay. The accompanying process notes unlock another route through the production chain. A workshop with access to the basalt loom can save locally scarce feedstock. Bonded cladding can replace a return trip to Far Spur with more production at Kiln Quarry.

A 36-minute solar cycle moves the shadow boundary. Choose array headings for the hours when you need peak output. A bank covers a fast load spike. A rock store holds much more energy with a larger conversion loss. A charged pressure reserve at the landing site gives the engineer time to repair power without immediately losing the habitat.

A grid study runs the actual dispatch rules against one captured state. Its side-by-side choices let the engineer test a second press, an empty rock store or production at full load before investing materials. Each estimate uses the same sunlight and terrain horizon across 720 three-second steps. Existing priorities, generation limits, line losses, fuel, thermal state and the rover's driving reserve follow the live model. New equipment assumes short wiring and no additional shadow. The study holds loads steady. It cannot predict incoming cargo, construction, failures, repairs or future recipe switches.

Kestrel doubles as a power source for a new outpost. A parked 44 kWh battery can supply 3.2 kW until only 6 kWh remain. Supplying an isolated miner and charging a bank draws from the same traction energy as acceleration and hill climbing. The inverter delivers 89% of battery energy. Recharging from the station adds 93% of the surplus it receives. These are game tuning values. A staffed supply route needs an enduring source when Kestrel heads home.

Later industrial orders add furnaces, electrolysis and refrigeration. A fuel-cell station consumes two physical gas supplies when ordinary generation and storage fall short. Return the produced water for another electrolysis run. This always costs more electrical energy than it recovers. The closed water cycle draws on [NASA's regenerative fuel cell work](https://ntrs.nasa.gov/citations/20260009403).

An Earth-supplied sealed power lander can deliver 40 kW in the game. Assemble supports, switching gear and radiators, choose a site at least 1 km from habitation and bring the power home over high voltage transmission pylons. The nominal capacity and standoff are inspired by [NASA's surface power concept](https://www.nasa.gov/exploration-systems-development-mission-directorate/fission-surface-power/) and a [lunar deployment study](https://ntrs.nasa.gov/citations/20220004670). The game abstracts the device as a single sealed unit. The engineer operates the external power network and cooling loop.

Iris takes a third route through a moving shadow. The crown follows the Sun and watches seven points across the segmented mirror. Its thermal core charges only from collected light. Saving heat lets the station bridge an intermittent shadow without charging the electric banks first. A single engine caps the combined output. [NASA’s lunar concentrator study](https://ntrs.nasa.gov/citations/20060028456) informed the concept.

### A shared watch

Each arrival adds 490 W of recirculation demand and another share of the same food, water and oxygen. Food production competes with furnaces for power and with electrolysis for water. A linked depot can refill the shared stores, or the engineer can carry supplies in by hand. An outage pauses cultivation. Emergency stores protect the crew while the engineer repairs the station. The final watch requires a harvest and a three-minute stability reserve. Each four seconds without power or provisions costs one second of saved progress.

For each industrial machine, the [process index](RECIPES.md) lists material quantities and the production time for a full batch. Process durations, recoveries, conversion losses, thermal headroom, crew consumption and resource locations are fictional choices for play.

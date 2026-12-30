# Asset register

## Polar terrain and spaceflight

The playable survey remains the original terrain. The distant ranges and orbital
limb include two reprojections of NASA LRO LOLA measurements by David E. Smith
and the Lunar Orbiter Laser Altimeter Team, NASA GSFC. The
[chart register and rebuild instructions](../art/orbit/README.md#south-polar-rings)
identify the exact PDS data product, version and processing. The [packed data register](../assets/orbit/manifest.json) includes licence references, source and derivative hashes and astronomical credits.

### Sky data and attribution

The celestial point list in `scripts/world/celestial.gd` is derived from [Deep Star Maps 2020](https://science.nasa.gov/svs/deep-star-maps-2020/), Ernie Wright (USRA), NASA/Goddard Space Flight Center Scientific Visualization Studio. Bright points are predominantly from Hipparcos-2. The NASA product also uses Tycho-2, Gaia DR2, Yale, UCAC3 and XHIP data. The game includes 512 numerical directions, approximate visual brightnesses and warm/cool values. No source image, constellation illustrations or NASA marks are distributed. See the [NASA media usage guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/) for graphical simulations and non-endorsement.

For the brightest clipped cores, 17 navigation magnitudes come from table I in [NASA TN D-3873](https://ntrs.nasa.gov/citations/19670008826), a U.S. government work released for public use. The other magnitudes are estimates from the linear celestial map and support relative visual brightness. The night lights are original, hand-placed clusters on the existing illustrated Earth. They are approximate and do not depict a measured census or live weather.

The photo mode destination views use original mathematical atmosphere,
terrain and cloud shaders. Earth uses the game's existing illustrated map.
Mars is a simulated study of the transfer destination, separate from recorded
expedition footage. The scattering colours follow the
[NASA guide to Martian sunsets](https://science.nasa.gov/solar-system/planets/mars/what-does-a-sunrise-sunset-look-like-on-mars/).

## South Pole 2.2

| Equipment | Source |
|---|---|
| Oxygen station | The [valve and instrument model](../scripts/frontier/industry/ice_tap.gd) includes a suit hose and a dial that follows the actual tank. |
| Process equipment | The [heat exchanger](../scripts/frontier/industry/recuperator.gd) uses the project's material and geometry library. |
| Field supplies | [Rescue cases](../scripts/frontier/geo/relief_case.gd) hold finite stores. [Morrow and Sable](../scripts/frontier/geo/specimen.gd) use distinct field instruments and distance models. |
| Pack and help | [Blender assemblies](../art/ui/components.py) supply item art for the backpack and the [new field manual diagrams](../scripts/frontier/ui/manual/systems.gd). |

The [gallery](../assets/audio/radio/survey_gallery.ogg) and [alloy](../assets/audio/radio/survey_alloy.ogg) handovers continue the original Survey operator recording in OpenAI Sound. Each new line has a matching [transcript](../scripts/audio/watch_channel.gd). Both are dry voice takes with a radio filter, shortened pauses and level matching, encoded as mono 44.1 kHz Vorbis.

## South Pole 2.1

The original five Survey calls in `assets/audio/radio/survey_*.ogg` use original scripts and synthetic speech created with OpenAI Sound. The takes were filtered for the radio and levelled before conversion to Ogg Vorbis. [Watch channel](../scripts/audio/watch_channel.gd) contains the matching subtitles. The order diagrams reuse the project’s equipment plates, design contact sheet and material illustrations.

## Expansion 2.0

| Family | Original source and runtime |
|---|---|
| Flight prints | Three [orbital service prints](../scripts/frontier/hab/editions.gd) show Harrier, twin towers and formation flying. Their artwork appears on the [trial sheet](../scripts/frontier/ui/programme_view.gd) and the cabin wall. |
| Survey prints | Six original [ink illustrations](../scripts/frontier/hab/editions.gd) use the same separation paths for room proofs and physical wall meshes. The polar chart has one tick for each of the 80 records. |
| Terrain tools | Live [dig, fill and sloping tunnel wireframes](../scripts/frontier/play/brush_trace.gd), derived from the terrain sampler. The engineering display shows the cut direction and grade in world space. |
| Controls and settings | [Binding diagrams](../scripts/ui/binding_plate.gd) and [readouts](../scripts/ui/settings_gauges.gd) drawn from live input assignments, pending preferences and actual screen dimensions. |
| Nadir arrival | The original [pod](../art/nadir/build.py) with [four exhaust fields, valve lights and soil trajectories](../scripts/frontier/play/arrival.gd). Shares the launch plume shaders and impact solver. No stock sequence or atmospheric smoke. |
| Pressurised access | [Ramp profile](../scripts/frontier/hab/approach.gd) used for the walked surface, approach safety and the [fitted hardware](../scripts/frontier/hab/view.gd). Repairs reshape the existing colliders and light strips. |
| Programme | [Objective diagrams](../scripts/frontier/ui/objective_plates.gd) use [Harrier and Halcyon elevations](../assets/identity/programme_flight.png) rendered from the assembled in-game models. To rebake, point `LF_FRAMES` at an empty directory, run `tools/lf --rendering-method gl_compatibility --windowed --resolution 960x540 --disable-render-loop --single-threaded-scene --fixed-fps 60 -s tests/frontier/objective_prints.gd -- --keep-window --quality=low`, copy the resulting sheet to `assets/identity` and reimport with mipmaps enabled. |
| Survey relay | The [connection sheet](../scripts/frontier/ui/relay_sheet.gd) uses the mast and store construction plates. The [camera instrument](../scripts/frontier/ui/relay_scope.gd) projects the working radius, powered depots and current receipt in the camera’s heading. |
| Field trip | [Packing sheets](../scripts/frontier/ui/trip_sheet.gd) compose equipment views from the construction prints and specimen illustrations. Figures use current pack contents, mass and reserved space. |
| Harrier service elevation | [Vector drawing and fluid strips](../assets/tanker/harrier_plate.svg) with [live levels and indicator lamps](../scripts/frontier/ui/harrier_plate.gd). The [plate proof](../tests/frontier/harrier_plate.gd) checks 24 continuous units and eight indicator bands per vessel. |
| Harrier downlink | [Flight instruments](../scripts/frontier/port/downlink.gd), [gallery screen](../scripts/frontier/port/flight_scope.gd), [orbital optics](../scripts/frontier/port/orbital_camera.gd) and the [supply carrier stencil](../assets/tanker/freight.svg) on the existing flight models. |
| Field suit at low service lines | The [shadow and survey rig](../scripts/crew/field_body.gd) uses the existing full suit with [articulated boots and knees](../scripts/crew/field_lower.gd). The visor keeps the first-person limbs. |
| Low tyre contact | [Shared radial mesh](../scripts/frontier/play/tyre_contacts.gd) on the six existing suspension contacts. Allocated on demand on Low. |
| Hearth greeting | [Inez’s original mono stem](../art/audio/radio/inez_ramp.flac) has a 2.16 s [cabin edit](../assets/audio/radio/inez_aboard.ogg). [The radio batch](../art/audio/radio/prepare.py) renders both versions from one recording. |
| Construction sections | [Two original operator poses](../assets/identity/field_operator.svg) for cut profiles and support heights. GDScript draws the sectional geometry from the current tool. |
| Expedition setup | [Flight wordmark](../assets/identity/expedition.svg), two High inspection photographs, and a north-up relief chart generated from the game terrain. [Rebuild instructions](../art/ui/README.md) |
| Research notebook | [Apogee type source](../art/identity/apogee.py), [specimen views](../art/ui/README.md) and 49 paired [workshop drawings](../scripts/frontier/ui/studies.gd). |
| Component index | [Blender assemblies](../art/ui/components.py) and [photographed material cells](../scripts/frontier/ui/swatches.gd) for cargo, work orders and ingredient selection. |
| Design index | [In-engine turntable](../tests/frontier/design_prints.gd) and [catalogue lookup](../scripts/frontier/ui/prints.gd) for the construction wheel and workbench. |
| Field instruments | [100 original vector pictograms](../assets/identity/marks.svg) with [common symbol keys](../scripts/frontier/ui/marks.gd) and [eight rendered mineral samples](../assets/identity/hand_samples.png) from [the editable study](../art/lithology/hand_samples.blend). |
| Outrider R2 | [Rebuild in Blender](../art/rover/outrider.py) with two detail levels and [independent suspension and yaw](../scripts/frontier/play/carrier.gd). The 5,866 and 24,106 triangle totals exclude the wheels shared with Kestrel. |
| G12 gallery borer | [Blender files and rebuild instructions](../art/borer/README.md) and [animated machine](../scripts/frontier/industry/borer.gd). Twin screws, carriage, discharge hatch, temperature dials and light strips respond to the actual cutting cycle. |
| Exposures and survey equipment | [Ten Blender models](../art/lithology/README.md) with layered ice, glassy silica, crystals, inclusions, recorders and survey instruments. [Mesh counts](../assets/lithology/manifest.json) total 16,462 triangles on Low and 37,832 on High across the kit. |
| Mole roadheader | [Original Blender assembly and rebuild instructions](../art/mole/README.md) and [runtime articulation](../scripts/frontier/dig/machine.gd). Moving track links, pick drum, hydraulic arm, feeder, cable drum and tool lights. Compare the same pass in [Mole view](../tests/frontier/mole_view.gd) at arrival and with `--phase=0.174`. |
| Survey galleries | [20 landmark profiles, 28 generated fractures and 57 side passages](../art/caverns/README.md) with editable rock spires, mineral clusters and instruments |
| Rook polar massif | [Relief, field detail and catalogue](../art/frontier_geo/README.md) for the 16 km square region |
| Hearth modular works | [Blender kit](../art/frontier_hab/README.md) with 25 parts, 81,046 triangles and reusable material maps |
| Furnished living module | [Workbench, analysis bench, survey desk, clinic and galley](../art/interiors/README.md) with shared finishes and separate Low meshes |
| Two-stop pressure lift | [Car, landing controls, travel indicators and build procedure](../art/lift/README.md) with moving shutters and an interlocked deck |
| H01 pressure station | [Liner, regulator, test gauge, gas valve and cantilever mount](../art/seal_test/README.md) with two levels of detail and a live pressure display |
| Nadir, Switchback and Skipjack | [Capsule, rolling stock, cargo hopper and supply case](../art/nadir/README.md) |
| Engineer’s cabin outfit | [Blender day shift rig](../art/daywear/README.md) with hands, boots and full body for indoor shadows |
| Connected freight | [Platform, gantry and signal source](../art/frontier_transit/README.md) and [freight controls](../scripts/frontier/transit/README.md) |
| Construction projector | [Godot shader](../shaders/field_projection.gdshader) applied to the production meshes |
| Thumper B18 | [Editable Blender model, build and replay](../art/sampler/README.md) for the tethered percussion sampler and articulated glove |
| Mineral outcrops | [Mineral finishes](../shaders/frontier_outcrop.gdshader), [fractured clusters](../scripts/frontier/geo/outcrops.gd) and [instrument cases](../scripts/frontier/geo/specimen.gd) |
| Control room | [Watch desk, glazing and working instruments](../art/control/README.md) with [live air and grid readings](../scripts/frontier/hab/watch.gd) |

### Rebuild the field catalogue

Use `LF_SAMPLES=36 blender -b --factory-startup --threads 2 --python-exit-code 1 -P art/ui/components.py` for the 4096 × 4096 component sheet. Each of the 249 drawings has its own 256 × 256 cell. The design sheet uses the actual colony models. Run `tests/frontier/design_prints.gd` with the graphical Compatibility renderer, the Low preset, a disposable profile and an empty `LF_FRAMES` directory. Check the sheet against the catalogue before replacing the imported artwork. The atlas checks also catch missing and empty cells.

## Original asset families

All game-specific art is created for Lunar Frontier. The Blender convention is metres, +Z up, +Y forward. In Godot these are +Y up, −Z forward. The attachment origin is at ground level unless noted. Keep the editable source separate from its export, retain useful mechanical pivots and record geometry, UVs, materials, texture sizes, LODs and generation steps with each family.

| Family | Role | State |
|---|---|---|
| Shearwater 07 | Cargo lander, crane, pressurised entry | High stills and in-game arrival reviewed |
| W06 payload scales | Three physical readouts bolted to the cargo deck | [Art source](../art/weighbridge/README.md) · [Transfer and geometry checks](../tests/weighbridge/README.md) |
| Kestrel S6 | Crewed six-wheel exploration vehicle | Cockpit and chase driving verified in the Cold Cut campaign |
| Habitat | Sleeping and work module, modular airlock | Walkable pressure string with animated occupants |
| Field engineer | EVA gloves and Echo S14 | Survey, construction and tool handling in first person |
| Traverse | EVA and off-watch crew | Airlock, desk and laboratory rotations |
| Polar region | Terrain, rock formations, regolith and sky | High camera views reviewed |

### Rook Highlands · first terrain pass

[Generation and review instructions](../art/terrain/README.md) · [surface measurements](../art/terrain/relief.json)

| Asset | Contents | Source |
|---|---|---|
| polar_0–3 | 37,761,025 height samples at 1 m spacing, adaptive 24/32/64 subdivision patches | region.py |
| fines, ejecta | Two 2048 × 2048 RGB surface masks | surfaces.py |
| breccia | 2048 × 2048 linear RGBA, broken rock faces at two scales with signed normal, albedo and cavity data | [Original fracture synthesis](../art/terrain/breccia.py) |
| home | 2048 × 1024 RGB Earth map, approximate coastlines and clouds | surfaces.py |
| clasts | Twelve 20,480-triangle source rocks and 5,120/1,280/320/80 triangle variants with UVs | [Blender generator](../art/terrain/outcrops.py) and [geometry counts](../art/terrain/outcrops.json) |

### Sound originals

* **Rook Highlands** · 88 s, stereo 48 kHz. Original title score made with Sound for this project, with felt piano, glass, strings and muted brass. The lossless FLAC master and [mix script](../art/audio/prepare.sh) produce the in-game Vorbis version. The title track fades as the field loads.

### Landing vehicles

| Model | Geometry and finishing | Source and operation |
|---|---|---|
| LD-07 Shearwater | 368,740 triangles with explicit tangents. Double sliding hatch, cable, two canisters and an articulated jib. Original 4096 × 2048 safety graphics, quilted foil, panel normals and 1536 × 1024 flight instrumentation. | [Production guide](../art/lander/README.md) · [rig and materials](../assets/lander/manifest.json) |
| Kestrel S6 | 462,940 instanced triangles across 52 parts. Revision 5 has a second UV set on the pressure glazing, ceramic seals, hot-side and interior coatings, protected identification plates and new service labels. Six spring-web wheels, independent suspension and steering pivots, instrument panels, folding hatch and external stowage. | [Production guide](../art/rover/README.md) · [measurement report](../assets/rover/manifest.json) |

Both use automatic engine mesh LODs and separate shadow meshes. The source masters are full geometry. Godot references the individual textures extracted at import. The separate rover texture working directory remains linked to the editable Blender source and is excluded from the game.

### Hearth and Seam

* The H01 and L01 interior signs use the [original lettering](../art/habitat/fabricate.py) at a larger stroke width on a [mipmapped plate](../assets/habitat/waymarks.svg). Rebuild it with `python3 art/habitat/waymarks.py`.

* H01 habitat has 573,477 triangles, six jack pivots and an outfitted, lit work and living space. L01 airlock has 218,308 triangles, an open ramp, independent door and operating dials. Four 1024² ceramic, alloy, foil and fabric normal/roughness pairs accompany each model. Full-detail sources, generated mesh LODs and shadow meshes. [Workshop](../art/habitat/README.md) · [H01](../assets/habitat/habitat.json) · [L01](../assets/habitat/airlock.json).

### Instruments, type and recordings

* [Meridian and Transit](../art/identity/README.md) are original typefaces drawn in code and exported as regular TTFs. The vector [mission badge](../assets/identity/patch.svg) repeats the two-part wing on the ship and its cargo.
* The 2560 × 1440 [Hearth](../assets/identity/title-hearth.webp) and [Harrier](../assets/identity/title-harrier.webp) title photographs are original Godot High captures. Both use the same player-built campaign. [Staging and reproduction](../art/identity/README.md) explain the parked rover, camera and sun positions. Save metadata, menu items, shadow and motion are drawn live.
* Twelve additional original Sound takes are preserved as lossless FLACs. The [edit script](../art/audio/prepare.sh) produces four stereo 48 kHz beds (suit, cabin, hubs and plant) and sixteen mono effects including boots on two surfaces, regulator, winch, latches, switches and a ranging pulse. The [seam tool](../art/audio/seam.py) overlaps 800 ms of head and tail at constant power for each looping bed. The exterior uses suit and radio pickup rather than general air ambience.

### Power, process plant and transport

| Family | Measurements and mechanisms | Sources |
|---|---|---|
| Field utilities | Sundial, Reserve, Relay and Harbor at 43,074 / 44,758 / 37,868 / 80,852 triangles. Hinged leaves, charge bars, nested mast and dual through-gates. 1024² coatings, 2048² detail maps and 1024 × 2048 signs. | [Blender pipeline](../art/works/README.md) · [rig and textures](../assets/works/manifest.json) |
| Mineral line | M01 miner and P01 press at 100,418 and 98,392 triangles. Rotating cutters, piston travel, glowing die, load indicator and mineral kits. 1024² packed surface maps. Rail modules use 5,692 / 264 triangles and shuttles 16,064 / 472, with full geometry near the player. | [Workshop and measured gauge](../art/industry/README.md) · [miner](../assets/industry/digger.json) · [press](../assets/industry/press.json) · [sled](../assets/industry/sled.json) |
| Volatile line | P05 purifier, P06 electrolyser and P07 accumulator at 67,754 / 67,744 / 109,224 triangles with 1024² and 2048² maps. Rotating drum, sliding pump, level segments and ten active louvers. Six cargo types across the two lines with distinct far meshes. | [Blender pipeline](../art/volatiles/README.md) · [measurements](../assets/volatiles/manifest.json) |
| Tern H8 | Eight steering and suspension stations, deployable jacks, three translating tables, nine cargo slots, optical head and powered cable reel. 340,012 unique triangles, 594,876 with instancing. Seven surface maps preserved in the Blender texture directory. | [Blender source and control contract](../art/hauler/README.md) · [measurements](../assets/hauler/manifest.json) |

Industrial models retain full source geometry and Godot mesh LODs. Low and distant views use the same sockets and cargo gauge. Power leads are indexed surfaces extruded along the measured relief to the actual connectors, including ferrules, collars and insulating rings. Chassis, connectors, rails, loads and support members originate in the Blender masters.

### Living quarters and laboratory

[Rebuild the pressure extensions](../art/settlement/README.md) from the original Blender masters. C02 uses 534,764 runtime triangles and W03 uses 546,760. Each has eight 1024 × 1024 maps, separately switched arrival props, original instrument lettering, four primary cabin lights and eight task lights. Their Blender registration drawings provide seal motion, workstation markers and furniture collision in metres. Runtime light energy and specular response are set for the game camera.

The first-person inspection enters from the H01 ramp. It verifies both collars, the C02 mess and berths, the W03 plant rack, circuit bench and navigation displays. Moonlight visibility, powered task lighting, emergency power and the arrival groups are controlled by the expedition. The crew animation review is separate.

### Finish machining and the build book

The [metals masters and verifier](../art/metals/README.md) cover F01, A02, J01 and six payloads with paired near and distant variants. GLB manifests sit alongside each export. The furnace weighs in with a moving charge bell and a ring rotor. A02 has independent feed, tool and optical stages. J01 shares angular position with its load and preserves that position through an interruption.

Build book photographs in `assets/plates` come from a separate transparent Godot camera aimed at the actual rigs. See [the plate rig](../tools/plates.gd). The in-world preview copies posed geometry into a temporary tree with a depth-aware projector material. The installed structure uses its original surfaces.

### Interchangeable loads

[Freight masters and checks](../art/cargo/README.md) cover six physical packaging styles with two LODs each. The near variants range from 5,036 to 7,680 triangles. The distant variants range from 288 to 548. Product codes and coloured strips on both sides distinguish items in the same handling class. Kestrel displays the heaviest cargo class on its deck. Its mass and inventory readouts include the whole hold.

### Region map

The [region shader](../shaders/region_chart.gdshader) reads the same one metre elevation data as collision. Relief lighting, contours, steep banks and current sunlight use this field. The chart overlays active circuits, conveyor paths, the rover position and the player's own driven tracks at run time. The tool wheels use custom vector symbols.

### Auxiliary power

[Power masters and rebuild](../art/power/README.md) and the [GLB manifest](../assets/power/manifest.json) document P08 Tide, T12 Needle and F40 Umbra. The three vessels on Tide have 24 addressable bars. Umbra's front and rear leaves fold to different angles. Every lander owns its own heat material. The armoured trunk drops from the high porcelain connectors to the surface, then follows local terrain. The field catalogue uses [Godot rig photographs](../tools/plates.gd).


### P09 and A04

Original Blender sources and measured clearances are in [the freight kit](../art/freight/README.md). The [two-stage cryoplant](../assets/freight/cold.json) has 134,215 triangles and the [road exchange](../assets/freight/dispatch.json) has 104,524. Both use original tiled 1024² normal and packed surface maps. The road has an open collision corridor. The crane, hoist cables, jaws, cold turbines, status lights and product necks have separate runtime transforms. The 832 × 576 field plates come from the Godot assemblies rendered at double resolution and reduced once with a Lanczos filter.


### Traverse suit and Echo S14

* [Traverse](../art/crew/README.md) combines three head sculpts, the helmet, pressure layers and three colour-coded interior uniforms. The [asset register](../assets/crew/manifest.json) counts 353,908 triangles across all options, 60 bones and eleven clips. Only the equipped layers and the assigned head are visible for each person. An additive pose on the authored animation tracks a visitor, a console or a wrist instrument.
* The [field engineer](../art/hands/README.md) carries an articulated analogue reader. Its thumb key, spindle, needle, bearings, gloves and suit cuffs share a [47-bone rig](../assets/hands/manifest.json) with fourteen actions and 101,596 triangles across all layers. The folded harness and knee guards replace the instrument in the driver's seat. A dedicated [vehicle controller](../scripts/crew/driver_hands.gd) turns both wrists and the original S6 yoke about the same axis. Both thumbs can operate independently throughout that motion. The game blends between stationary, walking, running, flight, impact and tool actions and keeps the left dial clear of the suit meters. Contact with the world is determined by the engineer's body and the aimed tool.


### Engineering channel

[Twenty-one original crew calls](../art/audio/radio/README.md) recorded with Sound's synthetic voices for these fictional specialists. The edited sources are lossless 48 kHz mono. In-game files use 48 kHz mono Vorbis with looping disabled. The crew, score, effects and machinery levels can be changed independently.


### Departure Terrace and freight clearances

| Asset and source | Triangles | Runtime details |
|---|---:|---|
| [L01 launch apron](../art/launchpad/README.md) | 294,368 | [Deck sockets](../assets/launchpad/launch.json), 26 × 26 m, paired cryogenic booms and an articulated lift |
| [G01 observation gallery](../art/launchpad/README.md) | 213,051 | [Access and sightlines](../assets/launchpad/gallery.json), two pressure doors and an optical sight |
| [Harrier 01](../art/tanker/README.md) | 238,356 | [Seven assembly groups](../assets/tanker/tanker.json), 49 named parts, six vanes and two eight-band gauges |
| [Halcyon](../art/tanker/README.md) | 413,802 | [Capture gear and views](../assets/tanker/halcyon.json), four latch drives, a window, boom camera and alignment sight |
| [S13 crossing](../art/overpass/README.md) | 217,222 | [Approaches and span](../assets/overpass/overpass.json), 48 m between ports and 49.282 m of rail |

The linked manifests record the dimensions, mesh and texture details for each Blender master. Harrier, Halcyon and the site pieces export separately. The runtime addresses the same named sockets used in the geometric checks.


### Working hauler

The in-game [Tern rig](../scripts/vehicles/tern.gd) uses the Blender wheel, bay and jack transforms. Physical product meshes replace the inspection loads. The A04 spreader, twin cables, latches, input sled and sliding bay all follow the same simulation time. Near the depot the parked vehicle keeps its heading on both legs. The operator can walk up to its hull and inspect a schedule.


### Meridian optical utility

[Editable receiver and relay](../art/meridian/README.md) include the ground unit’s two motor assemblies, six collector pairs, articulated head, instrument lamps, rear heat exchangers and the orbiting transmitter. The [ground manifest](../assets/meridian/receiver.json) counts 110,204 triangles. The [transmitter](../assets/meridian/relay.json) uses 34,244. The telescope has its own camera world centred on the spacecraft. Wings track the local Sun, while the viewing direction, slant range and optical link use the same orbital state as the power solver. The viewer renders only on the receiving station’s open instrument page.

### Harbor crane

[Harbor assembly](../art/harbor/README.md) adds 35,272 triangles in the [handler model](../assets/harbor/handler.json), a lifting head with a rail for each axis, an extending drawer and a twelve-piece shutter. Only assigned depots convert the front shelf. Cargo, lamps and shutters sample the live transfer phase, including restored and interrupted cycles.


### Construction and grade

The [contact survey](../art/footings/README.md) reads the original glTF support faces from 26 installations. Its 36 reusable profiles cover 122 load-bearing points. Godot adds one opaque surface per installation for soil under the pads, compressed edges, fragments and side slopes. The regolith material samples the same terrain maps and sunlight as the surrounding ground. Close detail extends 24, 37, 52 or 68 m according to quality. Mechanical collisions and solar occlusion use the graded regional data.


### Surface to orbit

* [Rook Highlands orbital survey](../art/orbit/README.md) covers the landing region in four generated elevation and detail maps. The largest spans 2,359 km at 768 m spacing, with two finer maps and the live settlement relief resolving the launch site. The curved mesh ranges from 168 × 96 to 640 × 323 sectors and rings. Each chart is original to this project.
* [Ship exhaust and apron ejecta](../art/plume/README.md) use local coordinates from the flight masters. The jets follow actual valves and engine commands. Surface ejecta fall under lunar gravity. The four steering jets and the orbital main engines use a separate vacuum effect.
* `tools/check.sh orbit/rig plume/rig visual/flight_deck` checked 880 orbital, 12,463 exhaust and 1,022 deck assertions. Reviewed Godot shots of the limb, close approach, berthing alignment, engine bells, departure, and apron at ignition and liftoff. The test scenes position the vehicles directly. The campaign flight needs a separate acceptance run.


### Driver displays and relief

* [Kestrel optics](../art/instruments/README.md) add a rear camera, mirrored display, hitch guides and driven cockpit gauges to the original Blender pressure shell. The reverse camera excludes its own monitor layer. Test both the mounted display and visor inset.
* Run `python3 art/terrain/traverse.py` after generating the relief. Six compact distance charts in `assets/terrain/traverse.lfh` guide the topographic search. Near obstacles and grading use the live ground. This build step requires Python 3 and NumPy.


### Early polar survey hardware

The [archive fleet](../art/relics/README.md) and [Helios](../art/field_generator/README.md) share a split-wing survey emblem, warm ceramic coating and insulated copper foil. All four Blender masters have authored distance models. The main GLBs use embedded material maps. The survey stencils reach 2,048 px and the Helios cabinet sheet is 1,536 px. The individual manifests below give per-map resolutions, measured envelopes and contact geometry.

| Machine and manifest | Near triangles | Distance triangles | Moving or illuminated elements |
| --- | ---: | ---: | --- |
| [H03 Snipe](../assets/relics/hopper.json) | 67,142 | 1,568 | Indicator, keyed hatch and archive tray |
| [C08 Plover](../assets/relics/crawler.json) | 81,914 | 1,476 | Indicator, keyed hatch and archive tray |
| [R12 Kite](../assets/relics/array.json) | 86,632 | 3,692 | Two steerable heads and a separate archive trolley |
| [R04 Helios](../assets/field_generator/helios.json) | 67,470 | 2,192 | Status beacon, isolation light and seven output segments |


The cabin recordings now include six more working exchanges. [Radio sources](../art/audio/radio/README.md) hold 27 original, subtitled English lines as lossless FLAC. The game reads prepared Ogg Vorbis files from the radio bus. The survey actors use an authored approach point and an interaction socket measured in the Blender scene. The R04 footings and operator position come from the same geometry used in its build preview.

### First departure dedication

[Editable source and rebuild](../art/commissions/README.md) for G01. Machined bronze edge, illuminated inset lettering, and three keyed enamel insignia for the crew. [Runtime survey](../assets/commissions/plate.json) lists 9,214 triangles across four independent meshes. The gallery fixture checks the approach and the existing ramp. The flight sequence still needs to install the plate on departure.


### C16 Iris

The [collector master and rebuild](../art/iris/README.md) include the tracking assembly, counterweights, linear lift, capture collar and service panel. The [clearances and socket survey](../assets/iris/iris.json) describe a 133,500-triangle near model and a 6,252-triangle distance model. The power and heat bars follow separate simulation values. The collar follows the optical head at both detail levels, including a telephoto view from a neighbouring ridge.


## Working flight site

The [L01 ramp and inspection platform](../art/launchpad/README.md) and [G01 gallery](../art/launchpad) use their original export manifests for contact geometry. Rebuild their field-kit plates with `tools/plates.gd`. The gallery optical axis turns to the actual built apron. The inspection stand is a separate delivery position. [L01 and G01 in play](../captures/expedition/observatory).


[Port 01](../art/coupler/README.md) couples Harrier to Halcyon. Two sets of telescoping sleeves, keyed stops and odometer wheels follow actual receipts. The editable rig is in [port.blend](../art/coupler/port.blend). The four cameras are measured transforms on the hardware.


## Final loading operation and soundtrack

[The last consignment](../tests/flight_loading/README.md) uses the physical apron, spacecraft, transfer case and Tern. Camera and gripper poses are derived from these original Godot and Blender assets. [Low and High frames](../captures/expedition/loading) are from the flight rig.

[One More Crossing](../assets/audio/music/crossing.ogg) is an original 106 s recording for the launch and departure. Three 48 kHz stereo Sound generations are preserved in `art/audio` as lossless masters. The other two, `feedline.flac` and `engines.flac`, yield six equipment signals including filtered thrust-frame vibration. [Flight audio](../art/audio/flight.sh) rebuilds the seven Vorbis files through the regular prepare script. No third-party audio samples. Separate music, radio, vehicles and machinery buses.


## Freight wayfinding

[Road guide stakes](../art/guides/README.md) are original Blender assemblies with paired reflectors and a compression shoe. A signed route places them at safe positions along its surveyed bends and grades. The [service rig](../tests/guides/README.md) also calibrates forward and reverse lamps against the H8 housings.


## Walking and driving on regolith

[Contact profiles and buffers](../tests/soil/README.md) are generated by this project's Godot shaders. The engineer's ten rows follow the two original boot tools. The Kestrel wheel stamps 32 cleats per turn and Tern stamps 30. At speed the rolling volume throws individual grains with a short exposure streak. No textures for prints, footage or dust were imported. See the [first steps](../captures/expedition/soil/high-001_boots.jpg) and [Kestrel after leaving the shadow](../captures/expedition/soil/high-007_treads.jpg).

## Yard lighting

See the [original Blender fittings and light placement](../art/luminaires/README.md). Cove lights the pressure collars, Crown marks a relay and Deck lights the industrial aprons. The emissive lenses and downlights follow equipment power. Lighting consumes part of each building's existing operating draw. There is no separate supply circuit. Active pools are limited to 4, 7, 12 or 16 lamps by preset. The nearest one or two cast local shadows on High and Ultra. See the [main airlock](../captures/expedition/lightworks/high-002_lock.jpg) and the [crew windows](../captures/expedition/lightworks/high-004_passage.jpg).

## Polar sunlight

The terrain quadtree supplies the blocking ridges for both the sky lighting and the animated ground. The distant relief approximation overlaps the engine's outer directional shadow cascade. The original soil and ejecta shaders use [Godot’s spatial light function](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html#light-built-ins) to attenuate direct solar illumination independently of local work lights. A shared rough diffuse and GGX response retains the sparkle of exposed minerals. That keeps the near surface responsive to Earthlight and work lamps. Low and Medium keep the first split within 14.08 m and 16.625 m respectively. The terrain moves down only during shadow casting. The amount scales with the width of each orthographic projection and the directional atlas resolution. Ultra retains the 0.53° solar diameter with a 4096 m caster depth. Its [Forward+ soft shadow search](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_rd/shaders/forward_clustered/scene_forward_clustered.glsl#L2223-L2238) uses half width to approximate the solar radius. The [Godot culling implementation](https://github.com/godotengine/godot/blob/4.8/servers/rendering/renderer_scene_cull.cpp#L2153-L2170) and the in-engine meter sweep in the QA ledger informed that choice.


### Traverse EVA 07

[Pressure boots and waist](../art/boots/README.md) have a packed [editable Blender scene](../art/boots/boots.blend) and [runtime manifest](../assets/hands/boots.json). The eleven-joint skin uses 61,254 triangles and reuses nine of Echo's source maps. The tread, knee guards, ribbed joint covers, tool clips and belt follow the actual character controller. Two sole-shaped contact patches recede as the soles lift. No new collider or duplicate footprint source.


[Engineer in the field](../scripts/crew/field_body.gd) uses the original [Traverse rig](../assets/crew/traverse.glb). It copies the eleven joints of the first-person boots and the matching arm and hand joints from Echo. The helmet follows the look angle. A dedicated caster layer keeps that shell out of the helmet lamp. Looking through the survey mast reveals the engineer at the location of the player, with the Inspect action and a pair of fitted boot soles.


### Kestrel route display

The passenger display uses the live region chart and nearby obstacle bounds. Forward motion puts the current heading at the top. A separate camera supplies the reversing feed. Cab displays render into independent instrument surfaces. The chart uses widths of 416, 512, 640 and 768 pixels across the four presets and suspends redraws when hidden. The payload bar uses the same 935 kg warning and 1,100 kg limit as the physical scales.


### Power leads

The [editable cable fittings](../art/cables/README.md) have their own Blender file, generator, export, port pivots and in-engine checks. The five pieces make up both the small connectors and the high-voltage saddles. The cable jacket follows the port swivel and the clearance-aware span. Rebuild with the commands in the linked asset sheet.


### Portable cargo

The [inventory sheet](../assets/identity/cargo.png) shows the same cases used on the freight line. Eighteen models share a 5 × 4 atlas. Rebuild with `blender -b --factory-startup --threads 2 --python-exit-code 1 -P art/cargo/inventory.py`. The [Blender generator](../art/cargo/inventory.py) imports the authored GLBs, fits their projected bounds into the cells and renders the cases with transparent backgrounds. The scanner wheel and terrain contour are drawn by the game from the selected material, camera and sampled elevations.

## Gameplay films

The [capture and edit guide](FOOTAGE.md) lists the Godot takes and source of each shot. The two additional trailer stems live under `art/marketing`. Both are original Sound generations commissioned for Lunar Frontier and preserved as lossless 16-bit stereo FLAC at 48 kHz. The shipped game excludes this folder.

| Source | Duration | Use |
|---|---:|---|
| [Ignition](../art/marketing/ignition.flac) | 36.8 s | 150 BPM industrial rock and brass. A break in bar 14 leads to launch and a final title hit. |
| [Impacts](../art/marketing/impacts.flac) | 15.0 s | Steel closure, pass, rising intake and rocket exhaust, cut individually for the trailer. |

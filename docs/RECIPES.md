# Field book · production index

The 120 processes below make 107 different products. Each row represents one batch at rated power and ordinary tool speed. Upgrades change the cycle time. These figures describe a fictional industrial economy.

Run `tools/lf --headless -s tools/formulary.gd` after changing the process definitions. The index includes later stages under development.

## Recovered methods

Three optional recipes require a survey recorder as well as the listed phase. Visit H03 Snipe near Cold Cut for the cold trap wash, R12 Kite near Switchback Pass for the basalt loom or C08 Plover near Far Spur for bonded cladding. The workshop lets you compare total inputs before placing an order.

## Surface miner

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 1 | Kiln Quarry | 1 × Quarry feed | 9 |
| 2 | Cold Cut | 1 × Frozen feed | 14 |
| 3 | Switchback Pass | 1 × Basalt rubble | 17 |
| 3 | Glass Flats | 1 × Silica sand | 19 |
| 3 | Far Spur | 1 × Ilmenite | 22 |

## Sintering press

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 1 | 2 × Quarry feed | 1 × Build frames | 18 |
| 1 | 1 × Quarry feed | 6 × Sintered tiles | 10 |
| 1 | 1 × Quarry feed | 4 × Fired ceramic | 13 |
| 1 | 2 × Fired ceramic | 3 × Ground anchors | 12 |
| 2 | 1 × Fired ceramic | 5 × Porous filters | 8 |
| 2 | 4 × Sintered tiles, 1 × Ground anchors | 1 × Foundation pack | 18 |
| 2 | 1 × Steel billets | 3 × Pressed plate | 11 |
| 2 | 1 × Steel billets | 6 × Drawn tube | 12 |
| 2 | 1 × Aluminium bars | 5 × Barrier foil | 11 |
| 2 | 1 × Aluminium bars | 4 × Aluminium wire | 10 |
| 2 | 2 × Aluminium wire | 2 × Woven mesh | 10 |
| 2 | 2 × Aluminium wire | 1 × Stranded cable | 8 |
| 2 | 1 × Pressed plate | 4 × Fastener set | 8 |
| 2 | 1 × Aluminium bars | 2 × Cooling fins | 11 |
| 2 | 1 × Sealant resin, 1 × Woven mesh | 5 × Pressure seals | 9 |
| 3 | 1 × Basalt fibre, 2 × Barrier foil | 2 × Thermal cloth | 10 |
| 3 | 1 × Thermal cloth, 2 × Barrier foil | 1 × Insulation jacket | 14 |
| 3 | 2 × Woven mesh, 2 × Thermal cloth | 1 × Impact blanket | 12 |
| 3 | 1 × Porous filters, 1 × Woven mesh, 1 × Sealant resin | 3 × Separation membrane | 12 |
| 4 | 1 × Titanium billets | 2 × Titanium cladding | 14 |
| 4 | 1 × Titanium cladding | 1 × Metal bellows | 17 |
| 3 | 2 × Basalt rubble, 1 × Basalt fibre | 1 × Build frames · Fibre-reinforced frame | 20 |
| 4 | 1 × Titanium billets, 1 × Aluminium bars | 5 × Pressed plate · Rolled alloy plate | 12 |
| 4 | 1 × Titanium billets, 1 × Aluminium bars | 4 × Titanium cladding · Bonded cladding | 24 |

## Vacuum furnace

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 2 | 2 × Quarry feed | 2 × Iron blooms, 1 × Aluminium bars · Mixed metal recovery | 20 |
| 2 | 1 × Quarry feed | 1 × Iron blooms | 15 |
| 2 | 1 × Quarry feed | 1 × Aluminium bars | 17 |
| 2 | 2 × Iron blooms, 1 × Carbon concentrate | 2 × Steel billets | 19 |
| 3 | 1 × Basalt rubble | 8 × Basalt fibre | 22 |
| 3 | 1 × Silica sand | 4 × Fused glass | 21 |
| 3 | 1 × Silica sand, 2 × Carbon concentrate | 2 × Silicon ingot | 27 |
| 3 | 1 × Ilmenite, 1 × Hydrogen | 2 × Titanium billets, 1 × Iron blooms · Hydrogen reduction | 32 |
| 4 | 1 × Ilmenite | 1 × Titanium billets · Vacuum reduction | 47 |
| 3 | 1 × Ilmenite | 3 × Iron blooms · Ilmenite separation | 19 |
| 4 | 1 × Fused glass | 3 × Lens blanks | 20 |
| 3 | 1 × Basalt rubble, 1 × Quarry feed | 8 × Fired ceramic · Basalt ceramic | 16 |

## Ice purifier

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 2 | 1 × Frozen feed | 2 × Water | 26 |
| 2 | 1 × Frozen feed | 2 × Water, 1 × Brine · Deep fraction wash | 31 |
| 2 | 1 × Frozen feed | 2 × Carbon concentrate · Trapped volatiles | 16 |
| 2 | 1 × Brine | 4 × Mineral salts | 14 |
| 2 | 2 × Carbon concentrate, 1 × Water | 4 × Sealant resin | 23 |
| 2 | 1 × Water, 1 × Porous filters | 3 × Sterile water | 14 |
| 3 | 2 × Sterile water, 1 × Mineral salts | 1 × Nutrient solution | 15 |
| 3 | 2 × Frozen feed, 1 × Porous filters | 5 × Water, 1 × Carbon concentrate · Filtered recovery | 27 |
| 2 | 1 × Frozen feed | 2 × Water, 1 × Carbon concentrate · Cold trap wash | 35 |

## Electrolyser

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 3 | 1 × Water | 1 × Oxygen, 1 × Hydrogen | 48 |
| 4 | 2 × Quarry feed | 1 × Oxygen, 1 × Aluminium bars · Oxide electrolysis | 48 |
| 4 | 3 × Sterile water | 1 × Oxygen, 1 × Hydrogen · Low-loss electrolysis | 36 |
| 4 | 1 × Water | 1 × Hydrogen · Hydrogen priority · vent oxygen | 35 |
| 4 | 1 × Water | 1 × Oxygen · Oxygen priority · vent hydrogen | 30 |

## Assembly lathe

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 2 | 1 × Pressed plate, 1 × Fastener set | 1 × Machined casing | 12 |
| 2 | 1 × Fired ceramic | 6 × Dry bearings | 8 |
| 2 | 1 × Aluminium bars | 4 × Impeller | 10 |
| 2 | 2 × Drawn tube, 1 × Pressed plate | 1 × Flow manifold | 13 |
| 2 | 1 × Impeller, 1 × Flow manifold, 1 × Machined casing, 2 × Dry bearings | 1 × Pressure pump | 18 |
| 2 | 1 × Drawn tube, 1 × Pressure seals | 1 × Hose coupling | 10 |
| 2 | 1 × Woven mesh, 1 × Sealant resin | 1 × Transfer hose | 9 |
| 2 | 2 × Drawn tube, 1 × Water | 3 × Heat pipe | 14 |
| 2 | 2 × Cooling fins, 1 × Heat pipe | 1 × Radiator panel | 20 |
| 2 | 2 × Pressed plate, 1 × Dry bearings | 1 × Reduction drive | 16 |
| 2 | 2 × Aluminium wire | 1 × Field coil | 8 |
| 2 | 2 × Field coil, 1 × Pressure seals | 1 × Stator winding | 14 |
| 2 | 1 × Stator winding, 1 × Machined casing, 2 × Dry bearings | 1 × Hub motor | 18 |
| 2 | 3 × Pressed plate, 1 × Pressure seals | 1 × Storage drum | 15 |
| 2 | 2 × Transfer hose, 3 × Pressure seals | 1 × Airlock overhaul kit | 17 |
| 2 | 3 × Pressed plate, 1 × Ground anchors, 2 × Fastener set | 1 × Rail pack | 19 |
| 2 | 6 × Drawn tube, 3 × Pressed plate, 2 × Fastener set | 1 × Truss bundle | 22 |
| 2 | 1 × Ground anchors, 2 × Fastener set, 2 × Pressure seals | 1 × Field service kit | 11 |
| 2 | 1 × Stranded cable, 1 × Sealant resin | 1 × Insulated harness | 10 |
| 2 | 1 × Aluminium bars, 1 × Insulated harness | 1 × Distribution bar | 14 |
| 2 | 1 × Field coil, 1 × Machined casing | 1 × Circuit breaker | 17 |
| 2 | 2 × Barrier foil, 1 × Fired ceramic | 5 × Ceramic capacitor | 11 |
| 2 | 3 × Ceramic capacitor, 1 × Mineral salts, 1 × Sealant resin | 1 × Storage cells | 18 |
| 2 | 2 × Storage cells, 1 × Distribution bar, 1 × Circuit breaker | 1 × Drive battery | 20 |
| 2 | 2 × Reduction drive, 2 × Hub motor, 1 × Drive battery, 1 × Truss bundle | 1 × Tern drive kit | 35 |
| 3 | 1 × Reduction drive, 3 × Stranded cable, 1 × Ground anchors | 1 × Rim upgrade | 22 |
| 3 | 2 × Porous filters, 2 × Mineral salts, 1 × Machined casing | 1 × CO2 scrubber | 16 |
| 3 | 1 × CO2 scrubber, 1 × Hub motor, 4 × Drawn tube | 1 × Air circulation unit | 24 |
| 3 | 1 × Nutrient solution, 2 × Sintered tiles, 1 × Transfer hose | 1 × Hydroponic tray | 24 |
| 3 | 1 × Oxygen, 2 × Pressure seals | 4 × Oxygen cartridge | 13 |
| 3 | 2 × Separation membrane, 1 × Insulated harness, 1 × Machined casing | 1 × Fuel cell | 23 |
| 3 | 2 × Oxygen cartridge, 1 × Fuel cell, 1 × Insulation jacket | 1 × Long-range EVA pack | 25 |
| 3 | 1 × Silicon ingot, 1 × Sterile water | 6 × Polished wafers | 18 |
| 3 | 2 × Polished wafers, 2 × Aluminium wire | 3 × Printed circuits | 21 |
| 4 | 1 × Polished wafers, 1 × Barrier foil | 4 × Control chips | 15 |
| 4 | 3 × Control chips, 2 × Printed circuits, 1 × Ceramic capacitor | 1 × Flight computer | 18 |
| 4 | 1 × Printed circuits, 1 × Field coil | 1 × Position encoder | 16 |
| 4 | 1 × Hub motor, 1 × Position encoder | 1 × Precision servo | 21 |
| 4 | 1 × Flight computer, 1 × Insulated harness | 1 × Drive controller | 15 |
| 4 | 1 × Drive controller, 2 × Flight computer, 1 × Machined casing | 1 × Avionics rack | 22 |
| 4 | 2 × Lens blanks, 1 × Sterile water | 2 × Guidance lenses | 21 |
| 4 | 1 × Lens blanks, 1 × Barrier foil | 1 × Front-surface mirror | 18 |
| 4 | 1 × Guidance lenses, 1 × Printed circuits, 1 × Machined casing | 1 × Survey optics | 22 |
| 4 | 1 × Survey optics, 1 × Front-surface mirror, 1 × Flight computer | 1 × Star tracker | 27 |
| 5 | 1 × Star tracker, 1 × Avionics rack, 1 × Precision servo | 1 × Guidance package | 35 |
| 4 | 3 × Polished wafers, 1 × Fused glass, 1 × Woven mesh | 2 × PV laminate | 19 |
| 4 | 2 × PV laminate, 1 × Precision servo, 2 × Insulated harness | 1 × Tracking array kit | 27 |
| 4 | 1 × Titanium billets, 2 × Dry bearings | 1 × Turbine rotor | 23 |
| 4 | 1 × Titanium cladding, 2 × Insulation jacket | 1 × Vacuum sleeve | 22 |
| 4 | 1 × Metal bellows, 2 × Pressure seals, 1 × Position encoder | 1 × Cryogenic valves | 18 |
| 4 | 1 × Pressure pump, 1 × Radiator panel, 1 × Vacuum sleeve, 1 × Cryogenic valves | 1 × Cryocooler | 34 |
| 4 | 3 × Woven mesh, 1 × Metal bellows | 1 × Wire regenerator | 20 |
| 4 | 1 × Stator winding, 1 × Field coil, 1 × Machined casing | 1 × Linear alternator | 25 |
| 4 | 3 × Mineral salts, 1 × Fired ceramic, 3 × Heat pipe, 1 × Insulation jacket | 1 × Phase change core | 24 |
| 4 | 1 × Wire regenerator, 1 × Linear alternator, 1 × Phase change core, 2 × Dry bearings | 1 × Stirling converter | 35 |
| 5 | 1 × Turbine rotor, 1 × Pressure pump, 1 × Hub motor, 1 × Cryogenic valves | 1 × Turbopump | 35 |
| 5 | 2 × Flow manifold, 2 × Cryogenic valves | 1 × Injector plate | 23 |
| 5 | 3 × Fired ceramic, 3 × Titanium cladding, 1 × Insulation jacket | 1 × Thrust chamber | 32 |
| 5 | 1 × Injector plate, 1 × Turbopump, 1 × Thrust chamber | 1 × Tanker engine | 54 |
| 5 | 2 × Storage drum, 2 × Vacuum sleeve, 1 × Cryogenic valves | 1 × Insulated tank | 42 |
| 5 | 1 × Truss bundle, 3 × Titanium cladding, 2 × Precision servo, 2 × Hose coupling | 1 × Docking collar | 34 |
| 5 | 1 × Cryocooler, 2 × Hose coupling, 3 × Transfer hose, 1 × Pressure pump, 1 × Insulated harness | 1 × Transfer skid | 37 |
| 3 | 1 × Basalt fibre, 2 × Aluminium wire | 2 × Insulated harness · Basalt loom | 17 |

## Cryoplant

| Phase | Inputs | Output | Seconds |
|---:|---|---|---:|
| 5 | 1 × Oxygen | 1 × Liquid oxygen | 26 |
| 5 | 1 × Hydrogen | 1 × Liquid hydrogen | 32 |

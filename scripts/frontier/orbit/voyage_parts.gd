extends RefCounted
## Bills in physical installation order. Each draw fits the original
## Cairn racks independently. The tanker ledger owns all propellant.
const SECTIONS:=[
	{"name":"Load-bearing keel","code":"keel",
		"note":"Pin the hull frames to the keel and align both docking collars against a free-drift gauge.",
		"stock":{"flight_ribs":14,"keel":6,"docking_port":2,"truss":12,"drift_meter":1},
		"bulk":{},"seconds":240.},
	{"name":"Twin propulsion stages","code":"propulsion",
		"note":"Mount both engine clusters on balanced pivots. Pressure-test the empty tanks with helium.",
		"stock":{"launch_core":2,"flight_tank":8,"service":1,"vacuum_spindle":2,"servo":4},
		"bulk":{"helium":6},"seconds":210.},
	{"name":"Storm shelter","code":"shielding",
		"note":"Fit sacrificial panels over the shelter. Fill the water jacket around the bunks.",
		"stock":{"tps":24,"panel":16,"liner":10,"flight_tank":4,"seal":12},
		"bulk":{"water":64},"seconds":150.},
	{"name":"Crew quarters","code":"accommodation",
		"note":"Join the pressure cabins to the service spine and route the fibre link past the observation ports.",
		"stock":{"cab":4,"service_spine":2,"apex_glass":2,"hollow_fibre":2,"blanket":12},
		"bulk":{},"seconds":180.},
	{"name":"Closed-loop life support","code":"life_support",
		"note":"Prime the water circuit, charge the cabin and run the air returns against the emergency battery.",
		"stock":{"recirc":4,"pump":4,"cell":8,"life_kit":12,"medical":4,"wing_fold":2},
		"bulk":{"water":24,"air":40},"seconds":180.}
]

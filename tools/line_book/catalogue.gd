extends "res://tools/formulary.gd"
## Keep the companion guide on the same clock as the press and cryogenic plant.
const Pictures:=preload("res://scripts/frontier/ui/swatches.gd")
const Rocks:=preload("res://scripts/frontier/ui/mineral_icons.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Habitat:=preload("res://scripts/frontier/hab/catalog.gd")
const Finds:=preload("res://scripts/frontier/geo/expedition_find.gd")
const Service:=preload("res://scripts/frontier/port/service_trials.gd")

# Programme shipments and extraction goals have separate accounting.
func _requests()->Array:
	var cards:=Habitat.build()
	var home:Dictionary=cards.hearth
	var shell:Dictionary=home.cost.duplicate()
	for item in ["liner","regulator","cartridge"]:shell.erase(item)
	var tap:Dictionary=net.cards.oxy_station
	var orders:=[{"id":"oxy_station","name":tap.name,"era":tap.era,"group":"First oxygen","cargo":tap.cost,
		"brief":"Mount the station on shallow ice and connect your suit at the valve. A hand fill takes 20 seconds from empty. Supply power to export water."},
		{"id":"hearth","name":home.name,"era":home.era,"group":"First home","cargo":home.cost,"starter":shell,
		"brief":"Craft the shell in your suit. For the landing cabin, bring the liner, regulator and gas cartridge from your pack. Add a working water line, generation and a charged bank for the recovery test."}]
	for i in Career.SHIPMENTS.size():
		var cargo:Dictionary=Career.SHIPMENTS[i]
		if cargo.is_empty():continue
		orders.append({"id":"shipment_"+str(i),"name":Career.ERAS[i],"era":i,"group":"Programme",
			"cargo":cargo,"extract":Career.EXTRACTION.get(i,{}),
			"brief":"Deliver within 13 m of Hearth or a construction depot. Partial deliveries count."})
	for key:String in Career.TECH:
		var tech:Array=Career.TECH[key]
		orders.append({"id":"tech_"+key,"name":tech[1],"era":tech[0],"group":"Research",
			"cargo":tech[3],"brief":cards[tech[2]].name+" required. "+tech[4]})
	orders.append({"id":"flight","name":"Harrier","era":7,"group":"Tanker service","cargo":Service.PARTS,
		"brief":"A paid flight needs a complete hold. Allow extra liquid for boil-off while the tanker is being assembled."})
	for i in Career.SURFACE.size():
		var job:Dictionary=Career.SURFACE[i]
		orders.append({"id":"surface_"+str(i),"name":job.name,"era":Career.ERAS.size()-1,"group":"Surface contract",
			"cargo":job.cargo,"brief":job.brief})
	return orders

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or FileAccess.get_file_as_string(PATH)!=generate():
		printerr("Supply a destination and check the process book with tools/formulary.gd.")
		quit(1)
		return
	var parts:={}
	var rules:=[]
	var equipment:={}
	var discoveries:={}
	for find:Dictionary in Finds.SITES.values():discoveries[find.recipe]=find.title
	for key:String in net.items:
		var item:Dictionary=net.items[key]
		var rock:=key in Rocks.INDEX
		var tile:int=Rocks.INDEX[key] if rock else Pictures.INDEX[key]
		parts[key]={"name":item.name,"mass":item.kg,"fluid":item.fluid,"tile":tile,"rock":rock}
	for r:Dictionary in net.recipes.values():
		var settings:=[]
		if r.maker=="field":
			settings.append([100,r.seconds,0.])
		else:
			if r.maker not in equipment:
				var card:Dictionary=net.cards[r.maker]
				equipment[r.maker]={"name":machine(r.maker),"tile":Prints.ORDER.find(r.maker),"cost":card.cost,"era":card.era}
			for speed:int in Network.SPEEDS:
				settings.append([speed,net.cycle_seconds(model,r.id,speed),net.process_kw(model,speed,r.id)])
		rules.append({"id":r.id,"name":r.name,"maker":machine(r.maker),"machine":r.maker,"manual":r.maker=="field",
			"era":r.era,"recovered":r.alternate,"discovery":discoveries.get(r.id,""),"settings":settings,"feed":r.inputs,"out":r.outputs})
	var data:={"items":parts,"recipes":rules,"eras":Career.ERAS,"rates":Network.RATES,"equipment":equipment,
		"orders":_requests()}
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if not out or not out.store_string(JSON.stringify(data,"",false,true)):
		printerr("Could not write the process catalogue.")
		quit(1)
		return
	out.close()
	quit(0)

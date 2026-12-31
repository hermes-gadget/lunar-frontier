extends SceneTree
## Offline tables use the exact catalogue and the same tick rounding as the machine.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const PATH:="res://docs/RECIPES.md"
var net:=Network.new()
var model:={"boost":0,"recovery":0,"pace":100}
var lines:=PackedStringArray()
var sources:={}
var targets:={}

func quantities(parts:Dictionary,multiplier:=1.)->String:
	var words:=PackedStringArray()
	for key:String in parts:
		var qty:=String.num(float(parts[key])*multiplier,2).trim_suffix(".0")
		words.append(qty+" "+net.items[key].name)
	return " + ".join(words)

func note(index:Dictionary,stock:Dictionary,method:String)->void:
	for key:String in stock:
		if not key in index:index[key]=PackedStringArray()
		if not method in index[key]:index[key].append(method)

func machine(key:String)->String:
	return "Portable fabricator" if key=="field" else net.cards[key].name

func method(rule:Dictionary)->String:
	return rule.name+(" ‡" if rule.get("expedition",false) else " †" if rule.alternate else "")

func by_name(a:String,b:String)->bool:
	return net.items[a].name.naturalnocasecmp_to(net.items[b].name)<0

func by_process(a:Dictionary,b:Dictionary)->bool:
	if a.era!=b.era:return a.era<b.era
	return a.name.naturalnocasecmp_to(b.name)<0

func batches(maker:String,group:Array)->void:
	lines.append("\n## "+machine(maker)+"\n")
	lines.append("| Method | Phase | Inputs | Outputs | Seconds | kW | Output per minute |")
	lines.append("|---|---|---|---|---:|---:|---|")
	group.sort_custom(by_process)
	for r:Dictionary in group:
		var field:=maker=="field"
		var interval:float=r.seconds if field else net.cycle_seconds(model,r.id)
		var power:="—" if field else String.num(net.process_kw(model,100,r.id),3).trim_suffix(".0")
		var feeds:="Matching seam" if r.inputs.is_empty() else quantities(r.inputs)
		var phase:String=Career.ERAS[r.era]
		var label:=method(r)
		var descriptor:=machine(maker)+" · "+label
		note(sources,r.outputs,descriptor)
		note(targets,r.inputs,descriptor)
		lines.append("| %s | %s | %s | %s | %s | %s | %s |"%[label,phase,feeds,
			quantities(r.outputs),String.num(interval,3).trim_suffix(".0"),power,quantities(r.outputs,60./interval)])

func cargo()->void:
	lines.append("\n## Material index\n")
	lines.append("Each mass is for one unit, rounded to the nearest gram. Use the in-game pack display for the total. A dash means no recipe in this list. Field samples, survey finds and construction costs can still use those materials.\n")
	lines.append("| Material | kg | Transport | Produced by | Used in |")
	lines.append("|---|---:|---|---|---|")
	var items:Array=net.items.keys()
	items.sort_custom(by_name)
	for key:String in items:
		var obj:Dictionary=net.items[key]
		lines.append("| %s | %s | %s | %s | %s |"%[obj.name,String.num(obj.kg,3).trim_suffix(".0") if obj.kg>=.001 else "<0.001",
			"Pipe" if obj.fluid else "Belt"," • ".join(sources.get(key,["—"]))," • ".join(targets.get(key,["—"]))])

func generate()->String:
	var groups:={"field":[]}
	var alternates:=0
	for r:Dictionary in net.recipes.values():
		if not r.maker in groups:groups[r.maker]=[]
		groups[r.maker].append(r)
		if r.alternate and not r.get("expedition",false):alternates+=1
	lines.append("# South Pole • Process book\n")
	lines.append("%d recipes across %d types of equipment, including the portable fabricator. The [material index](#material-index) lists all %d materials, their masses and the machines that make and consume them.\n"%[net.recipes.size(),groups.size(),net.items.size()])
	lines.append("Each row describes one batch at normal speed. Read the last column to match continuous production lines. Supply power and enough input for a whole batch, then leave space for every output. A full byproduct port can stall the main product.\n")
	lines.append("**† Recovered method** marks %d alternatives. Study a scientific instrument at an analysis bench to learn one. **‡ Expedition method** covers survey instruments and geological cores. Study a recovered probe at a lab. For local processing, cut a core at an exposed seam and calibrate it in Research → Finds at an analysis bench (water ice also accepts a work bench). Supply fresh local feed and remove the tailings. Rates for extraction assume standard grade. Each method also needs the indicated phase, equipment and materials. Sandbox opens the entire book.\n"%alternates)
	lines.append("Machine cycles include the half-second grid tick. Power is active demand with no boost or recovery fitted. The portable fabricator draws no grid power. All rates assume continuous supply, cooling and collection. In the field, compare the nominal rates here with recent flow at each port.")
	for maker:String in groups:batches(maker,groups[maker])
	cargo()
	return "\n".join(lines)+"\n"

func _initialize()->void:
	var body:=generate()
	if "--check" in OS.get_cmdline_user_args():
		if FileAccess.get_file_as_string(PATH)!=body:
			printerr("Process book differs from the catalogue. Run tools/lf --headless -s tools/formulary.gd.")
			quit(1)
			return
	else:
		var file:=FileAccess.open(PATH,FileAccess.WRITE)
		if not file or not file.store_string(body):
			printerr("Could not write "+PATH)
			quit(1)
			return
		file.close()
	print("Process book verified    %d processes    %d materials"%[net.recipes.size(),net.items.size()])
	quit(0)

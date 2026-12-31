extends SceneTree
const Book=preload("res://scripts/frontier/industry/catalog.gd")
const Career=preload("res://scripts/frontier/sim/career.gd")
var failed:=0

func _init()->void:
	var book=Book.new()
	var alts:=0
	var used:={}
	var seen:={"ore":1,"basalt":1,"silica":1}
	for era in 9:
		# An occupied home's rack returns the spent shell. There is no
		# industrial recipe for rations, cultivation or a survey location.
		if era==3:seen.merge({"spent_kit":1,"warm_water":1,"mineral_fines":1})
		var methods:Array=[]
		for key:String in book.recipes:
			var r:Dictionary=book.recipes[key]
			if r.era!=era:continue
			if r.alternate:alts+=1
			for part:String in r.inputs:used[part]=true
			if (r.maker!="field" and book.cards[r.maker].era>era):bad("Maker unavailable: "+key)
			if book.mass(r.outputs)>book.mass(r.inputs)+.001 and not r.inputs.is_empty():
				bad("Mass gain at "+key+" "+str(book.mass(r.inputs))+" -> "+str(book.mass(r.outputs)))
			methods.append(key)
		for _i in methods.size()+1:
			var before:=seen.size()
			for key:String in methods:
				var r:Dictionary=book.recipes[key]
				if r.alternate:continue
				if seen.has_all(r.inputs.keys()):seen.merge(r.outputs)
			if before==seen.size():break
		for key:String in methods:
			for part:String in book.recipes[key].inputs:
				if part not in seen:bad("Unreachable recipe input at %d %s: %s" % [era,key,part])
		for key:String in book.cards:
			var card:Dictionary=book.cards[key]
			if card.era!=era:continue
			for part:String in card.cost:
				used[part]=true
				if part not in seen:bad("Unreachable building at %d %s: %s" % [era,key,part])
	if book.recipes.size()<300 or book.items.size()<200 or alts<45:bad("Catalogue short")
	for order in Career.SURFACE:
		for key in order.cargo:
			if key not in seen or order.cargo[key]<1:bad("Invalid surface order for "+key)
			used[key]=true
	var finds:=["crystal","inclusion","instrument","log","ration","produce","meal","frost","morrow_probe","sable_probe"]
	finds.append_array(preload("res://scripts/frontier/orbit/trade.gd").PRODUCTS.keys())
	var equipment:=["tank_mk2","tank_mk3","life_kit","station_core","oriole"]
	for key in preload("res://scripts/frontier/industry/concentrates.gd").ASSAYS:finds.append("core_"+key)
	equipment.append_array(preload("res://scripts/frontier/range/reliefs.gd").KIT.keys())
	# Both hulls need freight, yet fit the unmodified 32-slot pad together.
	for item in ["station_core","oriole"]:
		if book.recipes.get(item,{}).get("maker")!="shipworks" or book.items[item].kg<=195.:bad("No industrial freight stage for "+item)
	if not preload("res://scripts/frontier/industry/holds.gd").valid_stock(book.items,"cargo_bay",{"station_core":1,"oriole":1}):bad("Commissioning pair exceeds pad mass")
	for key:String in book.items:
		if key not in seen and key not in finds:bad("No recipe "+key)
		if book.items[key].kg<=0.001:bad("Invalid mass "+key)
		if key not in used and key not in finds and key not in equipment and key not in ["cell","liner","cartridge","regulator","medical","tanker","traction","pad","railstock","grow_bed","hauler","oxygen_liquid","hydrogen_liquid"]:bad("Unclaimed end product "+key)
	print("%d items, %d methods, %d alternatives. %d defects." % [book.items.size(),book.recipes.size(),alts,failed])
	quit(int(failed>0))


func bad(note:String)->void:
	failed+=1
	print(note)

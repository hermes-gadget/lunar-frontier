extends SceneTree
const Parts:=preload("res://scripts/frontier/orbit/voyage_parts.gd")
const Trade:=preload("res://scripts/frontier/orbit/trade.gd")
const Payload:=preload("res://scripts/frontier/port/payload.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const M:=Trade.M
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL   ",label)

func _init()->void:
	var net:=Network.new()
	var seen:={"ore":1,"basalt":1,"silica":1}
	# No alternate processes, tanker receipts, salvage or post-Mars rewards.
	while true:
		var before:=seen.size()
		for recipe:Dictionary in net.recipes.values():
			if recipe.era<=8 and not recipe.alternate and seen.has_all(recipe.inputs.keys()):
				seen.merge(recipe.outputs)
		for line:Dictionary in Trade.LINES.values():
			if line.kind!="dock" and seen.has_all(line.stock.keys()) and seen.has_all(line.bulk.keys()):
				seen.merge(line.goods)
				seen.merge(line.fluid)
		if before==seen.size():break
	var codes:=[]
	var used:={}
	for part:Dictionary in Parts.SECTIONS:
		codes.append(part.code)
		check(part.seconds is float and part.seconds>0. and part.name!="" and part.note!="",part.code)
		check(not part.stock.is_empty() and M.sum(part.bulk)<=384,part.code+" capacity")
		check(M.Holds.fits(net.items,part.stock,Payload.CELLS,Payload.LIMIT),part.code+" rack")
		for bag:Dictionary in [part.stock,part.bulk]:
			for key:String in bag:
				check(key not in ["tanker","oxygen_liquid","hydrogen_liquid"] and seen.has(key),"supply "+key)
				check(bag[key] is int and bag[key]>0,"count "+key)
				if part.bulk.has(key):
					check(key in M.PERMITTED and net.items[key].fluid and bag[key]<=M.CELL_UNITS,"tank "+key)
				else:
					check(M.Holds.valid_solid(net.items,key) and net.items[key].kg<=M.LIMIT,"lift "+key)
		used.merge(part.stock)
	check(codes==["keel","propulsion","shielding","accommodation","life_support"],"assembly sequence")
	check(used.has_all(Trade.PRODUCTS.keys()),"orbital fabrication")
	print("Vessel sections   /   %d checks, %d failed"%[checks,failures])
	quit(int(failures>0))

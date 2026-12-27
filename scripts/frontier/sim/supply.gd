extends RefCounted
## A preview is a receipt proposal, never a reservation. Recreate it on
## confirmation and compare before mutating any inventory.
const RADIUS:=22.0

static func add(stock:Dictionary,parts:Dictionary,factor:int=1)->void:
	for k in parts:
		stock[k]=stock.get(k,0)+parts[k]*factor
		if stock[k]==0:stock.erase(k)

static func shortfall(cost:Dictionary,stock:Dictionary)->Dictionary:
	var missing:={}
	for k in cost:
		if cost[k]>stock.get(k,0):missing[k]=cost[k]-stock.get(k,0)
	return missing

static func preview(cost:Dictionary,sources:Array,free:bool=false)->Dictionary:
	var remaining:=cost.duplicate() if not free else {}
	var lines:=[]
	for source in sources:
		if remaining.is_empty():break
		var debit:={}
		for k in remaining.keys():
			var qty:=mini(remaining[k],source.stock.get(k,0))
			if qty<=0:continue
			debit[k]=qty
			remaining[k]-=qty
			if remaining[k]==0:remaining.erase(k)
		if not debit.is_empty():lines.append({"id":source.id,"parts":debit})
	return {"missing":remaining,"lines":lines,"paid":cost.duplicate() if not free else {}}

static func commit(receipt:Dictionary,sources:Array)->bool:
	if not receipt.missing.is_empty():return false
	if receipt!=preview(receipt.paid,sources):return false
	for line in receipt.lines:
		for source in sources:
			if source.id==line.id:
				add(source.stock,line.parts,-1)
				break
	return true

static func craft(pilot,recipe:Dictionary,count:int=1)->String:
	if recipe.maker!="field" or count<1 or count>1000:return "Select a field process"
	var output:Dictionary=pilot.cargo.duplicate()
	var cost:={}
	add(cost,recipe.inputs,count)
	if not shortfall(cost,output).is_empty():return "Missing ingredients"
	add(output,cost,-1)
	add(output,recipe.outputs,count)
	if pilot.mass(output)>pilot.load_limit+.0001:return "Pack full · set something down first"
	pilot.cargo=output
	return ""

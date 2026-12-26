extends SceneTree
## Walk each stage from its available extraction sites. The display and the
## actual station use the same dictionary. No test recipes are installed.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Line := preload("res://scripts/sim/production.gd")
const Book := preload("res://scripts/sim/process_book.gd")
var checks := 0
var failures := 0


func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<20: push_error(why)


func _init() -> void:
	var possible := {}
	var terminals := []
	var paths := 0
	var max_depth := 0
	var deepest := ""
	var mixed := 0
	var ids := {}
	for name: String in Catalog.CARGO:
		var product: Dictionary = Catalog.CARGO[name]
		check(product.kg>0.,"Missing mass "+name)
		check(not Book.sources(name).is_empty(),"No recipe "+name)
		if Book.uses(name).is_empty(): terminals.append(name)
		if product.has("code"):
			check(not ids.has(product.code),"Duplicate stencil "+name)
			ids[product.code]=name
	for phase in range(1,6):
		var more := true
		while more:
			more=false
			for id: String in Line.RECIPES:
				var r: Dictionary=Line.RECIPES[id]
				if r.phase>phase: continue
				var eligible := true
				var depth := 1
				for item: String in r.input:
					if not possible.has(item):
						eligible=false
						break
					depth=maxi(depth,1+possible[item])
				if not eligible: continue
				for item: String in r.output:
					if depth<possible.get(item,999):
						possible[item]=depth
						more=true
		for id: String in Line.RECIPES:
			var recipe: Dictionary=Line.RECIPES[id]
			if recipe.phase!=phase: continue
			check(recipe.time>0. and not recipe.output.is_empty(),"No output "+id)
			check(recipe.machine in Book.MAKERS,"No maker "+id)
			for item: String in recipe.input:
				check(possible.has(item),"%s needs %s before its phase"%( [id,item] ))
				check(recipe.input[item]>0 and Catalog.CARGO.has(item),"Invalid input "+item)
			for item: String in recipe.output:
				check(recipe.output[item]>0 and Catalog.CARGO.has(item),"Invalid output "+item)
				check(possible.has(item),"Unreachable "+item)
			if recipe.input.is_empty():
				check(recipe.machine=="digger" and Catalog.SEAMS.has(id),"Extraction outside a deposit")
				continue
			if recipe.input.size()>1: mixed+=1
			check(Line.mass(recipe.input)+.001>=Line.mass(recipe.output),"Too much output mass "+id)
			check(Line.has_all(recipe.input,recipe.input),"Supply test "+id)
			paths+=recipe.input.size()
		print("Phase %d: %d reachable products" % [phase,possible.size()])
	for key: String in possible:
		if possible[key]>max_depth:
			max_depth=possible[key]
			deepest=key
	check(possible.size()==Catalog.CARGO.size(),"Every item reachable")
	check(possible.get("guidance",0)>=7,"Flight chain")
	check(possible.get("engine",0)>=7,"Engine chain")
	print("Distinct products ",Catalog.CARGO.size()," | rules ",Line.RECIPES.size(),
		" | multiple inputs ",mixed," | inputs ",paths," | deepest ",deepest," ",max_depth)
	print("Uses outside machines ",terminals)
	print("Recipe tests. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))

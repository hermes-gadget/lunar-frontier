extends RefCounted
## A mineral search can outlive the session that opened it. Restore the
## navigation path only. Prices, receipts and confirmations are transient.

static func clean(w,raw:Variant)->Array:
	var result:=[]
	if not raw is Array:return result
	for row in raw.slice(0,8):
		if not row is Array or row.size()!=8:break
		if not row[0] is String or not row[1] is Dictionary:break
		if not row[2] is int or not row[3] is int or not row[4] is int or not row[7] is int:break
		if not row[5] is String or not row[6] is String:break
		var args:Dictionary=row[1]
		var ctx:={}
		match row[0]:
			"build":
				if not w.works.cards.has(row[6]):break
				var cost:Dictionary=w.works.cards[row[6]].cost
				if cost.has(args.get("cost_item")):ctx.cost_item=args.cost_item
				if w.net.items.has(args.get("ingredient")):ctx.ingredient=args.ingredient
			"plan":
				if w.works.cards.has(args.get("design")):ctx.design=args.design
				elif w.net.items.has(args.get("item")):ctx.item=args.item
				else:break
				if args.get("portable") is bool:ctx.portable=args.portable
				if args.get("preferred") is Dictionary:
					var preferred:={}
					for part in args.preferred:
						var recipe:Dictionary=w.net.recipes.get(args.preferred[part],{})
						if recipe.get("outputs",{}).has(part):preferred[part]=recipe.id
					if preferred:ctx.preferred=preferred
				ctx.n=clampi(args.n,1,99999) if args.get("n") is int else 1
			"catalog":
				for field in ["ingredient","output"]:
					if w.net.items.has(args.get(field)):ctx[field]=args[field]
			"craft":
				if w.net.recipes.get(row[6],{}).get("maker")!="field":break
			"desk","inventory","orders":pass
			_:break
		result.append([row[0],ctx,clampi(row[2],0,63),clampi(row[3],0,2048),
			clampi(row[4],0,2048),row[5].left(32),row[6].left(128),clampi(row[7],0,128)])
	return result

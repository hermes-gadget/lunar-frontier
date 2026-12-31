extends RefCounted
## Dry freight shared by scheduled trains and launch services. A filter is an
## ordered list of maximum parcel counts. An empty outward list accepts all.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const STORES:=["store","warehouse","cargo_bay","cradle"]
const MAX_ROWS:=48

static func valid_filter(items:Dictionary,f:Variant)->bool:
	if not f is Dictionary or f.size()>MAX_ROWS:return false
	for k in f:
		if not k is String or not Holds.valid_solid(items,k) or not f[k] is int or f[k]<1 or f[k]>2400:return false
	return true

static func cargo(items:Dictionary,from:Dictionary,to:Dictionary,limits:Dictionary,skip:Dictionary,
		due:Dictionary,slots:int,kg:float,units:int)->Dictionary:
	if not Holds.has_box(from) or not Holds.has_box(to) or from.get("lashed",false):return {}
	var stock:Dictionary=from.stock
	var keys:=limits.keys() if limits else stock.keys()
	var result:={}
	for key in keys:
		if units<=0 or slots<=0 or kg<=0.:break
		if key in skip or not stock.has(key) or not Holds.valid_solid(items,key):continue
		var count:=mini(stock[key],limits.get(key,units))
		count=mini(count,mini(units,Holds.room(items,to,key,due)))
		var step:=Holds.size_for(items[key])
		count=mini(count,mini(slots*step,floori((kg+.00001)/items[key].kg)))
		if count<1:continue
		result[key]=count
		due[key]=due.get(key,0)+count
		slots-=Holds.stacks(count,step)
		units-=count
		kg-=items[key].kg*count
	return result

static func weight(items:Dictionary,load:Dictionary)->float:
	return Holds.mass(items,load.stock)+(Holds.TARE if load.box else 0.)

static func load_from(m:Dictionary,stock:Dictionary,back:bool)->Dictionary:
	# The source owns the stock until the complete lift succeeds.
	var box:int=m.get("box_id",0)
	if m.kind=="cradle":
		if box<=0 or m.stock!=stock:return {}
		m.box_id=0
	for k in stock:
		# A returned orbital parcel loses its spare-space exclusion on
		# deliberate transfer. A replacement box must not inherit it.
		if m.get("dispatch",{}).has(k):
			m.dispatch[k]-=stock[k]
			if m.dispatch[k]<=0:m.dispatch.erase(k)
		if stock[k]==m.stock[k]:m.stock.erase(k)
		else:m.stock[k]-=stock[k]
	return {"stock":stock.duplicate(),"box":box,"back":back}

static func place_box(m:Dictionary,load:Dictionary)->Dictionary:
	# Swap a complete shell and everything inside it. The clamps, belt
	# settings and intake quotas belong to the platform at each end.
	var return_load:Dictionary={}
	if m.box_id!=0:return_load=load_from(m,m.stock.duplicate(),true)
	m.box_id=load.box
	m.stock=load.stock.duplicate()
	return return_load

static func release(items:Dictionary,load:Dictionary,m:Dictionary,due:Dictionary)->Dictionary:
	# Reducing a filter after dispatch never retracts a reserved parcel.
	# A recall can free its outward claim and arrive at a crowded source.
	var delivered:={}
	for k in load.stock.keys():
		var amount:=mini(load.stock[k],Holds.room(items,m,k,due,false))
		if not amount:continue
		delivered[k]=amount
		m.stock[k]=m.stock.get(k,0)+amount
		load.stock[k]-=amount
		if load.stock[k]==0:load.stock.erase(k)
	return delivered

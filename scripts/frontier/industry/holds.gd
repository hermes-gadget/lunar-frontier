extends RefCounted
## A stack occupies one cell even when partly filled. Counts stay authoritative
## in the machine, or in one travelling container after a physical handover.
const SLOTS:={"field_crate":8,"store":24,"warehouse":48,"cradle":16,"cargo_bay":32}
const MAX_STACK:=50
const BAY_KG:=2400.
const BOX_KG:=1100.
const TARE:=72.
const PRIVATE:=["crystal","inclusion","log","instrument","morrow_probe","sable_probe","frost"]

static func catalogue(c)->void:
	var family:="Logistics"
	c._card("field_crate","Field crate",family,"field_crate",0,{"plate":1},0.,
		"Eight stack slots. Stow provisions before a long walk. Hand access only. No power needed.",400,Vector3(1.58,1.14,1.12))
	c._card("store","Storage container",family,"store",1,{"frame":1,"plate":2,"wire":1},.12,
		"24 stack slots. Belt in on the left and out on the right. Stored parts stay here when you build nearby.",1200,Vector3(3.9,2.5,2.6))
	c._card("warehouse","Industrial warehouse",family,"warehouse",2,{"frame":4,"steel":2,"wire":4,"gear":1},.28,
		"48 slots for mixed cargo. Feed several lines and set intake limits. Freight can load and unload here.",2400,Vector3(7.7,4.7,5.5))
	c._card("cradle","Freight cradle",family,"cradle",2,{"frame":2,"plate":4,"bracket":2,"wire":2},.16,
		"Includes a removable 16-slot box. Fill it by belt and send it by rail or shuttle. Payload 1,100 kg.",800,Vector3(4.3,2.7,2.65))
	c._card("cargo_bay","Cargo bay",family,"cargo_bay",2,{"frame":3,"steel":2,"wire":3,"motor":1},.32,
		"Stage 32 stacks for freight, up to 2,400 kg. Connect machinery directly or hand-load. Intake and discharge belts are independent.",1600,Vector3(6.2,3.66,4.6))

static func kind_of(m:Dictionary)->String:
	return "cargo_bay" if m.get("site_kind")=="pad" else m.get("kind","")

static func owns(m:Dictionary)->bool:
	return kind_of(m) in SLOTS

static func size_for(item:Dictionary)->int:
	if item.group=="dewar":return 5
	if item.kg>25.:return 1
	if item.kg>10.:return 5
	return 20 if item.kg>2. else MAX_STACK

static func mass_limit(kind:String)->float:
	if kind=="cradle":return BOX_KG
	if kind=="cargo_bay":return BAY_KG
	return INF

static func valid_solid(items:Dictionary,key:String)->bool:
	return items.has(key) and not items[key].fluid and key not in PRIVATE

static func stacks(n:int,k:int)->int:
	@warning_ignore("integer_division")
	return (n+k-1)/k

static func used(items:Dictionary,stock:Dictionary)->int:
	var slots:=0
	for key in stock:slots+=stacks(stock[key],size_for(items[key]))
	return slots

static func mass(items:Dictionary,stock:Dictionary)->float:
	var kg:=0.
	for key in stock:kg+=stock[key]*items[key].kg
	return kg

static func cells(items:Dictionary,stock:Dictionary)->Array:
	var slots:=[]
	for key in stock:
		var step:=size_for(items[key])
		var left:int=stock[key]
		while left>0:
			slots.append({"key":key,"count":mini(left,step),"max":step})
			left-=step
	return slots

static func room(items:Dictionary,m:Dictionary,key:String,due:Dictionary={},honour_limit:=true)->int:
	if not valid_solid(items,key) or not has_box(m) or m.get("lashed",false):return 0
	var stock:Dictionary=m.stock
	if not due.is_empty():
		stock=stock.duplicate()
		for k in due:stock[k]=int(stock.get(k,0))+due[k]
	var step:=size_for(items[key])
	var held:int=stock.get(key,0)
	var free:int=(SLOTS[kind_of(m)]-used(items,stock)+stacks(held,step))*step-held
	var payload:=mass_limit(kind_of(m))
	if is_finite(payload):
		free=mini(free,floori((payload-mass(items,stock)+.00001)/items[key].kg))
	if honour_limit and m.limits.has(key):free=mini(free,int(m.limits[key])-held)
	return maxi(0,free)

static func has_box(m:Dictionary)->bool:
	return m.kind!="cradle" or m.get("box_id",0)>0

static func valid_stock(items:Dictionary,kind:String,stock:Variant)->bool:
	return kind in SLOTS and fits(items,stock,SLOTS[kind],mass_limit(kind))

static func fits(items:Dictionary,stock:Variant,slots:int,kg:float)->bool:
	if not stock is Dictionary or stock.size()>slots:return false
	for k in stock:
		if not k is String or not valid_solid(items,k) or not stock[k] is int or stock[k]<=0 or stock[k]>slots*MAX_STACK:return false
	return used(items,stock)<=slots and mass(items,stock)<=kg+.00001

static func valid(items:Dictionary,m:Dictionary)->bool:
	if not m.get("limits") is Dictionary or not m.get("batch",{}) is Dictionary:return false
	for k in m.limits:
		if not k is String or not valid_solid(items,k) or not m.limits[k] is int or m.limits[k]<0 or m.limits[k]>m.capacity:return false
	if not valid_stock(items,kind_of(m),m.get("stock")) or m.get("capacity")!=SLOTS[kind_of(m)]*MAX_STACK:return false
	if m.kind=="cradle":
		var uid=m.get("box_id")
		if not uid is int or uid<0 or (uid==0 and not m.stock.is_empty()):return false
	return m.get("feed",true) is bool and m.get("release",true) is bool and m.get("recipe","")=="" and m.get("batch",{}).is_empty()

static func ceiling(items:Dictionary,m:Dictionary,key:String)->int:
	if not owns(m):return m.capacity
	var limit:int=SLOTS[kind_of(m)]*size_for(items[key])
	var payload:=mass_limit(kind_of(m))
	if is_finite(payload):limit=mini(limit,floori((payload+.00001)/items[key].kg))
	return limit

static func gauge(items:Dictionary,m:Dictionary,due:Dictionary)->Dictionary:
	var charged:Dictionary=m.stock.duplicate()
	for key in due:charged[key]=charged.get(key,0)+due[key]
	var now:=used(items,m.stock)
	var taken:=used(items,charged)
	var cap:int=SLOTS[kind_of(m)] if has_box(m) else 0
	return {"stored":now,"capacity":cap,"processing":0,"incoming":taken-now,
		"free":maxi(0,cap-taken),"kg":mass(items,m.stock),"shipping":mass(items,due),
		"max_kg":mass_limit(kind_of(m)),"units":due}

static func ledger(net,id:int)->Dictionary:
	var due:Dictionary=net.incoming(id).duplicate()
	net.merge(due,net.freight_reserved(id))
	return gauge(net.items,net.machines[id],due)

static func payload(info:Dictionary)->String:
	var amount:="%.1f kg"%info.kg if not is_finite(info.max_kg) else "%.1f / %.0f kg"%[info.kg,info.max_kg]
	if info.shipping>.00001:amount+="   ·   %.1f kg inbound"%info.shipping
	return amount

static func status(items:Dictionary,m:Dictionary)->String:
	if m.get("lashed",false):return "Flight payload sealed"
	if not has_box(m):return "Waiting for container"
	var count:=used(items,m.stock)
	var text:="%d / %d slots"%[count,SLOTS[kind_of(m)]]
	if m.kind=="field_crate":return text+" · Hand access"
	if not m.get("feed",true):return text+" · Intake closed"
	if not m.get("release",true):return text+" · Output closed"
	return text

extends RefCounted
## Check both halves of the handoff before accepting the archive. The number
## of mobile boxes is conserved, even when identities have changed platforms.
const Bill:=preload("res://scripts/frontier/industry/waybill.gd")
const Holds:=Bill.Holds
const Rail:=preload("res://scripts/frontier/transit/consignment.gd")
const Catalog:=preload("res://scripts/frontier/industry/catalog.gd")
static var items:={}

static func valid(industry:Dictionary,record:Dictionary,offsite:Array=[])->bool:
	var sites=industry.get("machines",{})
	var lines=record.get("lines",{})
	var fleet=record.get("fleet",{})
	if not sites is Dictionary or not lines is Dictionary or not fleet is Dictionary:return false
	var boxes:={}
	var count:=0
	var claims:={}
	var busy:={}
	for id in sites:
		var m=sites[id]
		if not m is Dictionary:return false
		if not Holds.owns(m):continue
		if items.is_empty():items=Catalog.new().items
		if m.get("id")!=id or not Holds.valid(items,m):return false
		if not m.get("clamped",false) is bool:return false
		if m.kind!="cradle":continue
		count+=1
		if m.box_id:
			if boxes.has(m.box_id):return false
			boxes[m.box_id]=true
	for id in lines:
		var line=lines[id]
		if not line is Dictionary:return false
		if not line.has("mixed"):continue
		if line.get("kind")!="station" or line.has("return_item"):return false
		var route=line.mixed
		if not route is Dictionary or not route.get("box") is bool:return false
		if not route.get("a") is int or not route.get("b") is int or route.a==route.b:return false
		for site in [route.a,route.b]:
			if Holds.kind_of(sites.get(site,{})) not in Bill.STORES:return false
			if route.box!=(sites[site].kind=="cradle"):return false
			if route.box:
				if claims.has(site):return false
				claims[site]=true
		if not Bill.valid_filter(items,route.get("outgoing")) or not Bill.valid_filter(items,route.get("returns")):return false
		if route.box and (route.returns or route.outgoing):return false
		for k in route.returns:
			if k in route.outgoing:return false
	for v in fleet.values():
		if not v is Dictionary:return false
		var line:Dictionary=lines.get(v.get("line"),{})
		if not line.has("mixed"):
			if v.has("manifest"):return false
			continue
		if not v.get("load") is int or v.has("return_item") or v.has("return_order"):return false
		if not v.has("manifest"):
			if v.load:return false
			continue
		var load=v.manifest
		if not load is Dictionary or not load.get("box") is int or not load.get("back") is bool:return false
		if v.get("mode") not in ["out","away","return","home"] or (v.mode=="out" and load.back):return false
		if load.box<0 or line.mixed.box!=(load.box>0):return false
		if load.box:
			if boxes.has(load.box) or busy.has(v.line) or sites[line.mixed.a].box_id!=0:return false
			if not Holds.valid_stock(items,"cradle",load.get("stock")):return false
			busy[v.line]=true
			boxes[load.box]=true
		else:
			if v.load<1 or v.load>Rail.Profile.CAPACITY.station or not Holds.fits(items,load.get("stock"),Rail.SLOTS,Rail.Profile.LIMIT_KG.station):return false
		var amount:=0
		for k in load.stock:amount+=load.stock[k]
		if amount!=v.load:return false
	for uid in offsite:
		if not uid is int or uid<=0 or boxes.has(uid):return false
		boxes[uid]=true
	return boxes.size()==count

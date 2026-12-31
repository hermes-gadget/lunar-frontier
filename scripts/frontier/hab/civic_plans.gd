extends RefCounted
## Fitted rooms are ordinary editable blueprints. Nothing here bypasses
## the terrain, approach, technology, support or pressure checks on site.
const ROOMS:=[
	["Night shift",2,"Three berths, a galley and a lamp. Attach to a pressurised corridor or the rear of Hearth.",
	[["bunk",-2.25,-3.25,2],["bunk",-2.25,-1.75,2],["bunk",-2.25,3.25,0],["mess",2.,1.5,1],["lamp",3.25,-3.,0]]],
	["First aid",3,"A clinic with two recovery cots, a waiting area and reading lights. Staff a clinical watch to save medical packs.",
	[["clinic",-2.25,-3.,2],["clinic",2.25,-3.,2],["recreation",-2.25,3.,0],["chair",2.,2.75,0],["lamp",3.25,3.,0],["lamp",-3.25,-1.5,0]]],
	["Commons",3,"Eight places to eat and a reading corner. The galley tables take real meals from the pack.",
	[["mess",-2.,-2.,0],["mess",2.,-2.,0],["recreation",-2.25,3.,0],["chair",2.,2.75,0],["plant",3.25,3.,0],["lamp",1.5,3.5,0]]],
	["Propagation house",3,"Four irrigated racks and a table for preparing meals. Feed the pressure circuit with water before the first crop.",
	[["greenhouse",-2.25,-3.25,2],["greenhouse",2.25,-3.25,2],["greenhouse",-2.25,3.25,0],["greenhouse",2.25,3.25,0],["mess",2.,.25,1]]],
	["Instrument room",4,"Two analysis benches, a survey terminal and a repair bench. Each research team needs its own post.",
	[["lab",-2.25,-3.25,2],["lab",2.25,-3.25,2],["workbench",-2.25,3.25,0],["observatory",2.25,3.25,0],["lamp",-2.5,1.5,0],["chair",2.5,1.5,0]]],
	["Courtyard",3,"A glass roof, three planters, a reading corner and working cultivation trays.",
	[["greenhouse",-2.25,-3.,2],["greenhouse",2.25,-3.,2],["recreation",2.25,3.,0],["plant",-3.,3.,0],["plant",3.25,1.5,0],["plant",-1.75,3.,0]],"concourse"],
	["Platform lounge",3,"A waiting hall with a window towards the tracks. Add a pressure lock to one side for boarding.",
	[["recreation",-2.25,-3.,2],["chair",1.5,-2.75,2],["chair",2.75,-2.75,2],["mess",-2.25,2.5,0],["lamp",3.,3.,0]],"portico"],
	["Service refuge",3,"Emergency cot, air storage and seating. Fill the air system at Hearth and feed a reserve bank to maintain circulation.",
	[["clinic",-2.25,-3.,2],["air_reservoir",2.,-3.,2],["air_reservoir",3.25,-3.,2],["recreation",-2.25,3.,0],["workbench",2.25,3.25,0]]],
	["Survey classroom",4,"An analysis station, seats for three and a live terminal looking out across the Moon.",
	[["lab",-2.25,-3.,2],["observatory",2.25,-3.,2],["chair",-2.,2.,0],["chair",1.5,2.,0],["chair",2.75,2.,0]],"concourse"],
	["Private apartment",3,"Personal drawer at the foot of the bed. Eat or read under a light you control.",
	[["bunk",-2.25,-3.,2],["lamp",-2.75,-1.75,0],["mess",2.,-2.,0],["recreation",-2.25,3.,0],["plant",2.,3.,0]]],
	["Watch kitchen",3,"Canteen and food growing in one pressure circuit. Serve a harvest directly from one of the trays.",
	[["mess",-2.,-2.,0],["mess",2.,-2.,0],["greenhouse",-2.25,3.25,0],["greenhouse",2.25,3.25,0]],"concourse"]
]

static func design(i:int)->Dictionary:
	var row:Array=ROOMS[i]
	var parts:=[{"kind":row[4] if row.size()>4 else "room","pos":Vector3.ZERO,"yaw":0,"color":0}]
	for f in row[3]:
		parts.append({"kind":f[0],"pos":Vector3(f[1],0.,f[2]),"yaw":f[3],"color":0})
	return {"name":row[0],"parts":parts,"links":[],"outside":[]}

static func index(w,i:int)->int:
	var batch:=design(i)
	for key in w.works.templates.size():
		if w.works.templates[key].parts==batch.parts:return key
	return -1

static func offer(b)->void:
	for i in ROOMS.size():
		var row:Array=ROOMS[i]
		if row[1]>b.w.era() or index(b.w,i)>=0:continue
		b.row("kit/"+str(i),row[0],"Fitted room   ·   %d pieces"%(row[3].size()+1),
			row[2]+" Save this drawing to your library to inspect the parts. Place it where you like.","Save drawing")

static func open(b,i:int)->void:
	var w=b.w
	if w.work.remote or i<0 or i>=ROOMS.size() or w.era()<ROOMS[i][1]:return
	var key:=index(w,i)
	if key<0:
		key=w.works.templates.size()
		w.works.templates.append(design(i))
	b.child("template",{"index":key,"relay":0})

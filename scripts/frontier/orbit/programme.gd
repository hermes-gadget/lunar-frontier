extends RefCounted
## A shared programme aboard Cairn and at the surface planning desk.
## Status reflects live hardware. A fabricated shipment alone cannot
## satisfy a commission that also needs a working service or a crew.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const WORK:=[
	["spine","Extend the pressure spine","construction","plan/spine",
	"Ship two nested frames, two insulated panels, two liners and four wire. Select the open north face by crane, or work within 7.5 m on EVA. Allow 84 m across a future wheel."],
	["utilities","Bring up power and cooling","construction","plan/wing",
	"Fit solar and thermal wings on separate faces. After 480 s of sun the bus runs on cells for 180 s. A typical full yard uses three of each wing. Check the live breakers before expansion."],
	["dock","Add a rack and a second dock","construction","plan/dock",
	"Put a cargo rack on a pressure module. Leave an unobstructed 96 m outward approach to the new dock. Assign it to a second flight from Route."],
	["work","Start the laboratory and workshop","construction","plan/lab",
	"The optical lab suspends glass in gas. The workshop uses hard vacuum to true metal. Give each an open pressure port, cooling and steady power."],
	["production","Float glass and true a spindle","exchange","",
	"Deliver glass, salts and argon to the lab. Draw hollow fibre using helium and resin. Send the fibre, steel, bearings, vacuum foil and an encoder to the workshop. Save two blanks for the wheel and two spindles for the yard."],
	["quarters","Fit quarters and a working farm","construction","plan/habitat",
	"Build both modules, then send meals or produce and air, oxygen or water. The farm can make fresh food in Orbital industry."],
	["wheel","Spin up the habitat wheel","construction","plan/wheel",
	"Mount on the north face of a pressure spine. Allow 42 m on each side. Float to its centre and take a spoke out to a 40 m floor. At 1.92 rpm your boots feel lunar weight."],
	["watch","Support the first resident watch","utilities","watch",
	"Stock three meals and one life-support kit. Call the Garden watch in Utilities, then dispatch an uncrewed freight run. Carry three residents through 120 s of uninterrupted service."],
	["yard","Commission an assembly gantry","construction","plan/gantry",
	"Attach the truss to a spine with 36 × 96 m of clear space beyond it. Leave 9 kW of power and 7.5 kW of cooling for the transfer ship."]
]

static func find(key:String)->Array:
	for x:Array in WORK:
		if x[0]==key:return x
	return []

static func list(o)->Array:
	var s=o.station
	var g=s.life
	var made:Dictionary=o.trade.completed
	var warm:bool=s.has_live("wheel") and g.speed*60./TAU>1.91
	var faults:String=g.shortage()
	var data:=[
		[s.has_live("spine"),"Use the crane or tether from Cairn"],
		[s.has_live("wing") and s.has_live("radiator"),"Fit a solar wing and a thermal wing"],
		[s.has_live("rack") and s.has_live("dock"),"Leave the new collar approach clear"],
		[s.has_live("lab") and s.has_live("workshop"),"Inspect breakers and heat rejection"],
		[made.get("float",0)>0 and made.get("spindle",0)>0,"Blanks %d   /   Spindles %d"%[3*made.get("float",0),made.get("spindle",0)]],
		[s.has_live("habitat") and s.has_live("farm"),"Open berths and grow food"],
		[warm,"%.2f / 1.92 rpm   ·   North of a spine"%(g.speed*60./TAU)],
		[g.crew>=3 and g.supplied>=119.999 and g.stable(),faults if faults else "Call a team in Utilities" if not g.crew and not g.call else "Next freight flight" if not g.crew else "%d residents   /   %d of 120 s"%[g.crew,mini(120,floori(g.supplied))]],
		[s.has_live("gantry"),"Reserve a clear approach to a spine"]]
	var jobs:=[]
	for i:int in WORK.size():
		jobs.append({"title":WORK[i][1],"done":data[i][0],"note":data[i][1],"topic":"cairn/"+WORK[i][0]})
	return jobs

static func populate(b)->void:
	b.heading("Orbital programme","Cairn    /    Commissioning",[],false)
	for job:Dictionary in list(b.w.orbit):
		var task:=find(job.topic.get_slice("/",1))
		var verb:String={"construction":"Design","exchange":"Industry","utilities":"Utilities"}[task[2]]
		b.row(job.topic,job.title,job.note,task[4],verb,"Shuttle service","Online" if job.done else "Open",
			b.OKAY if job.done else b.TEXT,{"unit":b.w.orbit.station.first(task[3].get_slice("/",1)) if task[3] else 1})

static func open(b,key:String)->void:
	var task:=find(key)
	if task.is_empty():return
	var uid:int=b.subject()
	b.child("orbit",{"id":uid,"mode":task[2]})
	for i:int in b.rows.size():
		if b.rows[i].id==task[3]:
			b.choose(i)
			b._reveal()
			break

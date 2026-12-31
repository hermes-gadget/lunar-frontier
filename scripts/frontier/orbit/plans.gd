extends RefCounted
## Cells are twelve metres from centre to centre. Every mount has a
## parent, surveyed face and stable ID. Ports facing the pad's traffic
## lane, a wheel sweep or a complete yard cannot host another module.
const STEP:=12.
const CAP:=64
const REACH:=16
const DIR:=[Vector3i.FORWARD,Vector3i.LEFT,Vector3i.BACK,Vector3i.RIGHT]
const LABEL:=["North","West","South","East"]
const PRESSURE:=["core","spine","gallery","habitat","lab","dock","farm"]
const PROJECTS:=["spine","wing","radiator","rack","dock","lab","workshop","gallery","farm","habitat","wheel","gantry"]
const TITLE:={"core":"Cairn","spine":"Pressure spine","lab":"Optical laboratory","habitat":"Watch quarters",
	"gallery":"Observation gallery","dock":"Docking arm","wing":"Solar wing","rack":"Cargo rack",
	"radiator":"Thermal wing","workshop":"Vacuum workshop","farm":"Hydroponic farm",
	"wheel":"Habitat wheel","gantry":"Assembly gantry"}
const NOTE:={
	"core":"Cabin, storm cell, scrubber, crane and emergency boat. Dock 01 faces south.",
	"spine":"A four-way trunk for power, gas and crew. Keep space north for the wheel.",
	"lab":"Float blanks and draw hollow fibre without gravity bending the hot glass.",
	"habitat":"Four relief berths, a gas recycler and 90 minutes of gas storage per watch.",
	"gallery":"A quiet view of the pole. A second tracking position improves the eclipse forecast.",
	"dock":"Adds an independent cargo collar and a courier exchange. Keep its approach clear.",
	"wing":"A tracking blanket and 1.4 kWh cell. It charges in sunlight and coasts through shadow.",
	"rack":"Adds 32 stack slots, 2,400 kg and 96 fluid units. Passive even during a brownout.",
	"radiator":"Rejects 18 kW of heat. The sheltered side works even in eclipse.",
	"workshop":"True spindles and match lenses in a hard vacuum. Control jobs from the cabin.",
	"farm":"Food for the watch. Harvest fresh shoots from water and nutrient cassettes.",
	"wheel":"A rotating floor with twelve permanent bunks. Fit north of a spine. Leave 84 m clear across the rim.",
	"gantry":"Assemble and launch large spacecraft. Reserve a 36 × 96 m work area beyond the crane."}
const COST:={
	"spine":{"flight_ribs":2,"panel":2,"liner":2,"wire":4},
	"wing":{"wing_fold":2,"truss":2,"servo":1,"cell":3},
	"radiator":{"fin":8,"tube":6,"pump":1,"truss":1},
	"rack":{"flight_ribs":1,"panel":3,"tube":2,"servo":1},
	"dock":{"flight_ribs":3,"docking_port":1,"liner":2,"controller":1},
	"lab":{"flight_ribs":3,"panel":3,"lenses":2,"recirc":1,"life_kit":1},
	"gallery":{"flight_ribs":2,"glass":6,"seal":3,"lenses":2},
	"habitat":{"flight_ribs":3,"recirc":2,"blanket":4,"life_kit":2},
	"workshop":{"flight_ribs":3,"drive_table":2,"controller":1,"truss":2},
	"farm":{"flight_ribs":3,"pump":2,"glass":4,"grow_bed":1},
	"wheel":{"flight_ribs":24,"bearing":12,"truss":16,"recirc":4,"apex_glass":2,"servo":4},
	"gantry":{"flight_ribs":12,"keel":6,"drive_table":3,"vacuum_spindle":2,"truss":10,"controller":2}}
# Operating load in kW electric and rejected heat. The core stays on
# an independent bus so a failed design never disables the return boat.
const DEMAND:={"core":[2.,1.7],"spine":[.45,.38],"wing":[0.,0.],"radiator":[.35,0.],
	"rack":[0.,0.],"dock":[1.8,1.4],"lab":[4.6,4.2],"gallery":[.52,.45],"farm":[5.2,5.],
	"habitat":[2.5,2.3],"workshop":[7.2,6.2],"wheel":[13.,11.4],"gantry":[9.,7.5]}
const ORDER:=["core","wing","rack","spine","radiator","habitat","wheel","farm","dock","gallery","lab","workshop","gantry"]

static func first()->Dictionary:
	return {1:{"kind":"core","cell":Vector3i.ZERO,"face":0,"yaw":0,"parent":0,"enabled":true}}

static func facing(index:int)->Basis:
	return Basis(Vector3.UP,index*PI*.5)

static func location(m:Dictionary)->Transform3D:
	return Transform3D(facing(m.yaw),Vector3(m.cell)*STEP)

static func socket(module:Dictionary,face:int)->Transform3D:
	return Transform3D(facing(posmod(face+2,4)),(Vector3(module.cell)+Vector3(DIR[face])*.5)*STEP)

static func offer(parent:int,anchor:Dictionary,face:int,kind:String)->Dictionary:
	return {"kind":kind,"parent":parent,"face":face,"cell":anchor.cell+DIR[face],
		"yaw":posmod(face+(2 if kind=="dock" else 0),4),"enabled":true}

static func access(m:Dictionary,face:int)->bool:
	if not m.kind in PRESSURE:return false
	return not (m.kind=="core" and face==2 or m.kind=="dock" and face==m.face)

static func envelope(m:Dictionary)->Array[Vector3i]:
	var cells:Array[Vector3i]=[m.cell]
	var f:Vector3i=DIR[m.face]
	match m.kind:
		"wheel":
			for i in range(1,4):
				cells.append(m.cell+Vector3i.RIGHT*i)
				cells.append(m.cell+Vector3i.LEFT*i)
		"gantry":
			var across:=Vector3i(-f.z,0,f.x)
			for i in range(1,9):
				for j in range(-1,2):cells.append(m.cell+f*i+across*j)
		"core","dock":
			for i in range(1,9):
				cells.append(m.cell+(Vector3i.BACK if m.kind=="core" else f)*i)
	return cells

static func footprints(modules:Dictionary)->Dictionary:
	var occupied:={}
	for id:int in modules:
		for cell in envelope(modules[id]):occupied[cell]=id
	return occupied

static func issue(modules:Dictionary,m:Dictionary,occupied:Dictionary)->String:
	if modules.size()>=CAP:return "Station structure at capacity"
	if not m.parent in modules:return "Attach to a pressure module"
	var parent:Dictionary=modules[m.parent]
	if not access(parent,m.face):return "Leave the docking collar clear"
	if m.kind=="wheel" and (m.face!=0 or parent.kind!="spine"):return "Use the north face of a pressure spine"
	if m.kind=="gantry" and parent.kind!="spine":return "Anchor the launch truss on a spine"
	if maxi(absi(m.cell.x),absi(m.cell.z))>REACH:return "Outside the crane service area"
	for p in envelope(m):
		if not p in occupied:continue
		var id:int=occupied[p]
		var user:Dictionary=modules[id]
		var name:String=TITLE[user.kind]+"   %02d"%id
		if p==user.cell:return name+" in the way"
		if user.kind in ["core","dock"]:return "Keep "+name+" approach clear"
		return name+" needs working space"
	return ""

static func id_for(modules:Dictionary,cell:Vector3i)->int:
	for id:int in modules:
		if modules[id].cell==cell:return id
	return 0

static func count(modules:Dictionary,kind:String)->int:
	var n:=0
	for m:Dictionary in modules.values():
		if m.kind==kind:n+=1
	return n

static func valid(modules:Variant,next:int)->bool:
	if not modules is Dictionary or not modules.has(1) or modules.size()>CAP or modules[1]!=first()[1]:return false
	var pending:Array=modules.keys()
	for id in pending:
		if not id is int or id<1 or id>=next:return false
	pending.sort()
	var fitted:=first()
	var occupied:=footprints(fitted)
	for id in pending:
		if id==1:continue
		var m=modules[id]
		if not m is Dictionary or not m.get("kind") in PROJECTS or not m.get("enabled") is bool:return false
		if not m.get("face") is int or m.face<0 or m.face>3:return false
		if not m.get("parent") is int or not m.parent in fitted:return false
		var expected:=offer(m.parent,fitted[m.parent],m.face,m.kind)
		expected.enabled=m.enabled
		if expected!=m or issue(fitted,m,occupied):return false
		if m.kind in ["wheel","gantry"] and count(fitted,m.kind):return false
		if m.kind=="dock" and count(fitted,"dock")>=15:return false
		fitted[id]=m
		for p in envelope(m):occupied[p]=id
	return true

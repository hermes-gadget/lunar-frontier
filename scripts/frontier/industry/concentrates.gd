extends RefCounted
## Calibration is permanent. Every working batch still takes real local
## feed and has to clear its residue before the next one can start.
const ASSAYS:={
	"ice":["Desorb polar regolith","purifier",3,86.,{"basalt":16},1],
	"ilmenite":["Heavy fraction separation","foundry",4,53.,{"ore":4,"basalt":4},2],
	"sulphur":["Regolith sulphur recovery","reclaimer",4,61.,{"basalt":5,"silica":2},2],
	"nickel":["Magnetic nickel concentrate","foundry",5,69.,{"ore":7,"basalt":3},2],
	"zircon":["Dense glass flotation","reclaimer",5,81.,{"silica":7,"basalt":3,"water":1},2]}
const LABELS:={"ice":"Ice","ilmenite":"Ilmenite","sulphur":"Sulphur","nickel":"Nickel","zircon":"Zircon"}

static func valid(state:Dictionary)->bool:
	if not state.career.get("counts",{}) is Dictionary:return false
	var learned:Variant=state.industry.get("learned",{})
	if not learned is Dictionary:return false
	var counts:Dictionary=state.career.get("counts",{})
	if not state.geography.get("graded",false) is bool:return false
	for key:String in ASSAYS:
		var taken:Variant=counts.get("sampled_"+key,0)
		var taught:Variant=counts.get("assayed_"+key,0)
		if not taken is int or taken not in [0,1] or not taught is int or taught not in [0,1] or taught>taken:return false
		if not is_same(learned.get("assay_"+key,false),taught==1):return false
	return true

static func populate(c)->void:
	c.item("tailing","Sorted tailings",9.,"refractory")
	for key:String in ASSAYS:
		var sample:="core_"+key
		c.item(sample,LABELS[key]+" core",3.5,"field")
		var assay:Array=ASSAYS[key]
		var name:="assay_"+key
		var outputs:={key:assay[5]}
		outputs.tailing=12 if key=="ice" else 2
		c.process(name,assay[1],assay[2],assay[3],assay[4],outputs,assay[0],true,{"ice":2.4,"zircon":2.3}.get(key,1.43))
		c.recipes[name].expedition=true
		c.recipes[name].calibration=key
	c.process("waste_screen","reclaimer",4,11.,{"mineral_fines":9},{"tailing":1},"Sort recovered mineral fines")
	c.process("slag_brick","reclaimer",4,17.,{"tailing":3},{"tiles":5},"Press tailings into tiles")
	c.process("slag_fibre","foundry",4,23.,{"tailing":4,"silica":1},{"glass":4},"Recast waste glass")

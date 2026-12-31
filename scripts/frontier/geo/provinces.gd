extends RefCounted
## A grade changes the duty interval, not the parcel mass or electrical
## demand of the head. Each row follows the printed surface survey.
const GRADE:=[
	[100,100,100,90,85,90],
	[90,95,135,80,110,120],
	[85,100,110,165,75,100],
	[140,130,100,85,165,80],
	[100,90,130,110,95,150]]
const DEEP:=[
	["zircon",135,"Polar chart glass"],
	["zircon",165,"Highland pegmatite"],
	["nickel",125,"Buried ejecta"],
	["nickel",155,"South rim breccia"],
	["nickel",95,"Basement intrusion"],
	["zircon",90,"Impact lens"]]
const FOCUS:=[
	["Landing Bench","Factory terraces","Level shelves and balanced starter seams. Reserve a clear approach to the valley for freight."],
	["Meridian Ridge","Power and optics","Bright high ground above the valleys. Silica for collector mirrors, with a long descent for bulk ice."],
	["Frost Basin","Water works","High-grade ice for propellant and cooling. Bring power to the cold floor from the rim."],
	["Tycho Scar","Heavy metals","Rich iron, basalt and ilmenite. Build a smelting yard beneath the impact cliffs."],
	["Hollow Highlands","Deep research","Work the sulphur shelves. Carry core samples through the skylights or open a railway to the western vault."]]

static func restore_grades(w)->void:
	# Reconcile the cached duty interval with the authored terrain after
	# load. A move, a machine copy or a legacy stock card cannot add yield.
	for id in w.net.machines:
		var m:Dictionary=w.net.machines[id]
		if m.kind not in ["bore","digger"]:continue
		var pct:=grade(w,w.works.sites.get(id,{}))
		if pct==100:m.erase("grade")
		else:m.grade=pct

static func deposit(key:String,top:Dictionary)->Dictionary:
	if not top:return {}
	var best:Dictionary=top.get(key,{})
	return best if best.get("kind")=="seam" else {}

static func grade(w,record:Dictionary)->int:
	if not record.has("seam") or not w.get("geo") or not w.geo.get("survey"):return 100
	return deposit(record.seam,w.geo.survey.catalog).get("grade",100)

static func phrase(percent:int)->String:
	if percent==100:return "Standard grade"
	return ("Rich" if percent>100 else "Lean")+"   ·   %d%%"%percent

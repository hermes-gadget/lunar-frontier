extends SceneTree
## Headless FORMAT 2 migration and independent shortcuts. Live input and
## the archive round trip are exercised in named_hotbars.gd.
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
var checks:=0
var failures:=0

func check(condition:bool,what:String)->void:
	checks+=1
	if condition:return
	failures+=1
	printerr("FAIL ",what)

func _initialize():
	var pilot:=Pilot.new()
	var old:=pilot.snapshot()
	old.erase("hotbars")
	old.hotbar={0:"battery",3:"deck"}
	check(Pilot.valid(old),"Pre-hotbar-group save")
	pilot.restore(old)
	check(pilot.bars.active==0 and pilot.hotbar==old.hotbar,"Initial bar inherits all shortcuts")
	check(pilot.bars.rename("   Site A  ",0)=="" and pilot.bars.names[0]=="Site A","Trim edges")
	for bad in ["","    ","site a","A\nB","12345678901234567"]:
		check(not pilot.bars.rename(bad,1).is_empty() and pilot.bars.names[1]=="Structures","Invalid name preserves old value")
	pilot.bars.select(-1)
	check(pilot.bars.active==3 and pilot.hotbar.is_empty(),"Reverse wrap to clean bar")
	pilot.hotbar[0]="depot"
	pilot.bars.select(4)
	check(pilot.hotbar==old.hotbar,"Separate assignments")
	for i in 4:
		pilot.bars.select(i)
		pilot.hotbar[2]="solar" if i%2==0 else "mast"
		check(pilot.bars.rename("Bench "+str(i),i)=="","Name each bar")
	pilot.bars.select(2)
	var save:=pilot.snapshot()
	check(Pilot.valid(save) and save.hotbar==pilot.hotbar,"Old readers see the active bar")
	check(not save.hotbars.other.has(2) and save.hotbars.other.size()==3,"One saved copy per bar")
	pilot.hotbar.erase(2)
	pilot.bars.names[0]="Changed"
	pilot.bars.slots[0].clear()
	check(save.hotbar.has(2) and save.hotbars.names[0]=="Bench 0" and save.hotbars.other[0].has(0),"Snapshot is independent")
	pilot.restore(save)
	check(pilot.snapshot()==save,"Reload identical pilot state")
	pilot.bars.select(0)
	pilot.hotbar.erase(0)
	check(save.hotbars.other[0].has(0) and old.hotbar[0]=="battery","No aliases into either save")
	pilot.recover()
	check(pilot.bars.names[0]=="Bench 0" and pilot.hotbar.has(3),"Rescue retains shortcuts")
	for pair in [["active",-1],["active",4],["active","0"],["other",{2:{}}],["other",{4:{}}],["other",[]],
		["other",{0:{-1:"frame"}}],["other",{1:{"bad":"bad"}}],["other",{1:{0:123}}],["other",{1:{0:""}}],
		["names",[]],["names",["A","a","B","C"]],["names",["A","B","C"," "]],["names",[null,"B","C","D"]]]:
		var corrupt:=save.duplicate(true)
		corrupt.hotbars[pair[0]]=pair[1]
		check(not Pilot.valid(corrupt),"Reject corrupt "+str(pair[0]))
	for row in [null,[],{10:"hearth"},{0:true},{1:""}]:
		var corrupt:=old.duplicate(true)
		corrupt.hotbar=row
		check(not Pilot.valid(corrupt),"Reject invalid active slots")
	pilot.restore(old)
	check(pilot.bars.names==Pilot.Bars.DEFAULTS and pilot.hotbar==old.hotbar,"Legacy restore resets bar names")
	check(pilot.snapshot().hotbars.other.is_empty(),"Older saves cannot inherit a previous colony's shortcuts")
	old.erase("hotbar")
	pilot.restore(old)
	check(Pilot.valid(old) and pilot.hotbar.is_empty(),"Absent old field starts empty")
	print("Named hotbars   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)

extends SceneTree
## In shadow, an 8 kW electrolyser needs two live 6 kW banks.
const Net:=preload("res://scripts/frontier/industry/network.gd")
var n:=Net.new()
var count:=0
var errors:=0

func check(ok:bool,what:String):
	count+=1
	if not ok:
		errors+=1
		push_error(what)

func inspect(cause:String)->Dictionary:
	n.step(.5,0.)
	var bus:Dictionary=n.grid.networks[n.machines[37].bus]
	var before:Dictionary=n.snapshot().duplicate(true)
	var d:Dictionary=n.grid.recovery(n,bus)
	check(d.cause==cause,"Expected "+cause+", got "+str(d))
	check(n.snapshot()==before,"Forecast cannot draw charge or reroute power")
	return d

func _init():
	n.consumer(5,Vector3.LEFT*4.,.38,0)
	n.consumer(37,Vector3.RIGHT*6.,8.,2)
	n.add(26,"battery",Vector3.ZERO,0.)
	n.machines[26].charge=1.13
	n.add(40,"battery",Vector3.RIGHT*12.,0.)
	n.add(30,"battery",Vector3.RIGHT*90.,0.)
	check(n.wire(101,"power",5,26)=="" and n.wire(102,"power",26,37)=="","Connect priority loads")
	var a:=inspect("capacity")
	check(a.bank==0 and a.rating==6. and n.machines[5].powered,"Unwired banks cannot help")
	check(n.wire(103,"power",37,40)=="","Attach empty second bank")
	var b:=inspect("cell")
	check(b.bank==40 and b.rating==12. and b.capacity==2.8,"Identify local empty bank")
	check(b.draw>.38 and b.draw<.39 and b.margin< -2.38,"Actual draw and losses, not theoretical output")
	check("040" in n.grid.interruption(n,37) and "P2" in b.shed,"Stop reason and shed priority")
	n.machines[40].enabled=false
	inspect("offline")
	n.machines[40].enabled=true
	n.links[103].limit=1.
	inspect("cable")
	n.links[103].limit=24.
	n.machines[40].charge=n.grid.STORAGE.battery[3]
	var c:=inspect("")
	check(c.draw>8.38 and c.margin>3. and c.stored<2.07,"Charging restores service, pays actual losses")
	n.consumer(37,Vector3.RIGHT*6.,13.,2)
	n.machines[40].charge=0.
	inspect("capacity")
	print("Reserve bank   ",count," checks   ",errors," failures")
	quit(int(errors>0))

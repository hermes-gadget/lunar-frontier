extends "res://tests/frontier/shop_floor.gd"
const Regional:=Net.Grid.Plant
const Rig:=preload("res://scripts/frontier/industry/utility_art.gd")
var blocked:=false

func cable(n:Net,uid:int,a:int,b:int)->void:
	var err:=n.wire(uid,"power",a,b)
	verify(err.is_empty(),"Cable %d   %s"%[uid,err])

func plant()->void:
	var n:=Net.new()
	verify(n.add(1,"solar_tower",Vector3.ZERO,0.),"Tower")
	for i in 18:
		var pos:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18.)*80.
		verify(n.add(i+2,"heliostat",pos,0.),"Field")
		cable(n,200+i,1,i+2)
	n.step(.5)
	var peak:float=n.machines[1].generation
	verify(peak>160. and peak<=176. and n.machines[1].modules==16,"Limit of 16 mirrors, 176 kW   "+str(peak))
	n.step(.5,.5)
	verify(is_equal_approx(n.machines[1].generation,peak*.5),"Half shade")
	verify(is_zero_approx(n.forecast(1).get("loss",0.)),"No fictitious load")
	n.terrain_blocked=func(_a,_b,_step):return true
	n.step(6.)
	verify(n.machines[1].generation==0.,"Occluded mirrors")
	n.terrain_blocked=Callable()
	n.step(6.)
	verify(n.machines[1].generation==peak,"Restore path")
	n.step(.5,0.)
	verify(n.machines[1].generation==0.,"No night generation")
	var m:=Net.new()
	verify(m.add(1,"reactor_hall",Vector3.ZERO,0.),"Hall")
	m.step(.5)
	verify(m.machines[1].generation==0.,"Hall alone does not create power")
	for i in 5:
		m.add(2+i,"reactor_pod",Vector3.LEFT.rotated(Vector3.UP,TAU*i/5.)*21.,0.)
		cable(m,200+i,1,2+i)
	m.step(.5)
	verify(m.machines[1].generation==192. and m.machines[1].modules==4,"Thermal cores rated")
	m.step(9.)
	verify(m.machines[1].tripped and not m.machines[1].powered,"Insufficient rejection trips the set")
	for i in 5:
		m.add(7+i,"radiator",Vector3.LEFT.rotated(Vector3.UP,TAU*i/5.)*46.,0.)
		cable(m,220+i,1,7+i)
	m.step(245.)
	verify(m.machines[1].generation==192. and m.machines[1].heat<46.,"Cooled hall recovers   "+str(m.machines[1].heat))
	var saved:=m.snapshot()
	var copy:=Net.new()
	verify(copy.restore(saved),"Restore plant")
	copy.step(.5)
	verify(copy.machines[1].generation==192.,"Core ownership stable")

func microwave()->void:
	var n:=Net.new()
	n.terrain_blocked=func(_a,_b,_step):return blocked
	for unit in [[1,"solar",0.],[2,"beam_dish",12.],[3,"rectenna",2350.],[4,"rectenna",7400.]]:
		verify(n.add(unit[0],unit[1],Vector3(unit[2],0.,0.),0.),"Line-of-sight "+unit[1])
	n.consumer(5,Vector3(2362,0,0),2.)
	cable(n,100,1,2)
	cable(n,101,3,5)
	n.step(.5)
	verify(Regional.pair(n,2,4)!="","Reject beyond horizon")
	blocked=true
	verify(Regional.pair(n,2,3)!="","Respect blocking terrain")
	blocked=false
	verify(Regional.pair(n,2,3)=="","Valid path")
	n.step(.5)
	var m:Dictionary=n.machines[2]
	var r:Dictionary=n.machines[3]
	verify(not n.machines[5].powered and r.link_kj>0.,"The receiver cannot spend a future packet")
	n.step(46.)
	verify(n.machines[5].powered,"Remote load served")
	verify(is_equal_approx(m.sent_kj,m.network_loss_kj+r.received_kj),"Free-space loss charged")
	verify(is_equal_approx(r.received_kj,r.link_kj+r.supplied_kj),"Buffer well accounted")
	verify(m.sent_kj<=46.5*4.6 and m.network_loss_kj>0.,"All power has an origin")
	var snap:=n.snapshot()
	var copy:=Net.new()
	verify(copy.restore(snap) and copy.machines[2].target==3,"Saved aim")
	copy.step(1.)
	verify(copy.machines[5].powered,"Re-acquire on load")
	copy.remove(3)
	verify(not copy.machines[2].has("target") and Net.new().restore(copy.snapshot()),"Clear removed receiver")
	snap.machines[3].link_kj=Regional.BUFFER+.01
	verify(not Net.new().restore(snap),"Reject invented energy")
	blocked=true
	n.step(6.)
	var paid:float=m.sent_kj
	n.step(94.)
	verify(m.sent_kj==paid and not n.machines[5].powered,"Shut down after ridge obstruction")
	blocked=false
	n.step(8.)
	verify(n.machines[5].powered,"Reacquire after excavation")
	n.machines[1].enabled=false
	n.step(80.)
	verify(not n.machines[5].powered,"Sustained outage is real")

func hot_loop()->void:
	var n:=line("district_heat")
	n.consumer(5,Vector3(0,0,15),3.)
	n.machines[5].site_kind="air_plant"
	cable(n,220,1,5)
	var m:Dictionary=n.machines[2]
	verify(n.deposit(2,"warm_water",1)==1,"Cold control")
	n.step(12.)
	verify(m.hot_kj==0. and m.heat_kw==0.,"Manually carried water provides no heat")
	n.withdraw(2,"water",1)
	n.deposit(2,"warm_water",1)
	Net.Heat.receive(m,62.)
	n.step(11.)
	verify(m.stock.get("water",0)==1 and m.heat_kw>.5,"Return one cooled parcel and heat room")
	verify(n.machines[5].served_last<2.2 and n.machines[5].served_last>=2.09,"Offset only space heating")
	verify(m.hot_kj+m.heating_kj+m.heat_leak_kj+m.rejected_kj<=62.0001,"All heat accounted")
	var old:float=m.heating_kj
	n.unwire(220)
	n.step(10.)
	verify(m.heating_kj==old,"No heat donation to disconnected circuits")
	cable(n,220,1,5)
	n.step(90.)
	verify(is_zero_approx(m.heat_kw) and n.machines[5].served_last>2.99,"Stored heat exhausted")

func isolation()->void:
	var n:=Net.new()
	for s in [[1,"fission",0.],[2,"substation",20.],[3,"substation",2110.],[4,"fission",2160.],[5,"radiator",6.],[6,"radiator",2166.]]:
		n.add(s[0],s[1],Vector3(s[2],0,0),0.)
	n.consumer(7,Vector3(2130,0,0),3.)
	cable(n,201,1,2)
	cable(n,202,2,3)
	cable(n,203,1,5)
	cable(n,204,4,6)
	cable(n,205,3,7)
	n.step(4.)
	verify(n.machines[7].powered and n.links[202].loss>0. and n.links[202].flow>3.,"Primary supply pays long line losses")
	n.machines[7].demand=28.
	verify(Regional.set_limit(n,2,24),"Set feeder limit")
	n.step(.5)
	verify(not n.machines[7].powered and n.links[202].flow==0.,"Roll back unsatisfied claim")
	n.machines[7].demand=3.
	cable(n,206,4,7)
	n.machines[2].enabled=false
	n.step(120.)
	verify(n.machines[7].powered and n.links[206].flow>3. and n.links[202].flow==0.,"Town switches to independent source")
	verify(n.machines[1].bus!=n.machines[7].bus,"Switch isolates primary")
	n.machines[2].enabled=true
	n.step(.5)
	verify(n.machines[1].bus==n.machines[7].bus,"Normal operation restored")
	verify(not Regional.set_limit(n,2,3000000),"Reject unsupported breaker")

func drawings()->void:
	var n:=Net.new()
	var t:=Kit.new()
	for kind in Regional.KINDS:
		verify(n.add(n.machines.size()+1,kind,Vector3.ZERO,0.),"Plant registration")
		var node:=Rig.new()
		var m:Dictionary=n.machines[n.machines.size()]
		node.build(t,m,false)
		node.sample(m,Vector3.UP,Vector3.FORWARD,43.)
		verify(node.find_children("*","CollisionShape3D",true,false).size()>0,"Physical equipment "+kind)
		node.free()
		var preview:=Rig.new()
		preview.build(t,{"kind":kind,"size":m.size},true)
		verify(not preview.light.visible,"Unpowered catalogue model "+kind)
		if kind in ["heliostat","rectenna","beam_dish"]:
			verify(not preview.carrier.basis.is_equal_approx(Basis.IDENTITY),"Tracker aimed in preview "+kind)
		if kind=="solar_tower":
			preview.sample({"powered":true,"generation":1.},Vector3.UP,Vector3.UP,0.)
			verify(preview.light.visible,"Generating tower lit")
			preview.sample({"powered":true},Vector3.UP,Vector3.UP,0.)
			verify(not preview.light.visible,"No generation reading leaves tower dark")
		preview.free()
		for key in n.cards[kind].cost:
			var ok:=false
			for r in n.recipes.values():
				if not r.alternate and r.outputs.has(key) and r.era<=n.cards[kind].era:ok=true
			verify(ok,"Constructible "+kind+" "+key)

func _initialize()->void:
	drawings()
	plant()
	microwave()
	hot_loop()
	isolation()
	print("District utility   ",checks," checks   ",failed," failures")
	quit(int(failed>0))

extends SceneTree
## Dispatch contracts and a repeatable cost probe. Synthetic cable lengths
## isolate the electrical solver from the terrain and construction tools.
const Net=preload("res://scripts/frontier/industry/network.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func unit(n:Net,id:int,kind:String,kw:=0.,priority:=2)->Dictionary:
	n.add(id,kind,Vector3(id,0,0),0.)
	var m:Dictionary=n.machines[id]
	m.kw=kw
	m.priority=priority
	return m

func wire(n:Net,id:int,a:int,b:int,loss:=0.,limit:=60.)->void:
	n.links[id]={"kind":"power","id":id,"a":a,"b":b,"enabled":true,"limit":limit,
		"loss":loss,"flow":0.,"status":""}
	n.revision+=1

func diamond()->void:
	var n:=Net.new()
	var load:=unit(n,100,"press",7.2,0)
	var breaker:=unit(n,11,"pylon")
	unit(n,10,"pylon")
	unit(n,20,"solar")
	unit(n,21,"fission")
	unit(n,30,"battery").charge=1.4
	# Same hop count. The first inserted branch wins even though it
	# has the higher ID and incurs the greater loss. Storage is closer.
	wire(n,201,11,100,.1)
	wire(n,202,100,10,.01)
	wire(n,203,21,11,.2)
	wire(n,204,10,21,.01)
	wire(n,205,10,20)
	wire(n,206,30,100)
	for i in 2:
		n.grid.evaluate(n,.5,1.)
		var bus:Dictionary=n.grid.networks[load.bus]
		check(load.powered and is_equal_approx(n.links[201].flow,10.),"Equal-hop priority")
		check(n.links[203].flow==n.links[201].flow and is_equal_approx(bus.loss,2.8),"Compounded loss")
		check(n.links[202].flow==0. and n.links[206].flow==0.,"Generation before banks")
	breaker.enabled=false
	check(n.grid.forecast(n,100,10.,1.).is_empty(),"Breaker invalidates cached path")
	n.grid.evaluate(n,.5,1.)
	check(n.links[201].status=="Isolated" and is_equal_approx(n.links[204].flow,7.2/.9801),"Route around offline pylon")
	n.links[201].enabled=false
	check(not n.grid.forecast(n,100,10.,1.).is_empty(),"Already isolated link leaves topology intact")
	n.links[204].enabled=false
	n.grid.evaluate(n,.5,1.)
	check(load.powered and n.links[206].flow>0. and n.links[205].flow==4.6,"Alternate feed and partial bank draw")

func branch()->void:
	var n:=Net.new()
	unit(n,1,"fission")
	unit(n,2,"pylon")
	unit(n,3,"pylon")
	var first:=unit(n,8,"press",7.,0)
	var last:=unit(n,4,"press",3.,1)
	wire(n,200,2,1,0.,6.)
	wire(n,201,2,3)
	wire(n,202,3,8)
	wire(n,203,4,3)
	n.grid.evaluate(n,.5,1.)
	var bus:Dictionary=n.grid.networks[first.bus]
	check(not first.powered and last.powered and bus.shortfall[8]==1.,"Failed claim leaves room for lower priority")
	check(n.links[200].flow==3. and n.links[202].flow==0. and bus.loss==0.,"No charge for rollback")
	first.kw=4.
	last.priority=0
	n.grid.evaluate(n,.5,1.)
	check(not first.powered and last.powered and first.bus==4,"Stable machine ID breaks priority tie")
	last.priority=2
	n.grid.evaluate(n,.5,1.)
	check(first.powered and not last.powered and n.links[200].flow==4.,"Live priority change")
	wire(n,204,1,4)
	n.grid.evaluate(n,.5,1.)
	check(first.powered and last.powered and n.links[204].flow==3.,"New path replaces cached branch")

func iris()->void:
	var n:=Net.new()
	var panel:=unit(n,1,"iris")
	panel.charge=1.2
	var load:=unit(n,2,"press",16.8)
	wire(n,200,2,1)
	n.grid.evaluate(n,.5,1.)
	check(load.powered and panel.generation==16. and is_equal_approx(n.grid.bank_draw(1),.8),"Iris generator and store are distinct offers")
	load.kw=1.
	n.grid.evaluate(n,.5,.5)
	check(n.links[200].flow==1. and n.grid.networks[1].bank_in==7.,"Iris charges itself without transport loss")

func resume()->void:
	# Use real routed cable profiles and the normal archive representation.
	# Dispatch on the unbroken network must match cold path reconstruction.
	var live:=Net.new()
	var loaded:=Net.new()
	live.add(1,"fission",Vector3.ZERO,0.)
	live.add(2,"pylon",Vector3(16,0,0),0.)
	live.add(3,"tracking",Vector3(0,0,16),0.)
	live.consumer(4,Vector3(32,0,0),12.5,0)
	live.add(5,"battery",Vector3(16,0,-16),0.)
	live.consumer(6,Vector3(-16,0,0),34.,2)
	live.consumer(7,Vector3(0,0,-16),3.,3)
	live.machines[5].charge=.05
	for pair in [[1,2],[2,4],[1,3],[5,2],[1,6],[1,7]]:
		check(live.wire(10+live.links.size(),"power",pair[0],pair[1])=="","Wire resume test")
	live.step(.5,0.)
	check(not live.machines[6].powered and live.machines[7].powered,"Return a split claim on insufficient generation")
	check(loaded.restore(live.snapshot()),"Restore real lines")
	for i in 12:
		for n in [live,loaded]:
			n.machines[2].enabled=i not in [3,4]
			n.machines[6].priority=0 if i>7 else 2
			n.step(.5,float(i%3)*.5)
		check(live.snapshot()==loaded.snapshot() and live.grid.networks==loaded.grid.networks,"Cold dispatch divergence on step "+str(i))

func circuit(size:int,looped:bool)->Net:
	var n:=Net.new()
	for i in range(1,size+1):
		var k:String=["fission","solar","battery","iris","fuel_cell","thermal","pylon","radiator"][(i-1)%8] if i<=8 else "press"
		var m:=unit(n,i,k,.5+float(i%9) if i>=8 else 0.,i%4)
		if k in n.grid.STORAGE:m.charge=.002
		if k=="fuel_cell":m.stock={"hydrogen":3,"oxygen":2}
		if i>1:wire(n,1000+i,i/2,i,float(i%5)*.023,3.+float(i%7))
	if looped:
		for i in range(11,size,3):wire(n,2000+i,i,i-5,.018,12.)
	return n

func trace(path:String)->void:
	# Optional binary trace for byte-wise comparison between two checkouts.
	# No game data is involved. Include every offer, charge, wire and order.
	var file:=FileAccess.open(path,FileAccess.WRITE)
	for looped in [false,true]:
		var n:=circuit(64,looped)
		n.consumer(65,Vector3.UP*5.,.33,0)
		wire(n,1065,65,1,.003)
		n.grid.backup_need[65]=2.7
		for step in 72:
			n.clock=1820.+step*2.
			n.machines[7].enabled=step%11>1
			n.machines[2].commissioned=step%14>1
			n.machines[5].tripped=step%19>2
			n.machines[10].priority=(step/13)%4
			n.links[1004].enabled=step%17>2
			n.grid.dock(3,.18,step%3==1)
			n.grid.evaluate(n,.5,float(step%5)*.25)
			var state:=[n.grid.networks,n.grid.shore_kw,n.grid.shore_kwh,n.grid.backup_need,n.grid.backup_kj]
			for m in n.machines.values():
				state.append([m.id,m.bus,m.powered,m.generation,m.charge,m.stock,m.fuel,n.grid.bank_draw(m.id)])
			for line in n.links.values():state.append([line.id,line.flow,line.status])
			file.store_var(state)
	file.close()

func probe()->void:
	for shape in ["tree","mesh","yards"]:
		var n:=Net.new()
		if shape=="yards":
			for i in 2000:
				var kind:String=["fission","tracking","battery","radiator"][i%20] if i%20<4 else "press"
				unit(n,i+1,kind,1.9 if i%20>=3 else 0.,i%4)
				if i%20:wire(n,i+10000,i+1,i-i%20+1,.004)
		else:n=circuit(160,shape=="mesh")
		var times:=[]
		for i in 51:
			var before:=Time.get_ticks_usec()
			n.grid.evaluate(n,.5,1.)
			times.append(Time.get_ticks_usec()-before)
		var first:int=times.pop_front()
		times.sort()
		print("GRID PROBE   ",shape,"   first ",first," us   median ",times[24]," us")

func _initialize()->void:
	diamond()
	branch()
	iris()
	resume()
	if "--probe" in OS.get_cmdline_user_args():probe()
	if "--trace" in OS.get_cmdline_user_args():
		var profile:=OS.get_environment("LF_PROFILE")
		if profile.begins_with("/tmp/lf-") and profile==profile.simplify_path():trace(profile.path_join("grid.trace"))
		else:check(false,"Trace requires an isolated LF_PROFILE")
	print("GRID COST   %d checks   %d failed"%[checks,failures])
	quit(int(failures>0))

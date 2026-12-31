extends SceneTree
const Net:=preload("res://scripts/frontier/industry/network.gd")
const Holds:=Net.Holds
var failures:=0
var checks:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func _initialize()->void:
	var n:=Net.new()
	var test_items:={"shield":{"fluid":false,"kg":25.,"group":"cast"}}
	expect(not Holds.valid_stock(test_items,"cargo_bay",{"shield":120}),"Bay rejects 3 t")
	expect(Holds.fits(test_items,{"shield":120},32,9600.),"Wagon accepts the same 3 t")
	expect(not Holds.fits(test_items,{"shield":161},32,9600.),"Wagon limited to 32 stacks")
	for kind:String in Holds.SLOTS:
		var id:=n.machines.size()+1
		expect(n.add(id,kind,Vector3.RIGHT*10.*id,0.),kind)
		expect(n.has_port(id,"belt",false)==(id!=1) and n.has_port(id,"belt",true)==(id!=1),"Conveyor fittings "+kind)
		expect(not n.has_port(id,"pipe",false) and n.deposit(id,"water",1)==0,"Dry goods only")
		expect(n.deposit(id,"frost",99)==0,"Lens is a location")
	var crate:Dictionary=n.machines[1]
	expect(n.deposit(1,"ore",139)==139,"Seven cells")
	expect(n.deliver_manual(1,"wire",51)==50,"Partial wire stack")
	expect(n.deliver_manual(1,"ore",12)==1 and not n.deposit(1,"soil",1),"Complete existing stack")
	expect(n.deposit(1,"tiles",1)==0 and n.withdraw(1,"ore",20)==20 and n.deposit(1,"tiles",3)==3,"Reclaim a slot")
	expect(Holds.cells(n.items,crate.stock).size()==8,"Inventory grid agrees")
	expect(n.deposit(4,"ore",500)==137 and n.manual_space(4,"frame")==0,"A 1,100 kg container cannot be overloaded")
	expect(n.deposit(5,"ore",501)==300 and n.deposit(5,"wire",1)==0,"Cargo bay mass")
	expect(n.set_limit(2,"frame",42) and n.deposit(2,"frame",52)==42,"Quota")
	expect(n.wire(9,"belt",2,3,"frame")=="","Storage to warehouse")
	expect(n.wire(10,"belt",3,4,"ore")=="","Warehouse to crate")
	n.machines[4].box_id=0
	expect(n.manual_space(4,"wire")==0 and not Net.new().restore(n.snapshot()),"No stock without physical housing")
	n.machines[4].box_id=4
	expect(Net.new().restore(n.snapshot()),"Restore mixed holds")
	var invalid:=n.snapshot()
	invalid.machines[5].stock.ore+=1
	expect(not Net.new().restore(invalid),"Reject overload on resume")
	var bad:=n.snapshot()
	bad.machines[2].stock.ore=481
	expect(not Net.new().restore(bad),"Reject excess stacks")
	expect(n.deposit(3,"ore",20*47)==20*47,"Leave one slot")
	n.freight_claims=func():return {3:{"frame":3}}
	expect(n.manual_space(3,"wire")==0 and n.manual_space(3,"frame")==17,"Reserve distinct stacks for incoming freight")
	n.freight_claims=Callable()
	n.machines[2].powered=true
	n.machines[3].powered=true
	n.step(0.)
	n._index()
	n.links[9].credit=1.
	n._send(n.machines[2],[n.links[9]])
	expect(n.links[9].packets.size()==1,"Conveyor picks one parcel")
	n.links[9].enabled=false
	expect(n.manual_space(3,"wire")==0 and Holds.ledger(n,3).incoming==1,"Paused belts still have reserved cells")
	n.links[9].enabled=true
	n.set_limit(3,"frame",0)
	n.clock+=60.
	n._arrive(n.machines[3],[n.links[9]])
	expect(n.machines[3].stock.get("frame")==1,"Quota edits preserve parcels in flight")
	for key in n.book.FLUIDS:
		if key=="warm_water":continue
		var pack:Dictionary=n.recipes["bottled_"+key]
		var unpack:Dictionary=n.recipes["open_"+key]
		expect(pack.inputs==unpack.outputs and unpack.inputs==pack.outputs and pack.inputs.drum==1,"Recover drum "+key)
	var rig_type:=preload("res://scripts/frontier/industry/hold_art.gd")
	var tools:=preload("res://scripts/frontier/industry/fittings.gd").new()
	for m:Dictionary in n.machines.values():
		var art:=rig_type.new()
		art.build(tools,m,n.items,false)
		expect(art.gates.size()==(0 if m.kind=="field_crate" else 2),"Directional gate pair")
		expect(art.shell.visible and art.body!=null,"Collision present")
		if m.kind=="cradle":
			m.box_id=0
			art.sample(m)
			expect(not art.shell.visible,"Lift off")
		art.free()
	line()
	print("Storage   ",checks," checks   ",failures," failures")
	quit(int(failures>0))

func line()->void:
	var n:=Net.new()
	for kind in ["digger","store","press","cargo_bay","solar","solar"]:
		var id:=n.machines.size()+1
		expect(n.add(id,kind,Vector3(8.*id,0,0),0.,"ore" if id==1 else ""),"Mount "+kind)
	expect(n.configure(3,"press")=="","Frame tooling")
	for id in [1,2,3,4,6]:expect(n.wire(10+id,"power",5,id)=="","Connect power "+str(id))
	for id in 3:expect(n.wire(20+id,"belt",id+1,id+2)=="","Connect belt "+str(id))
	n.step(120.)
	var before:int=n.machines[4].stock.get("frame",0)
	var other:=Net.new()
	expect(other.restore(n.snapshot()),"Restore loaded belts")
	n.step(240.)
	other.step(240.)
	var made:int=n.machines[4].stock.get("frame",0)-before
	print("Frames reaching cargo bay in 4 minutes: ",made)
	expect(made>=29 and n.machines[4].stock==other.machines[4].stock,"Continuous line beats suit rate across reload")
	n.machines[2].release=false
	n.step(90.)
	expect(n.machines[2].stock.get("ore",0)>5,"Isolate belt outlet")
	n.machines[2].release=true
	n.step(90.)
	expect(n.machines[4].stock.frame>before+made,"Resume line")

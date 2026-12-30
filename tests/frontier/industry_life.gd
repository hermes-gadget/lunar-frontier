extends SceneTree
## Real shared GLBs and site state, no campaign profile or wall clock.
const View:=preload("res://scripts/frontier/industry/view.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Chips:=View.Cuttings
var _failed:=0


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	if ok:return
	_failed+=1
	push_error(label)


func _run()->void:
	var net:=Network.new()
	var view:=View.new()
	root.add_child(view)
	net.add(1,"assembler",Vector3.ZERO,.67)
	net.add(2,"assembler",Vector3(6,0,0),0.)
	net.add(3,"digger",Vector3(-6,0,0),0.,"ice")
	var m:Dictionary=net.machines[1]
	m.recipe="truss"
	m.shaft=1200.
	m.progress=.53
	m.powered=true
	m.running=true
	var before:=net.snapshot()
	var eye:=Vector3(0,1.55,-3.4)
	view.setup(net,2)
	view.set_particles(4)
	view.refresh(eye)
	var bank:=view._cuttings
	var rig:View.Plant=view.stations[1].rig
	var twin:View.Plant=view.stations[2].rig
	check(rig.get_meta(&"wear_step")>30 and twin.get_meta(&"wear_step")==0,"Usage belongs to the installation")
	check(rig.hinge.AssemblerHousing in rig.get_meta(&"wear_receivers"),"Wear on the casing")
	check(bank._slots.size()==1 and bank._slots[0].visible,"One working contact")
	if bank._slots.size()==1:
		var slot:=bank._slots[0]
		check(slot.position.is_equal_approx(rig.transform*rig.rest.ToolContact),"Yawed tooling datum")
		check(slot.multimesh.instance_count==Chips.COUNT[bank._density],"Respect renderer budget")
	check(net.snapshot()==before,"Visuals do not mutate saved state")
	var hood:=rig.get_node(^"ServiceLamp")
	m.heat=78.
	view.refresh(eye)
	check(hood.flag=="warn","Overtemperature strip")
	m.tripped=true
	m.heat=51.
	view.refresh(eye)
	check(hood.flag=="trip" and bank._active.is_empty(),"Trip stays latched as hot drive cools")
	m.heat=44.
	m.tripped=false
	view.refresh(eye)
	check(hood.flag=="hood" and Chips.operation(m)==Chips.WELD,"Release after thermal reset")
	m.recipe="axle"
	check(Chips.operation(m)==Chips.TURNING,"Cold machining")
	m.recipe="life_kit"
	check(Chips.operation(m)==-1,"No metal chips on soft goods")
	var drill:Dictionary=net.machines[3]
	drill.running=true
	drill.powered=true
	view.refresh(eye)
	check(Chips.operation(drill)==Chips.FROST and bank._active.size()==1,"Ice seam")
	drill.enabled=false
	view.refresh(eye)
	check(bank._active.is_empty(),"No chips when isolated")
	view.set_particles(1)
	view.setup(net,0)
	view.refresh(eye)
	check(bank._slots.is_empty() and not bank._batch,"Low releases GPU pool")
	view.free()
	print("INDUSTRY LIFE   %d failed"%_failed)
	quit(int(_failed>0))

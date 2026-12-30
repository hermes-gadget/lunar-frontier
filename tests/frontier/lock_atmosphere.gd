extends SceneTree
## One real H01, its integrated chamber and pressure circuit.
const Air:=preload("res://scripts/frontier/hab/lock_atmosphere.gd")
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
const View:=preload("res://scripts/frontier/hab/view.gd")
var failed:=0


class District extends Node3D:
	var hab:=Hab.new()
	var hab_view:=View.new()
	var camera:=Camera3D.new()
	var quality:=2
	var particles:=3


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	if ok:return
	failed+=1
	push_error(label)


func _run()->void:
	var w:=District.new()
	root.add_child(w)
	w.add_child(w.camera)
	w.add_child(w.hab_view)
	w.hab.place({"id":1,"kind":"hearth","pos":Vector3(2,.9,8),"yaw":1,"color":0})
	w.hab.tick(8.,{1:true})
	w.hab_view.set_quality(2)
	w.hab_view.setup(w.hab)
	w.camera.position=w.hab.lock_center(1)+Vector3.UP*1.57
	var air:=Air.new()
	var state:Dictionary=w.hab.state[1]
	var original:=w.hab.save()
	air.update(w,.1)
	check(air._display==Vector4i(100,0,0,1),"Pressurised room, empty chamber")
	check(w.hab.save()==original and not air._plenum,"Read-only observation")
	state.target=1
	state.held=4.
	air.update(w,.1)
	check(not air._plenum,"A request alone cannot release gas")
	w.hab.tick(.1,{1:true})
	air.update(w,.1)
	check(air._flow>0. and air._plenum and air._plenum.visible,"Measured intake at closed grilles")
	check(air._glass.size()==2,"Both L01 window coatings")
	var panes:=air._glass.duplicate()
	w.particles=0
	w.hab.tick(.1,{1:true})
	air.update(w,.1)
	check(air._glass.is_empty() and not air._plenum.visible,"Live particle disable")
	for pane in panes:
		check(pane.leaf.get_surface_override_material(pane.slot)==pane.original,"Original coating restored")
	w.particles=3
	state.target=-1
	w.hab.tick(.1,{1:true})
	air.update(w,.1)
	check(air._flow<0. and not air._plenum.visible and air._wet==0.,"Recovery clears the chamber")
	air._sample(state,.91999,.92,true,false,0.)
	check(air._display==Vector4i(91,92,0,1),"Cabin pressure below threshold stays amber")
	air._sample(state,.92,.91999,true,false,0.)
	check(air._display==Vector4i(92,91,0,1),"Chamber pressure below threshold stays amber")
	air._sample(state,1.,1.,false,false,0.)
	check(air._display==Vector4i(100,100,0,0),"Outage clears the power bit even at full pressure")
	w.quality=0
	air.update(w,.1)
	check(not air._id and not air._faces and not air._plenum,"Low releases the fixture")
	w.free()
	print("LOCK ATMOSPHERE   %d failed"%failed)
	quit(int(failed>0))

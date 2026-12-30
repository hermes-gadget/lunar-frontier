extends SceneTree
## Real modular shells on a shared grid. H01 has its own industry_screen test.
const Hab=preload("res://scripts/frontier/hab/habitat.gd")
const HabView=preload("res://scripts/frontier/hab/view.gd")
const Industry=preload("res://scripts/frontier/industry/view.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
const BASE=Vector3(951,8,-140)
class Host extends Node3D:
	var hab_view:=HabView.new()
	var camera:=Camera3D.new()
	var book:={"visible":false}
	var map:={"visible":false}
	var work:={"mast":false}

var failed:=0
var w:=Host.new()
var view:=Industry.new()
var hab:=Hab.new()
var net:=Network.new()

func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()

func check(ok:bool,why:String)->void:
	if not ok:
		failed+=1
		push_error(why)

func _blocked(insert:ArrayOccluder3D,target:Vector3)->bool:
	var points:=insert.vertices
	var idx:=insert.indices
	var start:=Vector3(0,1.6,0)
	for i in range(0,idx.size(),3):
		if Geometry3D.segment_intersects_triangle(start,target,
				points[idx[i]],points[idx[i+1]],points[idx[i+2]])!=null:return true
	return false

func _run()->void:
	var original:=root.use_occlusion_culling
	root.add_child(w)
	w.add_child(w.hab_view)
	w.add_child(w.camera)
	w.add_child(view)
	w.camera.current=true
	hab.height_at=func(_at):return BASE.y-.9
	hab.place({"id":1,"kind":"room","pos":BASE,"yaw":1})
	hab.place({"id":2,"kind":"control","pos":BASE+Vector3.FORWARD*8.,"yaw":0})
	hab.place({"id":3,"kind":"plant","pos":BASE+Vector3(2.7,0,1.2),"yaw":0})
	hab.tick(.1)
	w.hab_view.set_quality(0)
	w.hab_view.setup(hab,net)
	w.camera.position=BASE+Vector3.UP*1.6
	view.setup(net,0)
	view.refresh(w.camera.position)
	var mask:=view._screen
	if not mask:
		check(false,"No Low screen without a local power consumer")
		w.free()
		quit(1)
		return
	# Add and remove a neighbouring module after the first survey without
	# crossing the streaming threshold or changing any grid consumers.
	var site:=BASE+Vector3.RIGHT*8.
	hab.place({"id":4,"kind":"room","pos":site,"yaw":0})
	hab.tick(.1)
	w.hab_view.sync()
	w.camera.position=site+Vector3.UP*1.6
	view.refresh(w.camera.position)
	mask._process(0.)
	check(mask.visible and mask._kit and mask._kit.base==w.hab_view.models[4],"Fresh module discovered")
	hab.remove(4)
	hab.tick(.1)
	w.hab_view.sync()
	view.refresh(w.camera.position)
	mask._process(0.)
	check(4 not in mask._modules and not mask.visible and root.use_occlusion_culling==original,"Removed module retired")
	for saved in [false,true]:
		root.use_occlusion_culling=saved
		for id in [1,2]:
			var room:Node3D=w.hab_view.models[id]
			w.camera.position=room.to_global(Vector3(0,1.6,2.15))
			mask._process(0.)
			check(mask.visible and root.use_occlusion_culling,"No insert in module "+str(id))
			check(mask.global_transform.is_equal_approx(room.global_transform),"Module registration")
			var insert:=mask.occluder as ArrayOccluder3D
			check(insert.indices.size()==(52 if id==1 else 39)*6,"Unexpected insert extent")
			for side in 4:
				var yaw:=-side*PI*.5
				var hatch:bool=id==1 or side==2
				var sightlines:Array=[0.,-3.,3.] if hatch else ([-3.,0.,3.] if side==0 else [-2.,2.])
				for x in sightlines:
					check(not _blocked(insert,Vector3(x,1.6,-4.).rotated(Vector3.UP,yaw)),"Glazing or collar occluded")
				if hatch:
					check(_blocked(insert,Vector3(1.5,1.6,-4.).rotated(Vector3.UP,yaw)),"Missed solid jamb")
			check(_blocked(insert,Vector3(1.,-.25,-1.)),"Missed floor")
			check(not _blocked(insert,Vector3(0.,-.25,0.)),"Bridged corner seams")
			var tile:MeshInstance3D=mask._kit._parts[0]
			tile.hide()
			mask._process(0.)
			check(not mask.visible and root.use_occlusion_culling==saved,"Hidden panel")
			tile.show()
			mask._process(0.)
			check(mask.visible,"Restored panel")
			mask.modules_enabled=false
			mask._process(0.)
			check(not mask.visible and root.use_occlusion_culling==saved,"A/B bypass")
			mask.modules_enabled=true
			mask._process(0.)
			paused=true
			mask._process(0.)
			check(not mask.visible and root.use_occlusion_culling==saved,"Pause")
			paused=false
			mask._process(0.)
			w.camera.position=room.to_global(Vector3(0,1.6,3.7))
			mask._process(0.)
			check(not mask.visible and root.use_occlusion_culling==saved,"Collar margin")
		w.camera.position=BASE+Vector3.UP*1.6
		mask._process(0.)
		view.setup(net,1)
		check(not mask.visible and root.use_occlusion_culling==saved,"Medium release")
		view.setup(net,0)
		view.refresh(w.camera.position)
	w.free()
	root.use_occlusion_culling=original
	print("MODULE SCREEN   failures ",failed)
	quit(int(failed>0))

extends SceneTree
## Bound a landing print, ice exposure and footprint invalidation without
## allocating a district, pressure canvases or a profile.
const Landing:=preload("res://scripts/frontier/play/arrival.gd")
const Zones:=preload("res://scripts/frontier/geo/soil_zones.gd")
var failed:=0


class Basin extends RefCounted:
	var edits:Array[Dictionary]=[]
	func base(_x:float,_z:float)->float:return 12.65


class Field extends Node3D:
	var bed:=Basin.new()
	var revision:=0
	var _quality:=2
	var material:=ShaderMaterial.new()
	var deposits:=[{"item":"ice","kind":"seam","pos":Vector3.ZERO},
			{"item":"ore","kind":"seam","pos":Vector3.ONE}]
	var caves:=[{"style":"ice","center":Vector3(100,-9,0),"width":6.}]


class Sites extends RefCounted:
	var revision:=0
	var sites:={}
	var w:={"freight":{"cards":{}},"hab":{"catalog":{}}}
	func box(site:Dictionary)->AABB:
		return AABB(site.pos-Vector3(2,0,3),Vector3(4,3,6))


func check(ok:bool,label:String)->void:
	if ok:return
	failed+=1
	push_error(label)


func _initialize()->void:
	var field:=Field.new()
	field.material.shader=preload("res://shaders/frontier_geo.gdshader")
	var at:=Vector3(152.,-20.,-42.)
	var last:=-1.
	for t:float in [0.,Landing.SPRAY_START,Landing.CONTACT-.73,Landing.CONTACT]:
		Landing.ground_pass(field.material,at,t)
		var record:Vector4=field.material.get_shader_parameter("bell_wash")
		check(record.w>=last and (record.w>0.)==(t>Landing.SPRAY_START),"Monotonic burn")
		last=record.w
	Landing.ground_pass(field.material,at)
	var stamp:Vector4=field.material.get_shader_parameter("bell_wash")
	check(stamp==Vector4(at.x,at.y,at.z,1.) and last==1.,"Restored footprint")
	var lip:Vector2=field.material.get_shader_parameter("bell_lip")
	var flight:=Landing.new()
	for axis in flight._directions():
		check(is_equal_approx(absf(axis.x)*Landing.RING,lip.x) and is_equal_approx(absf(axis.z)*Landing.RING,lip.x),"Bell projection")
	flight.free()
	var works:=Sites.new()
	var zones:=Zones.new()
	zones.survey(field)
	zones.follow(field,works,Vector3.ZERO)
	check(zones.count==1,"Ignore non-ice seam")
	field.deposits[0].pos=Vector3.DOWN*80.
	field.revision+=1
	zones.follow(field,works,Vector3.ZERO)
	check(zones.count==0,"Excavated lens follows its survey")
	zones.follow(field,works,Vector3(100,-8,0))
	check(zones.count==1,"Roofed ice gallery")
	for i in 12:works.sites[i]={"kind":"press","pos":Vector3(i,0,0)}
	works.revision+=1
	zones.follow(field,works,Vector3.ZERO)
	check(zones.count==Zones.LIMIT,"Dense colony budget")
	field._quality=0
	zones.follow(field,works,Vector3.ZERO)
	check(zones.count==0,"Low clears occupancy")
	var floor_point:=Vector3(4672,12.65,3432)
	field._quality=2
	zones.follow(field,works,floor_point)
	check(zones.count==1,"Untouched cold trap")
	field.bed.edits.append({"mode":"dig","pos":floor_point+Vector3.RIGHT*64.,"size":Vector3.ONE*7.})
	field.revision+=1
	zones.follow(field,works,floor_point)
	check(zones.count==0,"A cut through the rim invalidates the original thermal survey")
	field.free()
	print("SOIL ZONES   %d failed"%failed)
	quit(int(failed>0))

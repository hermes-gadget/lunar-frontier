extends Node3D
## Passive equal-length toggles between the stationary crown and moving die.
## This node rides the platen. Solve in its local plane, independent of site yaw.
const LENGTH:=.552
const CROWN_Y:=2.825
const SHOE_Y:=.189
const TRACK:=.664
const REAR_Z:=-.566
const FRONT_Z:=-.629

var _platen:Node3D
var _bars:Array[Node3D]=[]
var _height:=-1.


func mount(platen:Node3D,bars:Array[Node3D])->void:
	_platen=platen
	_bars=bars
	visible=true
	set_notify_transform(true)
	_pose()


func _notification(what:int)->void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and visible and _platen:
		_pose()


func _pose()->void:
	var height:=_platen.position.y
	if height==_height:return
	_height=height
	var top:=CROWN_Y-height
	# Both bars run along local +X from a fixed pin to the common elbow.
	# The knee folds inward and never crosses dead centre on the 479 mm stroke.
	var rise:=clampf((top-SHOE_Y)*.5,0.,LENGTH)
	var inset:=sqrt(maxf(0.,LENGTH*LENGTH-rise*rise))
	for i in 2:
		var side:=float(i*2-1)
		var x:=side*TRACK
		var angle:=atan2(rise,-side*inset)
		_bars[2*i].transform=Transform3D(Basis(Vector3.BACK,-angle),Vector3(x,top,REAR_Z))
		_bars[2*i+1].transform=Transform3D(Basis(Vector3.BACK,angle),Vector3(x,SHOE_Y,FRONT_Z))

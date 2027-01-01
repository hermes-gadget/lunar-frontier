extends RefCounted
## The shot list, in metres. No camera is created here. The same transform
## can drive a station lens, a screen, or an isolated orbital composition.
const Visit:=preload("res://scripts/frontier/orbit/odyssey_visit.gd")
const Coupler:=preload("res://scripts/vehicles/coupler.gd")
const WIDE:=16./9.
const DEPARTURE:=32.
const SKY:=1850.
var cut:=""
var _aspect:=WIDE
var _centre:=Vector3.ZERO


func _field(degrees:float)->float:
	var k:=maxf(1.,WIDE/_aspect)
	return rad_to_deg(2.*atan(tan(deg_to_rad(degrees)*.5)*k))


func _take(label:String,eye:Vector3,to:Vector3,fov:float,roll:=0.,near:=.083)->Dictionary:
	cut=label
	var lens:=Basis.looking_at(to-eye)*Basis(Vector3.BACK,deg_to_rad(roll))
	return {"pose":Transform3D(lens,_centre+eye),"fov":_field(fov),"near":near,"far":SKY}


func shot(key:String,u:float,aspect:float,centre:Vector3,stage:int,visitor:Visit)->Dictionary:
	_aspect=clampf(aspect,.75,4.) if is_finite(aspect) else WIDE
	_centre=centre
	if stage==0:
		_centre=Vector3.ZERO
		return _take("yard",Vector3(13.2,12.4,-17.9),Vector3.ZERO,44.,-4.)
	var composition:Dictionary
	match key:
		"build":composition=_assembly(stage,u)
		"dock":composition=_dock(u*Visit.DURATION,visitor)
		"approach":composition=_approach(u*Visit.DURATION)
		"transfer":composition=_port("ports",visitor,u)
		"departure":composition=_depart(u*DEPARTURE)
		_:composition=_portrait(u)
	return composition


func _portrait(p:float)->Dictionary:
	var eye:=Vector3(78.,14.,49.).lerp(Vector3(72.,21.,36.),p)
	return _take("profile",eye,Vector3(0.,.78,1.447),42.,-8.+6.*p)


func _assembly(stage:int,p:float)->Dictionary:
	# Three seconds per installation. Follow only the assembly being
	# seated, retaining a neighbouring section to establish the scale.
	match stage:
		1:
			var eye:=Vector3(56.,24.,56.).lerp(Vector3(59.,28.,46.),p)
			return _take("spine",eye,Vector3(0.,1.,2.3),36.5,-7.+3.*p)
		2:
			var eye:=Vector3(32.,17.,48.).lerp(Vector3(33.7,15.,42.6),p)
			return _take("radiators",eye,Vector3(0.,-1.178,24.26),42.49,-4.)
		3:
			var eye:=Vector3(35.2,13.,-25.1).lerp(Vector3(33.,7.2,-22.4),p)
			return _take("shield",eye,Vector3(1.311,-.896,-9.697),37.,-3.+6.*p)
		4:
			var eye:=Vector3(-23.,14.,-54.7).lerp(Vector3(-28.,11.,-52.3),p)
			return _take("cabins",eye,Vector3(-.72,1.979-.752*p,-30.025),43.8,-5.)
		_:
			var eye:=Vector3(23.4,35.,-32.3).lerp(Vector3(26.,37.6,-25.1),p)
			return _take("wings",eye,Vector3(0.,3.41,-6.817),48.3,-12.)


func _approach(t:float)->Dictionary:
	var gap:=Visit.gap(t)
	var p:=clampf(t/3.45,0.,1.)
	var eye:=Vector3(62.13,-20.94,41.8).lerp(Vector3(62.85,-6.13,34.),p)
	var target:=Vector3(0.,-8.814-.429*gap,.983)
	return _take("approach",eye,target,44.6+.462*gap,-6.+9.*p)


func _port(key:String,visitor:Visit,p:float)->Dictionary:
	if not visitor or not visitor.link:return _gauges(p)
	var link:=visitor.link
	var pose:=Coupler._frame(visitor).affine_inverse()*link.view(key)
	pose.origin+=_centre
	cut="collar" if key=="approach" else "manifold"
	return {"pose":pose,"fov":link.field_of_view(key,_aspect),
		"near":link.camera_mounts[key].near_m,"far":SKY}


func _gauges(p:float)->Dictionary:
	var eye:=Vector3(20.78,-1.59,24.41).lerp(Vector3(20.08,.44,20.793),p)
	return _take("stores",eye,Vector3(9.421,-.314,19.083),42.41,5.-7.*p)


func _contact(t:float,visitor:Visit)->Dictionary:
	# A single optical axis follows the ring through capture. Move to
	# the inspection lens as the poppets advance, then watch the receiving
	# vessel's outer gauges complete the same delivery.
	if t<3.45:return _approach(t)
	if t<5.71:
		return _port("approach",visitor,(t-3.45)/2.26) if visitor else _approach(t)
	var p:=(t-5.71)/2.156
	var eye:=Vector3(2.54,-9.156,-5.487).lerp(Vector3(2.87,-8.923,-4.819),p)
	return _take("capture",eye,Vector3(0.,-8.294,0.),42.,-2.+3.*p,.042)


func _dock(t:float,visitor:Visit)->Dictionary:
	if t<7.866:return _contact(t,visitor)
	if t<10.336:return _port("ports",visitor,(t-7.866)/2.47)
	if t<12.844:return _gauges((t-10.336)/2.508)
	if t<14.65:
		var p:=(t-12.844)/1.806
		var eye:=Vector3(-2.528,-8.892,4.567).lerp(Vector3(-3.116,-9.217,5.428),p)
		return _take("release",eye,Vector3(0.,-8.21,0.),44.5,2.,.042)
	var out:=(t-14.65)/3.35
	var aft:=Vector3(-26.,-12.,-27.).lerp(Vector3(-33.,-8.,-23.),out)
	return _take("clear",aft,Vector3(0.,-13.7-.598*Visit.gap(t),.25),44.+3.3*out,-5.*out)


func _depart(t:float)->Dictionary:
	if t<4.68:
		var p:=t/4.68
		var eye:=Vector3(-.269,7.916,34.792).lerp(Vector3(-3.4,12.87,41.),p)
		var rise:=smoothstep(1.691,5.047,t)
		var point:=Vector3(2.678-p*2.309,3.272+6.783*rise,29.14+1.797*rise)
		return _take("shoes",eye,point,39.2+9.3*p,3.-6.*p)
	if t<10.55:
		var p:=(t-4.68)/5.87
		var eye:=Vector3(62.,20.,-55.).lerp(Vector3(68.,31.,-44.),p)
		return _take("castoff",eye,Vector3(0.,-.123,-3.41),42.,7.-3.*p)
	if t<16.95:
		var p:=(t-10.55)/6.4
		var eye:=Vector3(13.9,13.56,-7.9)-_centre
		return _take("yardwatch",eye,Vector3(-.722,-.476,16.9),56.8-25.8*p,-5.+7.*p)
	if t<21.7:
		var p:=(t-16.95)/4.75
		var eye:=Vector3(25.8,9.5,64.).lerp(Vector3(32.84,12.11,69.2),p)
		return _take("ignition",eye,Vector3(0.,0.,26.26+10.71*p),39.+9.*p,6.)
	if t<27.35:
		var p:=(t-21.7)/5.65
		var eye:=Vector3(82.,27.,-57.).lerp(Vector3(91.,16.,16.),p)
		return _take("outbound",eye,Vector3(0.,0.,1.51+3.41*p),47.-2.*p,7.-12.*p)
	return _horizon((t-27.35)/4.65)


func _horizon(p:float)->Dictionary:
	# A fixed eye just above the station. Pan off the engines toward the
	# Earth and lunar limb. Clear the right edge before the simulation
	# retires the vehicle, including on ultrawide displays.
	var eye:=Vector3(11.74,16.93,-7.91)-_centre
	var open:=smoothstep(.121,.928,p)
	var field:=lerpf(17.84,39.7,open)
	var half:=atan(tan(deg_to_rad(_field(39.7))*.5)*_aspect)
	var yaw:=half+deg_to_rad(9.5)
	var home:=Vector3(-sin(yaw),-.112,-cos(yaw)).normalized()
	var ray:=eye.direction_to(Vector3.BACK*14.).slerp(home,open)
	return _take("horizon",eye,eye+ray,field,-4.*open)

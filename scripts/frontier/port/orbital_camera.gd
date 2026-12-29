extends "res://scripts/world/rendezvous.gd"
## Optical coverage of the existing measured manoeuvre. The parent owns
## the orbit, docking gear, transfer counts, phase cuts and telemetry.
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
const Hood:=preload("res://scripts/frontier/port/observation_hood.gd")
const Contract:=preload("res://scripts/frontier/port/contract_ship.gd")
var _hood:=Hood.new()
var tracking:=false
var number:=0
var _painted:=false
var _seconds:=0.
var _side:=1.
var _work:Dictionary[SpotLight3D,float]={}

func _lamp(parent:Node3D,p:Vector3,aim:Vector3,tone:Color,radius:float,angle:float,power:float)->void:
	var beam:=SpotLight3D.new()
	beam.transform=Transform3D(Basis.looking_at(aim-p),p)
	beam.light_color=tone
	beam.spot_range=radius
	beam.spot_angle=angle
	beam.light_specular=.25
	beam.visible=false
	parent.add_child(beam)
	_work[beam]=power

func quality(game:Node)->void:
	super.quality(game)
	# The base class calls quality during preparation. Leave its original
	# standard materials in place until the contract hull has been painted.
	if ready_for_flight and _painted:_finish_hulls(game.quality)


func _finish_hulls(level:int)->void:
	Coatings.apply(harrier,level)
	Coatings.apply(halcyon,level)
	_hood.configure(halcyon,level)


func finish_preparing(game:Node,wait:bool)->bool:
	if ready_for_flight:return true
	if not super.finish_preparing(game,wait):return false
	number=game.number
	if number>3:Contract.paint(halcyon,link)
	_painted=true
	_finish_hulls(game.quality)
	_side=1. if _day.x>=0. else -1.
	# The underside sees a hemisphere of grey regolith. This broad return
	# belongs to the orbital viewport. Keep the surface exposure intact.
	_env.ambient_light_energy=.96
	_env.ambient_light_color=Color("8294aa")
	var bounce:=DirectionalLight3D.new()
	bounce.name="LunarReturn"
	bounce.light_color=Color("d1ddfa")
	bounce.light_energy=.61
	bounce.light_specular=.38
	add_child(bounce)
	bounce.look_at(Vector3(-_day.x*.58,1.,-_day.z*.58))
	# Two work lights in the receiver's existing approach-light ring.
	for side in [-1.,1.]:
		_lamp(halcyon,halcyon.parts.DockLights.position+Vector3.RIGHT*side*1.174,
				Vector3(side*2.4,-7.,.1),Color("ffdbac" if side<0 else "bdd9ff"),16.,42.,1.45)
	# Cross-light the jaws from the moving capture ring and the inspection
	# camera. The two halves still read separately at a few centimetres.
	_lamp(harrier,harrier.parts.CaptureLights.position+Vector3(-.83,.07,.83),
			Vector3(-1.45,15.45,.98),Color("d2e7ff"),7.7,67.,2.4)
	_lamp(halcyon,Vector3(-5.,-.28,4.4),Vector3(0.,-.46,0.),Color("ffdaba"),13.,39.,4.4)
	# Cabin light inside the actual metre-deep observation hood.
	var cabin:=OmniLight3D.new()
	halcyon.add_child(cabin)
	cabin.position=halcyon.view("window")*Vector3(.3,.21,-.32)
	cabin.omni_range=1.21
	cabin.light_color=Color("ffd09a")
	cabin.light_energy=.47
	cabin.light_specular=.27
	return true

func sample(t:float)->void:
	_seconds=t
	super.sample(t)
	var flood:=1.-smoothstep(55.7,56.4,t)+smoothstep(70.3,71.1,t)
	for light:SpotLight3D in _work:
		light.visible=t>=APPROACH and gap<13. and flood>0.
		light.light_energy=_work[light]*flood*(1.-smoothstep(6.,13.,gap))
	# Service flights end with the vehicles clear. Only the third order
	# should announce a burn, even during the last second before the cut.
	if t>=77.2 and number!=3:
		leg="RELEASE"
		display="Port clear    /    %.2f m"%gap

func _frame(key:String,eye_at:Vector3,target:Vector3,fov:float,roll:=0.)->void:
	var basis:=Basis.looking_at(target-eye_at)*Basis(Vector3.BACK,deg_to_rad(roll))
	super._camera(key,Transform3D(basis,eye_at),fov)

func _camera(shot:String,pose:Transform3D,angle:float,clip:=.05,framed:=false)->void:
	var t:=_seconds
	if tracking and t>=APPROACH:
		_track(t)
		return
	if number!=3 and shot=="drift":shot="free"
	match shot:
		"ascent":
			# A pass from behind the lit flank. Leave the exhaust clear of
			# the horizon as the ground swings away beneath the vehicle.
			var u:=(t-INSERT)/(APPROACH-INSERT)
			var heading:=Vector3(_heading.x,0.,_heading.y)
			var side:=heading.cross(Vector3.UP)
			var eye_at:=-side*(32.+u*7.)-heading*(12.-15.*u)+Vector3.UP*(15.-u*10.)
			_frame(shot,eye_at,Vector3.UP*3.+heading*(1.6-3.*u),37.-2.*u,6.-8.*u)
		"meet":
			var u:=smoothstep(APPROACH,44.8,t)
			if number==2:
				_frame(shot,Vector3(_side*(89.-6.*u),15.-8.*u,33.-10.*u),
						Vector3(0.,2.5-.29*gap,1.),47.,_side*(4.-4.*u))
			else:
				_frame(shot,Vector3(_side*(85.-10.*u),39.-17.*u,-48.+21.*u),
						Vector3(0.,-.18*gap,1.),44.,_side*(8.-6.*u))
		"window":
			if number==2:
				# Watch the receiver grow in the tanker's alignment optic.
				super._camera("alignment",harrier.view("alignment"),79.,harrier.camera_mounts.alignment.near_m)
			else:
				var u:=smoothstep(44.8,48.3,t)
				pose=pose.translated_local(Vector3(.034-.058*u,.009,0.))
				super._camera(shot,pose,55.,clip)
		"boom":
			super._camera(shot,pose.rotated_local(Vector3.RIGHT,-.052),88.,clip)
		"approach":
			# The axial lens looks straight at the sight when the gap
			# closes. Track the shrinking space between the two flanges.
			var u:=smoothstep(51.25,54.32,t)
			_frame(shot,Vector3(-5.5+1.3*u,-1.1+.47*u,5.3-1.2*u),
					Vector3(0.,-.15-gap*.5,0.),40.,2.-2.*u)
		"clasp":
			var u:=smoothstep(54.32,56.47,t)
			_frame(shot,Vector3(-2.56+.51*u,-.88,4.4),Vector3(0.,-.13,0.),34.)
		"tanks":
			if number==2:
				var u:=smoothstep(60.4,63.96,t)
				_frame("paired",Vector3(_side*(45.+23.*u),68.-5.*u,-104.+36.*u),
						Vector3(0.,3.,-2.),41.,_side*(7.-3.*u))
			else:super._camera(shot,pose,angle,clip,framed)
		"free":
			var u:=smoothstep(71.22,78.,t)
			if number==2:
				_frame(shot,Vector3(_side*(71.+24.*u),-8.+22.*u,47.+11.*u),
						Vector3(0.,3.4-.24*gap,4.),49.,_side*(5.-7.*u))
			else:
				_frame(shot,Vector3(_side*(76.+9.*u),16.+6.*u,19.-5.*u),
						Vector3(0.,2.-gap*.3,1.),46.,_side*(6.-2.*u))
		"drift":
			var u:=smoothstep(77.2,81.2,t)
			_frame(shot,Vector3(_side*64.,27.+6.*u,-68.+13.*u),Vector3(0.,-.8,0.),44.,_side*8.)
		"thrust":
			# Watch the bells light from clear of the exhaust, then cut
			# to the full wingspan with the tanker still falling clear.
			if t<83.12:
				var u:=smoothstep(81.2,83.12,t)
				_frame("bells",Vector3(_side*21.,9.+2.*u,55.+2.*u),
						Vector3(0.,8.19,36.),36.,_side*6.)
			else:
				var u:=smoothstep(83.12,87.3,t)
				_frame(shot,Vector3(_side*(59.+12.*u),31.+3.*u,82.+14.*u),
						Vector3(0.,0.,15.-7.*u),45.,_side*(6.+3.*u))
		"outbound":
			var u:=clampf((t-87.3)/(HOME-87.3),0.,1.)
			_frame(shot,Vector3(52.-38.*u,26.-7.*u,111.+18.*u),
					halcyon.position+Vector3(0.,-7.-8.*u,-3.),50.-u,9.-8.*u)
		_:
			# Use the authored lenses for the gauges and liquid manifold.
			super._camera(shot,pose,angle,clip,framed)

func _track(t:float)->void:
	# One continuous exterior shot for the manual orbital camera, including
	# a full-size tracking pass after the director returns to the ground.
	var approach:=smoothstep(APPROACH,CONTACT,t)
	var departing:=smoothstep(RELEASE-3.,BURN+7.,t)
	var bearing:=lerpf(-.61,1.09,smoothstep(APPROACH,HOME+6.,t))
	var distance:=99.-approach*22.+departing*41.
	var offset:=Vector3(_side*cos(bearing)*distance,39.-approach*31.+departing*28.,sin(bearing)*distance)
	var target:=halcyon.position+Vector3(0.,approach*2.-.21*gap*(1.-departing),departing*10.)
	_frame("tracking",target+offset,target,46.)

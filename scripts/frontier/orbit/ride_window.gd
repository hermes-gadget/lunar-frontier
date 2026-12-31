extends Node3D
## A pressure window in the passenger lens. The inner rail and outer seal
## are at different depths, so small eye movements reveal the side walls.
const Forms:=preload("res://scripts/frontier/orbit/ride_forms.gd")
const LAYER:=1<<13
const FOV:=58.
static var _tool:=Coaming.new()
var _rim:MeshInstance3D
var _lights:MeshInstance3D
var _bulb:OmniLight3D


class Coaming extends Forms:
	func _draw(key:String)->void:
		if key=="lamps":
			for side:float in SIDES:
				var p:=Vector3(.525*side,.141,-.553)
				for i in 3:
					put("box","glow",p+Vector3.UP*i*.018,Vector3(.022,.009,.004))
			return
		var rescue:=key=="return"
		# Step from the armoured surround down through a rubber seal,
		# retaining bead and narrow anti-glare hood. The centre is open.
		_bezel(Vector3(0.,0.,-.603),Basis.IDENTITY,[
			[1.56,.84,.25,.02,"dark"],[.623,.365,.139,.02,"dark"],
			[.594,.339,.119,.044,"rubber"],[.572,.318,.104,.043,"alloy"],
			[.554,.303,.092,.027,"amber" if rescue else "shell"],
			[.541,.289,.079,.026,"shell"],[.532,.282,.073,.017,"alloy"],
			[.519,.27,.066,.013,"rubber"],[.514,.267,.061,-.011,"dark"],
			[.508,.264,.06,-.021,"copper"],[.503,.259,.057,-.023,"dark"],
			[.498,.254,.056,-.051,"rubber"],[.496,.252,.055,-.064,"alloy"]
		],false)
		for side:float in SIDES:
			# Captive fasteners on the actual bevel, with small compression
			# saddles. Two recessed strips keep the handrail in reach.
			for i in 9:
				var p:=Vector3((i-4)*.104,.295*side,-.575)
				put("panel","dark",p,Vector3(.023,.015,.004))
				bolt(p+Vector3.BACK*.003,Vector3.BACK,.011,"alloy")
			for i in 4:
				var latch:=Vector3(.546*side,-.174+.084*i,-.575)
				put("panel","dark",latch,Vector3(.026,.063,.009))
				put("panel","alloy",latch+Vector3.BACK*.006,Vector3(.019,.051,.005))
				for y:float in SIDES:
					bolt(latch+Vector3(0.,.014*y,.01),Vector3.BACK,.009,"dark")
			var led:=Vector3(.531*side,.158,-.568)
			put("panel","dark",led,Vector3(.051,.102,.025))
			var grip:=Vector3(.337*side,-.267,-.544)
			for end:float in SIDES:
				var seat:=grip+Vector3(.077*end,0.,-.039)
				put("panel","dark",seat,Vector3(.059,.055,.054))
				put("panel","alloy",seat+Vector3.UP*.003,Vector3(.041,.059,.031))
				bolt(seat+Vector3.BACK*.032,Vector3.BACK,.014,"alloy")
			pipe([grip+Vector3(-.076,-.013,-.052),grip+Vector3(-.076,.007,.023),
				grip+Vector3(.076,.007,.023),grip+Vector3(.076,-.013,-.052)],.023,"amber",.021)
			for i in 9:
				var pad:=grip+Vector3((i-4)*.011,.007,.023)
				rod(pad-Vector3.RIGHT*.002,pad+Vector3.RIGHT*.002,.025,"copper")
		var visor:=Vector3(0.,.278,-.581)
		put("panel","dark",visor,Vector3(.339,.041,.019))
		for i in 5:
			put("box","alloy",visor+Vector3((i-2)*.046,.001,.012),
				Vector3(.034,.004,.004))
		# A raised catch with a pair of lockwires at the base of the pane.
		var handle:=Vector3(0.,-.285,-.581)
		put("panel","dark",handle,Vector3(.245,.059,.027))
		put("panel","alloy",handle+Vector3.BACK*.017,Vector3(.196,.046,.017))
		put("panel","amber",handle+Vector3.BACK*.027,Vector3(.159,.03,.014))
		for i in 5:
			put("box","dark",handle+Vector3((i-2)*.022,0.,.035),
				Vector3(.008,.025,.003),Basis(Vector3.BACK,-.44))


func _plate(key:String)->MeshInstance3D:
	var plate:=MeshInstance3D.new()
	plate.mesh=_tool.drawing(key)
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.layers=LAYER
	plate.ignore_occlusion_culling=true
	add_child(plate)
	return plate


func make(capsule:bool)->void:
	_rim=_plate("return" if capsule else "seat")
	_lights=_plate("lamps")
	var status:=StandardMaterial3D.new()
	status.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	status.albedo_color=Color("ffae66" if capsule else "97f2dc")
	_lights.material_override=status
	_bulb=OmniLight3D.new()
	_bulb.position=Vector3(-.11,.122,-.233)
	_bulb.omni_range=1.22
	_bulb.omni_attenuation=1.07
	_bulb.light_energy=.61
	_bulb.light_specular=.48
	_bulb.light_color=Color("ffe2bd")
	_bulb.light_cull_mask=LAYER
	add_child(_bulb)
	hide()


func seat(frame:Transform3D,aspect:float,clock:float,motion:float,thrust:float)->Transform3D:
	show()
	global_transform=frame
	# The seal reaches the screen edge on narrow displays and retains its
	# physical depth. Allow an ultrawide monitor to see more side structure.
	var width:=clampf(aspect*.5625,.35,1.72)
	_rim.scale.x=width
	_lights.scale.x=width
	var shift:=Vector3(.009*sin(clock*.73),.006*sin(clock*.91),-.01*cos(clock*.93))
	shift.y+=thrust*.0013*sin(clock*17.)
	shift.z+=thrust*.011
	return frame.translated_local(shift*motion)

extends "res://scripts/frontier/orbit/ride_forms.gd"
## A four-jet rescue bell. With the skids in, its entire envelope fits
## the 4.1 m × 2.65 m cradle on the crown of the first pressure module.
const EXIT_Y:=.248
const EXIT_R:=.218
const THRUST_RING:=1.158
const STOWED:=1.698
const LANDED:=2.675
const CABIN_Y:=1.673
const GLASS:=[-.577,0.,.577]


func _draw(key:String)->void:
	match key:
		"hull":_shell()
		"glass":_glass()
		"hot":_hot()
		"beacons":_beacons()
		"shoe":_gear()


func _shell()->void:
	_skin(Vector3.ZERO,[[0.,.403],[1.567,.403,"rubber"],[1.817,.32,"dark"],
		[1.968,.398,"alloy"],[2.,.508,"dark"],[1.952,.658],
		[1.922,.727,"alloy"],[1.886,.762,"dark"],[1.827,.923,"shell"],
		[1.738,1.18,"amber"],[1.713,1.246,"alloy"],[1.689,1.293,"dark"],
		[1.358,2.039,"rubber"],[1.386,2.112,"alloy"],[1.29,2.278,"shell"],
		[1.006,2.465],[.777,2.508,"copper"],[.745,2.551,"dark"],
		[.703,2.577,"alloy"],[.547,2.577,"amber"],[.54,2.549,"dark"],
		[0.,2.549,"shell"]],40)
	var grip:=Vector3.UP*2.611
	rod(grip+Vector3.LEFT*.304,grip+Vector3.RIGHT*.304,.067,"dark")
	for s:float in SIDES:
		var tab:=grip+Vector3.RIGHT*s*.267
		rod(tab-Vector3.UP*.09,tab,.065,"alloy")
	for i in 4:
		var rot:=Basis(Vector3.UP,i*PI*.5)
		var recess:=rot.z*THRUST_RING
		_skin(recess,[[.082,.375],[EXIT_R,EXIT_Y,"rubber"],[.256,EXIT_Y,"alloy"],
			[.263,EXIT_Y+.059,"copper"],[.227,.421,"dark"]],20)
		var runner:=rot*Basis(Vector3.UP,PI*.25)
		put("panel","dark",runner*Vector3(0,.263,1.142),Vector3(.439,.288,1.172),runner)
		put("panel","alloy",runner*Vector3(0,.221,1.682),Vector3(.502,.308,.14),runner)
		put("panel","dark",runner*Vector3(0,.215,1.756),Vector3(.386,.19,.031),runner)
		# The orange pressure shell is broken by silver rescue grips.
		var lug:=runner*Vector3(0.,.969,1.842)
		pipe([lug+runner*Vector3(-.185,0,-.096),lug-runner.x*.185+runner.z*.047,
			lug+runner.x*.185+runner.z*.047,lug+runner*Vector3(.185,0,-.096)],.056,"alloy",.038)
		for side:float in SIDES:
			var slot:=lug+runner.x*.19*side-runner.z*.041
			put("panel","dark",slot,Vector3(.109,.156,.129),runner)
	for i in 2:
		for theta:float in GLASS:
			var radial:=Basis(Vector3.UP,PI*i+theta)
			var rot:=radial*Basis(Vector3.RIGHT,-.415)
			var p:=radial.z*1.557+Vector3.UP*CABIN_Y
			_bezel(p,rot,[[.433,.378,.084,-.084,"dark"],[.433,.378,.084,.019,"alloy"],
				[.401,.351,.073,.043,"shell"],[.357,.307,.061,.043,"shell"],
				[.325,.279,.053,.021,"rubber"]])
		var side:=Basis(Vector3.UP,PI*i+PI*.5)
		var door:=side.z*1.574+Vector3.UP*1.579
		_bezel(door,side*Basis(Vector3.RIGHT,-.414),[[.584,.641,.187,-.126,"dark"],
			[.579,.636,.183,.036,"alloy"],[.538,.594,.176,.066,"amber"],
			[.508,.56,.166,.064,"dark"],[.467,.511,.154,.061,"shell"]])
		var lock:=door+side.z*.102
		rod(lock-side.z*.065,lock,.373,"dark")
		ring(lock+side.z*.046,side.z,.113,.038,"amber",12)
		rod(lock-side.x*.11+side.z*.04,lock+side.x*.107+side.z*.042,.039,"alloy")
	finer(.071)
	for i in 40:
		var rot:=Basis(Vector3.UP,TAU*(i+.5)/40.)*Basis(Vector3.RIGHT,-.304)
		var p:=Basis(Vector3.UP,TAU*(i+.5)/40.).z*1.973+Vector3.UP*.554
		put("box","dark" if i%4 else "copper",p,Vector3(.201,.219,.062),rot)
		if detailed:bolt(p+rot.z*.039,rot.z,.051,"alloy")
	for i in 12:
		var rot:=Basis(Vector3.UP,TAU*i/12.)
		var p:=rot.z*1.091+Vector3.UP*2.418
		put("box","dark",p,Vector3(.179,.092,.077),rot*Basis(Vector3.RIGHT,-.89))
		if detailed:bolt(Vector3.UP*2.578+rot.z*.651,Vector3.UP,.053,"alloy")


func _glass()->void:
	for i in 2:
		for theta:float in GLASS:
			var radial:=Basis(Vector3.UP,PI*i+theta)
			var rot:=radial*Basis(Vector3.RIGHT,-.415)
			var p:=radial.z*1.557+Vector3.UP*CABIN_Y
			_bezel(p,rot,[[.333,.285,.052,.019,"cold"],[.324,.274,.041,.026,"cold"]])


func _hot()->void:
	for i in 4:
		var p:=Basis(Vector3.UP,i*PI*.5).z*THRUST_RING
		_skin(p,[[0.,.373],[.091,.373,"glow"],[.138,.328,"amber"]],12)


func _beacons()->void:
	for i in 4:
		var rot:=Basis(Vector3.UP,i*PI*.5+PI*.25)
		put("panel","glow" if i%2 else "locator",rot*Vector3(0.,.695,1.935),
			Vector3(.25,.048,.039),rot*Basis(Vector3.RIGHT,-.39))


func _gear()->void:
	# A radial slide is captive below the thermal shield. Its inner end
	# never leaves the sleeve. Both the folded and deployed pads sit at 0.
	put("panel","alloy",Vector3(0.,.068,-.579),Vector3(.236,.127,1.197))
	put("panel","dark",Vector3(0.,.05,-.021),Vector3(.369,.173,.309))
	_skin(Vector3.ZERO,[[0.,-.14],[.239,-.14,"rubber"],[.261,-.112,"dark"],
		[.261,-.068,"amber"],[.174,.012,"alloy"],[0.,.012,"dark"]],12)
	rod(Vector3.LEFT*.223,Vector3.RIGHT*.223,.092,"alloy")

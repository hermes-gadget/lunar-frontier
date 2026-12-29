extends "res://scripts/frontier/industry/machining.gd"
## All flight hardware is mounted below the original stage and arm pivots.
## Nothing here owns power, the pressure cycle or the launch manifest.
const Site:=preload("res://scripts/structures/launch_site.gd")
const Plant:=preload("res://scripts/structures/plant.gd")


func configure(rig:Node3D,level:int)->void:
	if rig is Plant and rig.kind=="dispatch":
		fit(rig,"runway",level,"CraneTruss",64.)
		fit(rig.hinge.DispatchBridge,"bridge",level,"CraneBus",45.)
		fit(rig.hinge.DispatchHoist,"hoist",level,"WinchDrive",36.)
	elif rig is Site and rig.kind=="launch":
		fit(rig,"tower",level,"CryoHeaders",87.)
		for key:String in ["OxygenBoom","HydrogenBoom"]:
			fit(rig.parts[key],"boom",level,"Breakaway",32.)
		if rig.tanker:
			for key:String in ["Keel","Engine","OxygenTank","HydrogenTank"]:
				fit(rig.tanker.parts[key],key,level,"FlightHardware",74.)


func _draw(key:String)->void:
	match key:
		"tower":_tower()
		"boom":_coupler()
		"Keel":_undercarriage()
		"Engine":_bell()
		"OxygenTank","HydrogenTank":_vessel(key=="OxygenTank")
		"runway":_runway()
		"bridge":_bridge()
		"hoist":_hoist()


# Outboard return risers turn under the cap, with three braced landings
# and a pair of serviceable filter pots at the foot of the truss.
func _tower()->void:
	const LEVEL:=[1.854,3.594,5.306,7.879,9.026,11.603,13.598]
	for side:float in SIDES:
		var z:=side*1.257
		var finish:="water" if side<0. else "amber"
		var bottom:=Vector3(11.224,1.039,z)
		put("panel","dark",bottom,Vector3(.574,.187,.687))
		put("tube","shell",bottom+Vector3.UP*.619,Vector3(.47,1.076,.47))
		for y:float in [1.226,2.152]:
			put("tube","alloy",Vector3(bottom.x,y,z),Vector3(.527,.19,.527))
			put("tube",finish,Vector3(bottom.x,y,z),Vector3(.531,.08,.531))
		pipe([Vector3(bottom.x,2.122,z),Vector3(bottom.x,13.318,z),Vector3(10.335,13.318,z),
			Vector3(10.335,13.318,.843*side)],.227,"alloy",.279)
		pipe([Vector3(11.226,1.619,z),Vector3(11.289,1.619,side*.93),
			Vector3(11.289,12.833,side*.93),Vector3(10.292,12.833,side*.93)],.094,"copper")
		for h:float in LEVEL:
			if h<2.:continue
			var p:=Vector3(11.132,h,side*1.245)
			put("panel","dark",p+Vector3(-.12,0,.035*side),Vector3(.555,.186,.929))
			put("panel","shell",p+Vector3.RIGHT*.194,Vector3(.149,.161,.839))
			# The last collar ends just below the cap elbow.
			var band:=Vector3(11.224,minf(h+.172,12.978),z)
			put("tube",finish,band,Vector3(.283,.143,.283))
	for i in LEVEL.size()-1:
		var low:=float(LEVEL[i])
		var high:=float(LEVEL[i+1])
		var k:=1. if i%2 else -1.
		var a:=Vector3(10.986,low,k*1.679)
		var b:=Vector3(10.986,high,-k*1.679)
		var frame:=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		put("box","alloy",(a+b)*.5,Vector3(.184,a.distance_to(b),.145),frame)
		put("box","cold",a.lerp(b,.5)+Vector3.RIGHT*.097,Vector3(.062,a.distance_to(b)*.822,.083),frame)
		put("box","dark",Vector3(10.991,low,0),Vector3(.209,.145,3.281))
	finer(.061)
	for side:float in SIDES:
		for h:float in [4.372,7.235,10.328,12.639]:
			var p:=Vector3(11.224,h,side*1.257)
			put("tube","dark",p,Vector3(.284,.446,.284))
			for i in 5:
				put("tube","alloy",p+Vector3.UP*(i-2)*.084,Vector3(.316,.046,.316))
		for h:float in LEVEL:
			if h<2.:continue
			for z:float in [.948,1.512]:
				bolt(Vector3(11.398,h,z*side),Vector3.RIGHT,.082,"dark")


func _coupler()->void:
	# Both rods retract through the 319 mm bore. Retaining bands and cage
	# remain within radius .302; no trim touches the dry-break at x = 0.
	for x:float in [.53,.91,1.67,2.413]:
		rod(Vector3(x-.047,0,0),Vector3(x+.047,0,0),.535,"dark")
		rod(Vector3(x-.019,0,0),Vector3(x+.019,0,0),.552,"alloy")
	for side:float in SIDES:
		var p:=Vector3(.441,side*.259,0)
		rod(p,p+Vector3.RIGHT*2.366,.06,"copper")
		put("panel","shell",p+Vector3.RIGHT*.16,Vector3(.29,.068,.107))
	finer(.038)
	for i in 6:
		var x:=.574+i*.049
		rod(Vector3(x,0,0),Vector3(x+.025,0,0),.513,"alloy")
	for i in 8:
		var rot:=Basis(Vector3.RIGHT,i*PI/4.+PI/8.)
		bolt(rot.z*.256+Vector3.RIGHT*.398,Vector3.LEFT,.048)


func _undercarriage()->void:
	# Outboard snubbers tie the stamped landing shoes to the main leg's
	# reinforced band. The centre of each foot always rests at y = 0.
	for x:float in SIDES:
		for z:float in SIDES:
			var origin:=Vector3(3.72*x,.33,3.72*z)
			var top:=Vector3(x*2.097,3.581,z*1.826)
			var axis:=origin.direction_to(top)
			var out:=Vector3(x,0,z).normalized()
			var crown:=origin+axis*1.664
			var lower:=origin-axis*.046+out*.266
			var upper:=crown+out*.281
			rod(origin,lower,.146,"dark")
			rod(lower,lower.lerp(upper,.672),.101,"alloy")
			rod(lower.lerp(upper,.544),upper,.153,"cold")
			rod(lower.lerp(upper,.64),lower.lerp(upper,.718),.181,"amber")
			rod(upper,crown,.157,"dark")
			var leg:=origin+axis*3.166
			rod(leg,leg+axis*.197,.442,"shell")
			pipe([upper,upper+out*.127,leg+out*.39,leg],.053,"copper",.084)
	finer(.036)
	for x:float in SIDES:
		for z:float in SIDES:
			var origin:=Vector3(3.72*x,.33,3.72*z)
			var axis:=origin.direction_to(Vector3(x*2.097,3.581,z*1.826))
			var out:=Vector3(x,0,z).normalized()
			var crossbar:=Vector3(z,0,-x).normalized()
			for p:Vector3 in [origin-axis*.046+out*.266,origin+axis*1.664+out*.281]:
				rod(p-crossbar*.118,p+crossbar*.118,.134,"alloy")
				for side:float in SIDES:bolt(p+crossbar*(side*.118),crossbar*side,.08,"dark")


func _bell()->void:
	# Engine pivot y = 2.781, lip y = .84. Sample the actual nozzle
	# contour through the five existing annular stiffeners. The channels
	# run outside the throat and leave the exhaust and hot shutters clear.
	var origin:=Vector3.DOWN*2.781
	ring(origin+Vector3.UP*.976,Vector3.UP,1.369,.076,"alloy",40)
	ring(origin+Vector3.UP*2.259,Vector3.UP,.559,.084,"copper",28)
	for i in 12:
		var n:=Basis(Vector3.UP,i*TAU/12.+PI/12.).z
		_sweep(PackedVector3Array([
			origin+n*1.369+Vector3.UP*.976,
			origin+n*1.322+Vector3.UP*1.117,
			origin+n*1.192+Vector3.UP*1.378,
			origin+n*1.025+Vector3.UP*1.656,
			origin+n*.843+Vector3.UP*1.884,
			origin+n*.672+Vector3.UP*2.097,
			origin+n*.559+Vector3.UP*2.259
		]),.052,"copper" if i%3==0 else "alloy",false)
	finer(.046)
	for i in 8:
		var rot:=Basis(Vector3.UP,i*PI/4.+PI/8.)
		var p:=origin+Vector3.UP*2.259+rot.z*.559
		pipe([p,p+rot.z*.131,p+rot.z*.228+Vector3.UP*.098,p+rot.z*.228+Vector3.UP*.444],.072,"copper")
		put("panel","dark",p+rot.z*.075,Vector3(.141,.148,.168),rot)
		bolt(p+rot.z*.154,rot.z,.075)


func _vessel(oxygen:bool)->void:
	# Mirror the pressure take-offs across each tank's outboard shoulder,
	# between the existing vent and the broad reagent/identification belt.
	var hand:=1. if oxygen else -1.
	var h:=6.806 if oxygen else 7.076
	var tone:="water" if oxygen else "amber"
	var upper:=h-1.225
	for side:float in SIDES:
		var radial:=Vector3(.492*hand,0,.871*side).normalized()
		var rot:=Basis(Vector3.UP.cross(radial),Vector3.UP,radial)
		var lo:=radial*1.614+Vector3.UP*1.217
		var hi:=radial*1.614+Vector3.UP*upper
		pipe([lo-radial*.258,lo,hi,hi+Vector3.UP*.322,hi-radial*.461+Vector3.UP*.866],.091,"alloy",.141)
		pipe([hi+Vector3.UP*.343,hi-radial*.119+Vector3.UP*.814,Vector3.UP*(h-.167)+radial*.476],.065,"copper",.126)
		for y:float in [1.314,h*.5,upper-.072]:
			var p:=radial*1.59+Vector3.UP*y
			put("panel","dark",p,Vector3(.233,.224,.241),rot)
			put("panel",tone,p+radial*.12,Vector3(.182,.161,.069),rot)
		# Short inspection cylinder between the lower and central clips.
		var check:=radial*1.614+Vector3.UP*2.391
		put("tube","dark",check,Vector3(.177,.641,.177))
		put("tube","shell",check,Vector3(.186,.502,.186))
		put("tube",tone,check,Vector3(.199,.11,.199))
	finer(.046)
	for side:float in SIDES:
		var radial:=Vector3(.492*hand,0,.871*side).normalized()
		var crossbar:=Vector3.UP.cross(radial)
		for y:float in [1.314,h*.5,upper-.072]:
			var p:=radial*1.739+Vector3.UP*y
			for k:float in SIDES:bolt(p+crossbar*k*.056,radial,.049)
		for i in 5:
			var p:=radial*1.614+Vector3.UP*(upper-.792+i*.071)
			put("tube","cold",p,Vector3(.13,.034,.13))


func _runway()->void:
	# A narrow inverted truss below the existing runway flange leaves
	# the continuous bogie travel corridor above y = 5.82 unobstructed.
	for x:float in [-4.223,4.304]:
		var side:=signf(x)
		put("panel","dark",Vector3(x,4.736,0),Vector3(.222,.164,10.873))
		for i in 10:
			var z:=(i-4.5)*1.064
			var rot:=Basis(Vector3.RIGHT,1.112 if i%2 else -1.112)
			put("box","alloy",Vector3(x,4.991,z),Vector3(.133,1.183,.111),rot)
		for i in 5:
			var z:=(i-2)*2.128
			var p:=Vector3(x,4.736,z)
			put("panel","shell",p,Vector3(.269,.259,.241))
			put("box","amber",p+Vector3.RIGHT*.136*side,Vector3(.021,.115,.12))
		var a:=Vector3(x,4.701,-5.292)
		rod(a+Vector3(.119*side,0,0),a+Vector3(.119*side,0,10.584),.051,"copper")
	finer(.042)
	for x:float in [-4.223,4.304]:
		for i in 5:
			var p:=Vector3(x,4.736,(i-2)*2.128)
			for side:float in SIDES:bolt(p+Vector3.RIGHT*side*.132,Vector3.RIGHT*side,.078,"dark")


func _bridge()->void:
	for side:float in SIDES:
		var axis:=Vector3.BACK*side
		var a:=Vector3(-4.043,-.122,side*.656)
		var b:=Vector3(4.097,-.122,side*.656)
		rod(a,b,.061,"copper")
		for i in 10:
			var p:=a.lerp(b,i/9.)
			put("panel","cold",p-axis*.037,Vector3(.113,.127,.225))
			bolt(p+axis*.073,axis,.063)


func _hoist()->void:
	for side:float in SIDES:
		var axis:=Vector3.RIGHT*side
		var p:=Vector3(side*.454,.597,0)
		rod(p-axis*.021,p+axis*.112,.243,"dark")
		rod(p+axis*.102,p+axis*.149,.183,"amber")
		bolt(p+axis*.142,axis,.092)
		pipe([p+axis*.06,p+axis*.06+Vector3.FORWARD*.269,p+axis*.06+Vector3(0,-.317,-.269),
			p+Vector3(-.156*side,-.317,-.269)],.056,"copper",.096)
	finer(.035)
	for side:float in SIDES:
		for i in 4:
			var p:=Vector3(side*(.473+i*.022),.597,0)
			rod(p-Vector3.RIGHT*.005,p+Vector3.RIGHT*.005,.27,"alloy")

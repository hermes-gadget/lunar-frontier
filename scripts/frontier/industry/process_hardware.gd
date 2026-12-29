extends "res://scripts/frontier/industry/machining.gd"
## Skids from Fittings.equipment and the two independently instrumented
## water machines. Access is from +Z on skids and -Z on the stations.
const TYPES:=["manifold","pump","radiator","separator","chemical","oxy_station","heat_exchanger"]


func _draw(key:String)->void:
	match key:
		"manifold","pump":_valves(key=="pump")
		"separator","chemical":_columns(key=="separator")
		"radiator":_vanes()
		"oxy_station":_oxygen()
		"heat_exchanger":_condenser()


func _valves(pumped:bool)->void:
	# Spoked, captive handwheels on all four bonnets. The common pump
	# occupies the centre aisle between the banks.
	var w:=1.14 if pumped else 1.04
	for side:float in SIDES:
		var x:=w*side*.63
		for z:float in [-.42,.42]:
			var p:=Vector3(x,1.717,z)
			put("tube","dark",p-Vector3.UP*.131,Vector3(.126,.305,.126))
			put("stud","alloy",p,Vector3(.114,.111,.114))
			ring(p,Vector3.UP,.186,.045,"amber",16)
			for i in 3:
				var angle:=TAU*i/3.
				put("box","alloy",p+Basis(Vector3.UP,angle).z*.096,Vector3(.036,.035,.189),Basis(Vector3.UP,angle))
			pipe([Vector3(x,1.217,z),Vector3(side*w,1.217,z),Vector3(side*w,.858,z)],.096,"copper",.114)
			put("tube","cold",Vector3(side*w,1.,z),Vector3(.141,.154,.141))
	if pumped:
		for side:float in SIDES:
			var axis:=Vector3.RIGHT*side
			var p:=Vector3(.845*side,1.62,0)
			rod(p,p+axis*.127,.429,"shell")
			rod(p+axis*.122,p+axis*.176,.319,"cold")
			pipe([p+axis*.163,Vector3(1.114*side,1.62,0),Vector3(1.114*side,.85,0),Vector3(1.114*side,.85,.419)],.12,"alloy")
	finer(.035)
	for side:float in SIDES:
		for z:float in [-.42,.42]:
			var p:=Vector3(w*side*.63,1.539,z)
			for i in 6:bolt(p+Basis(Vector3.UP,PI*i/3.).z*.162,Vector3.UP,.045,"dark")


func _columns(separate:bool)->void:
	var count:=3 if separate else 2
	var radius:=.5 if separate else .825
	var top:=4.76 if separate else 3.96
	var pitch:=1.23 if separate else 1.94
	var ends:=pitch*.5*(count-1)
	var z:=-.447-radius
	rod(Vector3(-ends,1.126,z),Vector3(ends,1.126,z),.171,"dark")
	for i in count:
		var x:=(i-(count-1)*.5)*pitch
		var y:=top-i*.19
		# Insulated crossover at the discharge end of each fractionating
		# column, with the service ladder and straps on the dry side.
		var p:=Vector3(x,y,-.32)
		put("tube","dark",p+Vector3.UP*radius*.369,Vector3(radius*.87,.247,radius*.87))
		put("tube","shell",p+Vector3.UP*radius*.498,Vector3(radius*.728,.073,radius*.728))
		pipe([Vector3(x,y-.297,-.32-radius*.82),Vector3(x,y-.297,z),Vector3(x,1.126,z)],.114,"alloy",.133)
		for h:float in [1.596,y-.551]:
			put("panel","cold",Vector3(x,h,z+.082),Vector3(.286,.167,.341))
			put("panel","amber",Vector3(x,h,z-.084),Vector3(.271,.096,.065))
		for k:float in SIDES:
			var leg:=Vector3(x+radius*.52*k,0,-.32-radius*.894)
			rod(leg+Vector3.UP*.527,leg+Vector3.UP*(y+.036),.054,"cold")
			for h:float in [.74,y-.223]:
				put("panel","dark",leg+Vector3.UP*h,Vector3(.129,.172,.184))
		for t:float in [.21,.74]:
			var h:=.74+(y-.74)*t
			put("tube","dark",Vector3(x,h,-.32),Vector3(radius*2.+.039,.094,radius*2.+.039))
		if i>0:
			var link:=Vector3(x-pitch*.5,y-.85,-.32)
			rod(link-Vector3.RIGHT*.288,link+Vector3.RIGHT*.288,.286,"cold")
			rod(link-Vector3.RIGHT*.071,link+Vector3.RIGHT*.071,.366,"amber")
	finer(.043)
	for i in count:
		var x:=(i-(count-1)*.5)*pitch
		for j in 7:
			var p:=Vector3(x,1.841+j*.176,z)
			put("tube","copper",p,Vector3(.146,.057,.146))
		for j in 6:
			var p:=Vector3(x,top-i*.19+radius*.498+.035,-.32)
			bolt(p+Basis(Vector3.UP,PI*j/3.).z*radius*.26,Vector3.UP,.053,"dark")


func _vanes()->void:
	# The collector axes meet the two existing tilted copper manifolds.
	# Braced feet on the non-service side leave the switchboard clear.
	for side:float in SIDES:
		var x:=2.724*side
		var axis:=Vector3.RIGHT*side
		pipe([Vector3(x,2.99,-.413),Vector3(x,2.99,-1.201),Vector3(x,.591,-1.201),Vector3(x,.55,.406)],.138,"alloy")
		rod(Vector3(x,.444,-1.479),Vector3(x,2.641,-.32),.105,"cold")
		for y:float in [.781,2.494]:
			put("tube","dark",Vector3(x,y,-1.201),Vector3(.181,.274,.181))
			put("tube","amber",Vector3(x,y,-1.201),Vector3(.189,.109,.189))
		for k:float in SIDES:
			var p:=Vector3(x,1.77+k*1.22,-k*.397)
			rod(p-axis*.121,p+axis*.096,.233,"dark")
			rod(p+axis*.088,p+axis*.137,.189,"shell")
	for i in 6:
		var x:=(i-2.5)*.882
		var p:=Vector3(x,1.77,-.215)
		put("panel","dark",p,Vector3(.081,2.516,.167),Basis(Vector3.RIGHT,-.31))
		for k:float in SIDES:
			put("panel","shell",Vector3(x,1.77+k*1.187,-k*.391),Vector3(.163,.103,.534))
	finer(.034)
	for i in 18:
		var x:=(i-8.5)*.294
		for k:float in SIDES:
			put("box","alloy",Vector3(x,1.77+k*1.125,-k*.359),Vector3(.171,.057,.391),Basis(Vector3.RIGHT,-.31))


func _oxygen()->void:
	# Stay behind the existing wet socket, crank and front quick release.
	for side:float in SIDES:
		var x:=.831*side
		var trunk:=Vector3(x,1.857,.424)
		pipe([Vector3(x,1.857,.118),trunk,Vector3(.486*side,1.857,.82),Vector3(.486*side,.863,.82),Vector3(.486*side,.863,.493)],.063,"copper",.093)
		for y:float in [1.015,1.653]:
			var p:=Vector3(.49*side,y,.807)
			put("panel","dark",p-Vector3.BACK*.068,Vector3(.159,.138,.243))
			put("panel","shell",p+Vector3.BACK*.054,Vector3(.168,.107,.041))
			bolt(p+Vector3.BACK*.073,Vector3.BACK,.046,"dark")
		# Clamp plate between the valve body and side guard.
		for y:float in [.803,1.518]:
			put("panel","cold",Vector3(x,y,-.358),Vector3(.154,.083,.471))
			bolt(Vector3(x,y+.036,-.281),Vector3.UP,.056)
	finer(.027)
	for i in 6:
		var p:=Vector3(0,.968+i*.14,.807)
		put("box","cold",p,Vector3(.74,.041,.078))
	for side:float in SIDES:
		var x:=side*.813
		for y:float in [.874,1.561]:
			ring(Vector3(x,y,.111),Vector3.UP,.261,.026,"alloy",16)


func _condenser()->void:
	# Strapped relief line around the plate stack, opposite the active
	# warm-feed indicator. Outside shoulder of the cap remains accessible.
	for side:float in SIDES:
		var p:=Vector3(1.141,2.436,.104)+Vector3.RIGHT*side*.41
		pipe([p,p+Vector3.UP*.405,Vector3(1.141+side*.41,2.832,-.714),Vector3(1.141+side*.41,1.367,-.714),Vector3(1.141+side*.41,1.367,-.074)],.077,"alloy",.123)
		var x:=1.141+side*.41
		for k:float in SIDES:
			put("tube","dark",Vector3(x,2.224+k*.238,-.714),Vector3(.132,.174,.132))
			put("tube","amber",Vector3(x,2.224+k*.238,-.714),Vector3(.139,.082,.139))
		var rail:=Vector3(-.482,2.718,-.234+side*.534)
		rod(rail-Vector3.RIGHT*1.066,rail+Vector3.RIGHT*1.066,.07,"alloy")
		for k:float in SIDES:
			var mount:=rail+Vector3.RIGHT*k*1.065
			put("panel","dark",mount,Vector3(.185,.193,.134))
			bolt(mount+Vector3.UP*.093,Vector3.UP,.087)
	finer(.038)
	for i in 7:
		put("panel","cold",Vector3(-.482+(i-3)*.25,2.699,-.234),Vector3(.064,.12,1.205))

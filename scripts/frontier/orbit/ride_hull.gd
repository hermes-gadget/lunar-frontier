extends "res://scripts/frontier/orbit/ride_forms.gd"
## Oriole, a twin-engine, two-deck orbital freight tender. Dimensions are
## metres from its feet. The drum at +Y presents a flat 4.72 m capture land.
const ENGINE_X:=.95
const EXIT_Y:=.74
const EXIT_R:=.827
const PIVOT:=Vector3(0.,3.38,2.98)
const RING_Y:=15.
const DECK:=[4.438,7.238]
const CABIN_Y:=11.27
const POD_X:=3.38
const PORTS:=[-.60,0.,.60]
const QUARTER:=PI*.5
const PLAQUE:=Vector3(0.,9.019,2.82)


func _draw(key:String)->void:
	match key:
		"hull":_hull()
		"glass":_glazing()
		"hot":_throats()
		"beacons":_beacons()
		"shoe":_shoe()
		"jack":_jack()
		"piston":_piston()
		"capture":_capture()
		"index":_index()


func _hull()->void:
	# The bearing frame supports both bell gimbals, the outer bottle
	# trunnions and the four telescopic legs. Keep the centreline open.
	_skin(Vector3.ZERO,[[0.,2.42],[1.97,2.42,"dark"],[2.4,2.72,"alloy"],
		[2.48,2.98,"dark"],[2.38,3.14,"amber"],[2.37,3.4,"rubber"]],32)
	put("panel","dark",Vector3(0,5.837,0),Vector3(5.11,5.83,3.64))
	for hand:float in SIDES:
		_engine(hand)
		_tank(hand)
		_bays(hand)
	for i in 4:
		var rot:=Basis(Vector3.UP,PI*.25+QUARTER*i)
		var at:=rot*PIVOT
		put("panel","dark",at-rot.z*.254+Vector3.UP*.13,Vector3(.99,.78,.81),rot)
		rod(at-rot.x*.51,at+rot.x*.51,.411,"alloy")
		for side:float in SIDES:
			var boss:=at+rot.x*.51*side
			bolt(boss,rot.x*side,.227,"amber")
			_strut(at-rot.z*.07+rot.x*.28*side,rot*Vector3(.31*side,4.76,2.46),
				.19,.18,rot.x,"alloy")
	_cabin()
	_adapter()
	_registers()
	finer(.14)
	for hand:float in SIDES:
		_services(hand)
		for y:float in DECK:
			_barriers(hand,y)
	if detailed:
		finer(.047)
		_close_work()


func _bays(hand:float)->void:
	# Four independent doors on a pair of longitudinal load-through
	# decks. The upper opening takes the 4.3 m demountable container.
	var rot:=Basis(Vector3.UP,0. if hand>0. else PI)
	var h:=Vector3.UP
	var lip:=rot.z*1.81
	for y:float in DECK:
		var p:=lip+h*y
		_bezel(p,rot,[[2.421,1.389,.226,-.234,"dark"],
			[2.421,1.389,.226,.087,"alloy"],[2.37,1.339,.20,.14,"shell"],
			[2.245,1.244,.16,.14,"shell"],[2.183,1.186,.13,.075,"rubber"]])
		for s:float in SIDES:
			var leaf:=p+rot.x*s*1.084
			put("panel","shell",leaf+rot.z*.11,Vector3(2.128,2.29,.097),rot)
			for j in 5:
				var rib:=leaf+rot.x*(j-2)*.32+rot.z*.16
				put("panel","frost",rib,Vector3(.188,2.055,.058),rot)
			put("panel","dark",p+rot.x*s*2.127+rot.z*.185,Vector3(.157,2.32,.156),rot)
			for t:float in SIDES:
				var clasp:=p+rot*Vector3(s*2.12,t*.981,.249)
				put("box","amber",clasp,Vector3(.245,.199,.086),rot)
			var latch:=p+rot.x*s*.162+rot.z*.204
			rod(latch-h*1.059,latch+h*1.059,.081,"alloy")
			for t:float in SIDES:
				var clamp_pos:=latch+h*t*.647
				put("box","dark",clamp_pos,Vector3(.169,.12,.172),rot)
				put("panel","amber",clamp_pos+rot.x*s*.113+rot.z*.087,
					Vector3(.281,.104,.059),rot)
		# Small keyed blocks give both hatches a common upper edge. The
		# split lower manifold has a cyan cap on the service side.
		var key:=p+rot*Vector3(-1.476,.736,.221)
		put("panel","dark",key,Vector3(.748,.395,.097),rot)
		for i in 2 if y>6. else 1:
			put("box","amber" if y>6. else "water",key+rot.x*(-.187+i*.233)+rot.z*.052,
				Vector3(.146,.255,.016),rot)
		put("box","shell",key+rot*Vector3(.218,0,.054),Vector3(.102,.089,.018),rot)
	# Twin diagonal frames under a removable, porcelain-enamel nameplate.
	var plaque:=rot*PLAQUE
	put("panel","dark",plaque,Vector3(4.227,.888,.265),rot)
	put("panel","shell",plaque+rot.z*.113,Vector3(4.103,.763,.107),rot)
	_bird(plaque+rot.x*1.591+rot.z*.173,rot,.694)
	for edge:float in SIDES:
		var top:=plaque+rot.x*edge*1.862
		_strut(top-rot.z*.062,top+rot*Vector3(edge*.416,-.518,-1.034),
			.21,.179,rot.z,"alloy")
		put("box","amber",plaque+rot.x*edge*1.97+rot.z*.165,Vector3(.065,.532,.025),rot)


func _barriers(hand:float,y:float)->void:
	var rot:=Basis(Vector3.UP,0. if hand>0. else PI)
	var p:=rot*Vector3(0,y,2.021)
	for s:float in SIDES:
		var rail:=p+rot.x*s*1.032
		for t:float in SIDES:
			# An angled fold in the skins, set behind the removable dogs.
			var a:=rail+rot.x*s*.969+Vector3.UP*t*.91
			var b:=rail-rot.x*s*.552+Vector3.UP*t*.113
			_strut(a,b,.115,.074,rot.z,"alloy")
			put("box","dark",a,Vector3(.122,.139,.085),rot)
			bolt(a+rot.z*.052,rot.z,.073,"alloy")
			put("box","dark",p+rot.x*s*2.103+Vector3.UP*t*.447,Vector3(.294,.139,.144),rot)
		var crosspiece:=p+rot*Vector3(1.704*s,-.962,.015)
		for j in 3:
			put("box","copper",crosspiece+rot.x*(j-1)*.102,
				Vector3(.042,.167,.032),rot*Basis(Vector3.BACK,-.49))


func _tank(s:float)->void:
	var p:=Vector3.RIGHT*POD_X*s
	# Cupped end domes and a bolted equatorial band. Both bottles sit
	# inside the deployed leg square and clear the service booms.
	_skin(p,[[0.,2.294],[.469,2.375,"dark"],[.801,2.634,"copper"],[1.012,3.107],
		[1.041,3.328,"dark"],[1.041,3.528,"alloy"],[1.027,3.591,"dark"],
		[1.027,5.579,"shell"],[1.063,5.662,"dark"],[1.063,5.901,"amber"],
		[1.063,6.004,"dark"],[1.027,6.061,"alloy"],[1.027,7.793,"shell"],
		[1.059,7.841,"dark"],[1.059,8.236,"amber"],[1.059,8.367,"dark"],
		[1.014,8.427,"alloy"],[.945,8.879,"copper"],[.772,9.157],
		[.468,9.37],[.311,9.412,"alloy"],[.311,9.581,"dark"],[0.,9.581,"alloy"]],32)
	for h:float in [3.446,5.813,8.281]:
		put("panel","dark",p*.757+Vector3.UP*h,Vector3(1.1,.355,2.021))
	for hand:float in SIDES:
		var rot:=Basis(Vector3.UP,QUARTER*s+hand*.429)
		var lower:=p+rot.z*1.104+Vector3.UP*3.22
		var upper:=p+rot.z*1.104+Vector3.UP*8.312
		rod(lower,upper,.118,"alloy")
		for f:float in [.105,.488,.92]:
			put("panel","dark",lower.lerp(upper,f),Vector3(.221,.187,.236),rot)


func _services(s:float)->void:
	var p:=Vector3.RIGHT*POD_X*s
	for hand:float in SIDES:
		var rot:=Basis(Vector3.UP,0. if hand>0. else PI)
		var r:=p+rot.z*1.093
		var c:=r+Vector3.UP*3.427
		pipe([p+Vector3(0.,2.253,0.),c-Vector3.UP*.862,c,
			r+Vector3.UP*8.257,r+Vector3.UP*8.991,p+Vector3.UP*9.532],
			.107,"copper",.31)
		for h:float in [3.416,5.735,8.184]:
			var join:=r+Vector3.UP*h
			put("panel","dark",join,Vector3(.289,.23,.203),rot)
			put("box","shell",join+rot.z*.107,Vector3(.212,.093,.027),rot)
		for i in 3:
			var height:=4.062+.124*i
			var band:=r+Vector3.UP*height
			rod(band-Vector3.UP*.036,band+Vector3.UP*.036,.163,"dark")
		for h:float in [4.73,6.82]:
			var plate:=r+Vector3.UP*h
			put("panel","dark",plate,Vector3(.717,.393,.206),rot)
			for i in 3:
				put("box","amber" if s<0. else "water",plate+rot*Vector3((i-1)*.162,0.,.104),
					Vector3(.091,.231,.018),rot*Basis(Vector3.BACK,-.384))
	pipe([p+Vector3.UP*9.491,p+Vector3.UP*9.829,p*.77+Vector3.UP*9.829],
		.163,"alloy",.208)
	for h:float in [3.538,8.424]:
		_skin(p,[[1.027,h-.037],[1.081,h-.037,"dark"],[1.081,h+.037,"alloy"],
			[1.027,h+.037,"dark"]],32)


func _engine(s:float)->void:
	var p:=Vector3.RIGHT*ENGINE_X*s
	# Turn back inside the lip to give the exhaust a real dark interior.
	_skin(p,[[0.,2.25],[.332,2.123,"rubber"],[.4,1.894],[.633,1.389,"dark"],
		[.775,.984],[EXIT_R,EXIT_Y,"rubber"],[.884,EXIT_Y,"alloy"],[.897,.809,"dark"],
		[.887,.868,"alloy"],[.826,1.064,"dark"],[.668,1.486],[.468,1.92,"alloy"],
		[.411,2.097,"copper"],[.427,2.208,"dark"],[.601,2.236,"alloy"],
		[.615,2.62,"dark"],[.771,2.83,"alloy"]],32)
	for measure:Vector2 in [Vector2(.853,.934),Vector2(.753,1.291),
			Vector2(.571,1.736),Vector2(.449,2.087)]:
		_skin(p,[[measure.x-.036,measure.y-.037],[measure.x+.036,measure.y-.037,"dark"],
			[measure.x+.036,measure.y+.037,"copper"],[measure.x-.051,measure.y+.037,"alloy"]],24)
	for hand:float in SIDES:
		var r:=Vector3.BACK*hand
		rod(p+r*.364+Vector3.UP*2.217,p+r*1.21+Vector3.UP*2.671,.174,"alloy")
		pipe([p+Vector3.UP*2.275+r*.392,p+Vector3.UP*2.275+r*.87,
			p+Vector3.UP*3.15+r*.87],.089,"copper")
		var bracket:=Vector3(1.65*s,2.89,1.16*hand)
		_strut(bracket,Vector3(2.162*s,3.33,1.933*hand),.23,.192,Vector3.UP,"alloy")


func _throats()->void:
	for hand:float in SIDES:
		_skin(Vector3.RIGHT*hand*ENGINE_X,[[0.,2.088],[.341,2.088,"glow"],
			[.396,1.89,"amber"],[.421,1.802,"locator"]],24)


func _cabin()->void:
	_skin(Vector3.ZERO,[[0.,8.46],[2.229,8.463,"dark"],[2.602,9.064,"alloy"],
		[2.924,9.481,"shell"],[2.994,9.621],[2.994,9.812,"amber"],
		[2.98,9.871,"dark"],[2.913,10.041,"alloy"],[2.876,10.38,"shell"],
		[2.871,10.546,"dark"],[2.699,11.967,"rubber"],[2.786,12.035,"alloy"],
		[2.774,12.166,"amber"],[2.531,12.681,"shell"],[2.394,12.815],
		[2.19,12.956,"dark"],[1.83,13.023,"copper"],[1.82,13.179,"dark"]],40)
	for i in 2:
		for theta:float in PORTS:
			var rot:=Basis(Vector3.UP,PI*i+theta)*Basis(Vector3.RIGHT,-.12)
			var p:=Basis(Vector3.UP,PI*i+theta).z*2.797+Vector3.UP*CABIN_Y
			var w:=.777
			_bezel(p,rot,[[w+.023,.748,.146,-.156,"dark"],
				[w+.023,.724,.146,.012,"dark"],[w,.696,.125,.077,"shell"],
				[w-.075,.624,.101,.077,"shell"],[w-.13,.575,.096,.101,"alloy"],
				[w-.175,.536,.088,.074,"rubber"],[w-.201,.498,.08,.061,"dark"]])
		# The service hatch faces out between the two ends of the
		# curved glazing. Clear the crown of the bottle below it.
		var side:=Basis(Vector3.UP,QUARTER+PI*i)
		var door:=side.z*2.841+Vector3.UP*11.16
		_bezel(door,side,[[.973,1.223,.4,-.347,"dark"],[.962,1.212,.389,.087,"alloy"],
			[.906,1.167,.34,.147,"shell"],[.81,1.077,.308,.146,"amber"],
			[.745,1.018,.283,.084,"rubber"],[.7,.973,.27,.083,"shell"]])
		var dog:=door+side.z*.111-Vector3.UP*.25
		rod(dog,dog+side.z*.076,.282,"dark")
		ring(dog+side.z*.148,side.z,.302,.084,"amber",16)
		for j in 3:
			var v:=j*TAU/3.
			rod(dog+side.z*.067,dog+side.z*.148+.302*(side.x*sin(v)+Vector3.UP*cos(v)),.051,"alloy")
		var hole:=door+side.z*.131+Vector3.UP*.402
		rod(hole-side.z*.06,hole,.73,"dark")
		rod(hole,hole+side.z*.029,.593,"cold")
		for s:float in SIDES:
			var hand:=door+side.x*1.149*s-side.z*.123
			pipe([hand-side.y*.74-side.z*.374,hand-side.y*.74,hand+side.y*.74,hand+side.y*.74-side.z*.374],
				.083,"amber",.141)


func _glazing()->void:
	for i in 2:
		for theta:float in PORTS:
			var radial:=Basis(Vector3.UP,PI*i+theta)
			var rot:=radial*Basis(Vector3.RIGHT,-.12)
			var p:=radial.z*2.797+Vector3.UP*CABIN_Y
			_bezel(p,rot,[[.603,.523,.091,.055,"cold"],[.577,.495,.079,.069,"cold"]])


func _adapter()->void:
	# Raised bellows, a wide bronze return stack and a faced contact
	# surface. Neither the latch dogs nor the guides cross the seal.
	_skin(Vector3.ZERO,[[1.679,12.93],[1.869,13.042,"alloy"],[1.869,13.179,"amber"],
		[1.841,13.249,"dark"],[1.676,13.371,"copper"],[1.676,14.039,"rubber"],
		[1.874,14.097,"alloy"],[1.916,14.262,"dark"],[2.251,14.42,"alloy"],
		[2.356,14.49,"dark"],[2.36,14.66,"amber"],[2.36,14.804,"dark"],
		[2.36,14.974,"alloy"],[2.322,RING_Y,"shell"],[2.132,RING_Y,"alloy"],
		[2.08,14.973,"rubber"],[2.08,14.686,"dark"],[1.923,14.56,"alloy"],
		[1.615,14.42,"rubber"],[1.615,14.253,"alloy"],[1.502,14.184,"dark"],
		[0.,14.184,"shell"]],48)
	for i in 5:
		var y:=13.378+i*.14
		_skin(Vector3.ZERO,[[1.67,y],[1.756,y+.035,"dark"],[1.759,y+.089,"alloy"],
			[1.67,y+.138,"dark"]],32)
	for i in 4:
		var rot:=Basis(Vector3.UP,i*QUARTER+PI*.25)
		var foot:=rot*Vector3(0.,12.61,2.463)
		var head:=rot*Vector3(0.,14.518,2.187)
		for s:float in SIDES:
			var bottom:=foot+rot.x*s*.322
			var top:=head+rot.x*s*.263
			rod(bottom,bottom.lerp(top,.645),.209,"alloy")
			rod(bottom.lerp(top,.611),top,.142,"copper")
			rod(bottom.lerp(top,.527),bottom.lerp(top,.628),.237,"dark")
		put("panel","dark",foot+Vector3.UP*.188,Vector3(1.003,.394,.539),rot)
		put("panel","alloy",head,Vector3(.934,.209,.56),rot)
		put("panel","dark",rot*Vector3(0.,14.806,2.346),Vector3(.433,.35,.213),rot)
		put("panel","amber",rot*Vector3(0.,14.942,2.371),Vector3(.203,.079,.197),rot)
		var panel:=Basis(Vector3.UP,i*QUARTER)
		put("panel","dark",panel*Vector3(0.,14.671,2.35),Vector3(.641,.354,.182),panel)
		if i%2==0:
			var tip:=panel*Vector3(0.,14.778,2.449)
			_face(PackedVector3Array([tip,tip+panel*Vector3(-.116,-.208,0),
				tip+panel*Vector3(.116,-.208,0)]),panel.z,"amber")
	var cap:=Vector3.UP*14.203
	rod(cap-Vector3.UP*.024,cap+Vector3.UP*.031,2.427,"dark")
	rod(cap+Vector3.UP*.031,cap+Vector3.UP*.086,2.319,"shell")
	put("panel","alloy",cap+Vector3.UP*.103,Vector3(.25,.065,1.883))


func _capture()->void:
	# Four captive dogs move in a race against the diagonal guides.
	put("panel","dark",Vector3(0.,.051,0.),Vector3(.46,.633,.234))
	put("panel","shell",Vector3(0.,.097,.106),Vector3(.37,.425,.117))
	put("panel","amber",Vector3(0.,.335,.09),Vector3(.516,.178,.18))
	put("box","rubber",Vector3(0.,.204,.17),Vector3(.224,.039,.014))
	for s:float in SIDES:
		rod(Vector3(.143*s,-.531,0),Vector3(.143*s,-.172,0),.107,"alloy")
		bolt(Vector3(.125*s,.331,.172),Vector3.BACK,.073)


func _index()->void:
	for i in 4:
		var rot:=Basis(Vector3.UP,PI*.25+QUARTER*i)
		put("box","glow",rot*Vector3(0.,14.424,2.626),Vector3(.205,.073,.024),rot)


func _registers()->void:
	for i in 12:
		var rot:=Basis(Vector3.UP,i*TAU/12.)
		var p:=rot*Vector3(0,9.964,2.955)
		put("box","dark",p,Vector3(.307,.147,.081),rot)
		bolt(p+rot.z*.046,rot.z,.089)
		if i%3==0:continue
		p=rot*Vector3(0.,12.651,2.486)
		put("panel","dark",p,Vector3(.472,.443,.42),rot)
		_skin(p,[[0.,.188],[.116,.189,"rubber"],[.114,.251,"dark"],
			[.179,.445,"alloy"],[.15,.445,"copper"],[.069,.28,"rubber"],
			[0.,.28,"rubber"]],12,rot*Basis(Vector3.RIGHT,QUARTER))
	for i in 4:
		var rot:=Basis(Vector3.UP,QUARTER*i+PI*.25)
		var frame:=rot*Basis(Vector3.RIGHT,-.16)
		var origin:=rot*Vector3(0.,12.979,2.419)
		put("panel","dark",origin,Vector3(.781,.309,.265),frame)
		put("panel","copper",origin+frame.z*.114,Vector3(.739,.181,.078),frame)
		put("box","dark",origin+frame.z*.164,Vector3(.625,.136,.039),frame)


func _beacons()->void:
	for i in 4:
		var rot:=Basis(Vector3.UP,QUARTER*i+PI*.25)
		var frame:=rot*Basis(Vector3.RIGHT,-.16)
		var origin:=rot*Vector3(0.,12.979,2.419)
		put("box","glow",origin+frame.z*.193,Vector3(.552,.078,.02),frame)
		if i%2:
			var lamp:=Basis(Vector3.UP,QUARTER*i)
			put("box","glow",lamp*Vector3(0.,14.675,2.452),Vector3(.511,.103,.042),lamp)
	for s:float in SIDES:
		for hand:float in SIDES:
			put("box","locator" if s<0. else "glow",Vector3(POD_X*s,3.281,hand*1.089),Vector3(.32,.062,.09))


func _close_work()->void:
	for i in 24:
		var rot:=Basis(Vector3.UP,(i+.5)*TAU/24.)
		var p:=rot*Vector3(0.,14.899,2.362)
		bolt(p,rot.z,.078,"dark")
		for height:float in [9.685,12.093]:
			var r:=2.995 if height<10. else 2.784
			bolt(rot.z*r+Vector3.UP*height,rot.z,.071)
		for hand:float in SIDES:
			var off:=Vector3.RIGHT*POD_X*hand
			for height:float in [3.53,8.412]:
				bolt(off+rot.z*1.071+Vector3.UP*height,rot.z,.055,"dark")
	for i in 2:
		var yaw:=PI*i
		for theta:float in PORTS:
			var radial:=Basis(Vector3.UP,yaw+theta)
			var rot:=radial*Basis(Vector3.RIGHT,-.12)
			var p:=radial.z*2.797+Vector3.UP*CABIN_Y
			for side:float in SIDES:
				for j in 5:
					bolt(p+rot*Vector3((j-2)*.277,.66*side,.078),rot.z,.053,"dark")
		for j in 8:
			var r:=Basis(Vector3.UP,yaw+j*TAU/8.).z
			var off:=Vector3.RIGHT*ENGINE_X*(1. if i==0 else -1.)
			pipe([off+r*.86+Vector3.UP*.936,off+r*.774+Vector3.UP*1.289,
				off+r*.603+Vector3.UP*1.691,off+r*.492+Vector3.UP*2.087],.043,"copper",.093)


func _shoe()->void:
	# This bearing surface is centred exactly on each L01 landing disc.
	_skin(Vector3.ZERO,[[0.,-.325],[.587,-.325,"rubber"],[.625,-.289,"dark"],
		[.625,-.22,"alloy"],[.539,-.153,"amber"],[.346,-.134,"dark"],
		[.266,-.06,"alloy"],[.236,.034,"dark"],[0.,.034,"alloy"]],20)
	rod(Vector3.LEFT*.348,Vector3.RIGHT*.348,.227,"alloy")
	for s:float in SIDES:
		bolt(Vector3.RIGHT*s*.346,Vector3.RIGHT*s,.14,"dark")
		put("panel","dark",Vector3(.213*s,-.045,0.),Vector3(.157,.293,.323))
	if detailed:
		finer(.046)
		for i in 8:
			var p:=Basis(Vector3.UP,i*PI*.25).z*.448
			bolt(p-Vector3.UP*.148,Vector3.UP,.063,"alloy")


func _jack()->void:
	# The solid sleeve is fixed at the trunnion. Below it, a polished
	# piston disappears inside the bore without being stretched.
	_skin(Vector3.ZERO,[[0.,-1.953],[.219,-1.953,"alloy"],[.247,-1.867,"dark"],
		[.247,-1.674,"amber"],[.212,-1.622,"alloy"],[.212,-.633,"shell"],
		[.285,-.595,"dark"],[.269,-.296,"alloy"],[.301,-.227,"amber"],
		[.31,.024,"dark"],[0.,.024,"alloy"]],16)
	for s:float in SIDES:
		var p:=Vector3(s*.226,0.,.077)
		var a:=p-Vector3.UP*.463
		var b:=p-Vector3.UP*1.778
		rod(a,b,.109,"dark")
		rod(a-Vector3.UP*.18,b+Vector3.UP*.291,.116,"copper")
		put("box","alloy",p-Vector3.UP*1.31,Vector3(.135,.099,.183))
	put("panel","dark",Vector3(0.,-1.127,.201),Vector3(.203,.769,.083))
	for i in 3:
		put("box","amber",Vector3(0.,-1.291+.149*i,.247),Vector3(.137,.066,.019),Basis(Vector3.BACK,-.4))


func _piston()->void:
	_skin(Vector3.ZERO,[[0.,.001],[.148,.001,"dark"],[.145,.252,"alloy"],
		[.189,.318,"dark"],[.189,.461,"amber"],[.136,.552,"alloy"],
		[.136,1.942],[0.,1.942,"dark"]],12)

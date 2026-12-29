extends "res://scripts/frontier/hab/milling.gd"
## H01 and the C02/W03 pressure vessels. Use the deck as the common
## vertical datum, including on the lock. Only the leaf drawing is local.
const FORWARD := Basis(Vector3(-1,0,0),Vector3(0,1,0),Vector3(0,0,-1))


# The hot and cold return lines bridge the seam hoops. Saddles turn down
# into the outer jacket. Opposed accumulators sit outside the window line.
func jacket(annex:bool) -> void:
	var span := 3.77 if annex else 2.89
	var height := 3.38 if annex else 3.21
	for s:float in SIDES:
		var centre := Vector3(s*span,height,0)
		var along := Vector3(s*.79,.613,0)
		var down := Vector3(s*.613,-.79,0)
		for row:float in SIDES:
			var port := centre+down*.119*row
			var coating := STEEL if row>0 else BRASS
			hose([port-Z*4.48-along*.42,port-Z*4.48-along*.13,port-Z*4.35,port+Z*4.35,port+Z*4.48-along*.13,
				port+Z*4.48-along*.42],.067,coating,10)
			for z:float in [-4.22,-2.82,-1.92,-.2,.2,1.92,2.82,4.22]:
				sleeve(port+Z*z,Z,.096,.087,SEAL)
				sleeve(port+Z*z,Z,.056,.091,SATIN)
		for z:float in [-4.1,-2.41,-.32,.32,2.41,4.1]:
			var saddle := centre+Z*z
			block(saddle-along*.214,Vector3(.4,.36,.119),INK,Basis(Z,s*.661))
			block(saddle+along*.054,Vector3(.091,.427,.147),FACE,Basis(Z,s*.661))
			sleeve(saddle+along*.121,along,.055,.048,STEEL,6)
		for t:float in SIDES:
			var body := centre+down*.398+along*.017+Z*t*3.45
			rod(body-Z*.61,body+Z*.61,.175,COAT,16)
			for end:float in SIDES:
				var tip := body+Z*end*.596
				sleeve(tip,Z,.103,.184,INK,16)
				sleeve(tip+Z*.065*end,Z,.064,.152,STEEL,16)
				sleeve(tip+Z*.109*end,Z,.048,.108,SATIN,14)
				sleeve(tip+Z*.153*end,Z,.056,.065,BRASS,8)
				var root := tip+Z*.183*end
				hose([root,root+Z*.066*end,root+Z*.144*end-down*.079,root+Z*.144*end-down*.28],.034,INK)
				var mount := body+Z*end*.347
				block(mount-along*.199,Vector3(.38,.227,.123),SEAL,Basis(Z,s*.661))
				sleeve(mount,Z,.111,.185,STEEL,16)
				sleeve(mount,Z,.074,.192,STRIPE,16)
				sleeve(mount+along*.189,along,.049,.038,SATIN,6)
		if not annex:_legs(s)


func _legs(s:float) -> void:
	for z:float in [-3.94,0.,3.94]:
		var foot := Vector3(3.21*s,-.693,z)
		for end:float in SIDES:
			var eye := foot+Vector3(.021*s,.0,end*.204)
			var shoulder := foot+Vector3(-.151*s,.848,end*.645)
			rod(eye,shoulder,.041,SATIN)
			rod(eye,eye.lerp(shoulder,.64),.062,INK,10)
			rod(eye.lerp(shoulder,.55),eye.lerp(shoulder,.62),.069,STRIPE,10)
			sleeve(eye,X,.197,.091,STEEL)
			sleeve(eye+X*.103*s,X,.027,.055,BRASS,6)
			block(shoulder,Vector3(.16,.183,.153),INK)
			sleeve(shoulder+X*.081*s,X,.089,.066,STEEL,6)


# Two opposing hydraulic drives over the vestibule. Keep the existing
# aperture, push pads, pressure dials and the approach lamp untouched.
func apron() -> void:
	lid(Vector3(0,2.739,-8.559),Vector3(3.371,.385,.114),.149,INK,FORWARD)
	lid(Vector3(0,2.739,-8.63),Vector3(.527,.358,.168),.069,STEEL,FORWARD)
	lid(Vector3(0,2.739,-8.717),Vector3(.429,.246,.034),.048,SEAL,FORWARD)
	for j in 5:
		block(Vector3(0,2.652+.042*j,-8.744),Vector3(.294,.014,.039),FACE,Basis(X,-.38))
	for s:float in SIDES:
		var a := Vector3(s*1.584,2.735,-8.69)
		var b := Vector3(s*.25,2.735,-8.69)
		rod(a,b,.059,SATIN,12)
		rod(a,a.lerp(b,.612),.104,FACE,12)
		for f:float in [.026,.099,.53,.611]:
			sleeve(a.lerp(b,f),X,.044,.118,STEEL if f<.5 else BRASS,12)
		lid(a+X*s*.074+Z*.031,Vector3(.215,.301,.24),.064,COAT,FORWARD)
		sleeve(a+X*s*.074-Z*.084,Z,.047,.079,INK,10)
		sleeve(a+X*s*.074-Z*.116,Z,.032,.041,SATIN,6)
		var p := Vector3(s*1.884,.198,-8.637)
		hose([p+Z*.154,p,p+Y*.113-Z*.062,p+Y*2.179-Z*.062,p+Y*2.396-Z*.062-X*s*.115,
			a+X*s*.121],.047,BRASS,10)
		for y:float in [.293,.926,1.793,2.24]:
			lid(Vector3(s*1.871,y,-8.615),Vector3(.173,.121,.241),.036,INK,FORWARD)
			sleeve(Vector3(s*1.874,y,-8.731),Z,.046,.039,FACE,6)
		var rail := Vector3(s*1.103,-.113,-8.607)
		var step := Vector3(0,-.893,-3.97)
		rod(rail,rail+step,.044,STEEL)
		rod(rail+X*s*.051+Y*.034,rail+step+X*s*.051+Y*.034,.016,BRASS)
		for i in 6:
			var lug := rail+step*((i+.5)/6.)
			block(lug,Vector3(.17,.137,.119),INK,Basis(X,-.221))
			sleeve(lug+X*s*.093,X,.058,.042,SATIN,6)
		# A return loop over each pair of sorbent cartridges on the lock.
		var manifold := Vector3(s*2.187,2.477,-7.792)
		hose([manifold-X*s*.31,manifold,manifold+X*s*.13-Y*.13,manifold+X*s*.13-Y*.498],.061,STEEL,10)
		hose([manifold-Y*.141-X*s*.31,manifold-Y*.141,manifold-Y*.212+X*s*.066,
			manifold-Y*.442+X*s*.066+Z*.181],.034,BRASS)
		sleeve(manifold+X*s*.13-Y*.296,Y,.083,.079,STRIPE)
		sleeve(manifold+X*s*.13-Y*.431,Y,.111,.094,INK)


# Local to each physical sliding leaf. The screen window and engraved
# direction arrow stay clear. A double-sided cam can be read from the
# lock. The tightest H01 pocket begins at 117 mm on each side.
func leaf() -> void:
	for s:float in SIDES:
		frame = Transform3D(Basis.IDENTITY if s>0 else FORWARD,Vector3.ZERO)
		var hub := Vector3(0,-.398,.096)
		lid(hub,Vector3(.512,.144,.009),.054,SEAL)
		for end:float in SIDES:
			var pivot := hub+X*end*.197
			sleeve(pivot+Z*.009,Z,.011,.041,STEEL,12)
			sleeve(pivot+Z*.016,Z,.005,.025,SATIN,6)
			block(Vector3(end*.376,-.599,.079),Vector3(.034,.497,.026),INK)
			for y:float in [-.815,-.388,.735,.941]:
				sleeve(Vector3(end*.376,y,.091),Z,.036,.026,STEEL,6)
			lid(Vector3(end*.268,.832,.085),Vector3(.112,.157,.029),.027,STEEL)
			sleeve(Vector3(end*.268,.832,.101),Z,.021,.033,SEAL,6)
		sleeve(hub+Z*.007,Z,.008,.108,STEEL,16)
		sleeve(hub+Z*.011,Z,.004,.085,SEAL,16)
		sleeve(hub+Z*.013,Z,.004,.067,BRASS,16)
		sleeve(hub+Z*.015,Z,.004,.044,INK,8)
		block(hub+Z*.018,Vector3(.088,.013,.003),FACE,Basis(Z,-.63))
		for j in 3:
			block(Vector3(0,-.716+.068*j,.105),Vector3(.374,.015,.014),STEEL,Basis(X,.47))
		rod(Vector3(-.266,.829,.101),Vector3(.266,.829,.101),.011,INK)
		sleeve(Vector3(0,.829,.101),X,.318,.014,FACE)

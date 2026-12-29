extends "res://scripts/frontier/hab/milling.gd"
## Removable equipment, within the original fixture footprints. The bench
## operator faces +Z. Leave the existing trays, growth stages and readouts
## to their original controllers.
const TOP := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const FRONT := Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)


func lab() -> void:
	# Paired carrier-gas filters behind the microscope. The sample jar
	# is to the operator's left, the spectrometer on the right.
	for i in 2:
		var p := Vector3(.31+.14*i,.921,.258)
		var cap := JADE if i==0 else STRIPE
		sleeve(p+Y*.136,Y,.267,.059,STEEL,14)
		sleeve(p+Y*.157,Y,.201,.062,COAT,14)
		for y:float in [.042,.251]:
			sleeve(p+Y*y,Y,.026,.066,INK,14)
		sleeve(p+Y*.214,Y,.021,.064,cap,14)
		sleeve(p+Y*.277,Y,.028,.045,SATIN)
		sleeve(p+Y*.305,Y,.031,.031,BRASS,6)
		hose([p+Y*.316,p+Y*(.454+i*.074),p+Y*(.506+i*.074)+X*.044,
			Vector3(.574,1.435+i*.074,.249),Vector3(.645,1.435+i*.074,.194),Vector3(.645,1.435+i*.074,.091)],.014,cap)
	# Articulated monitor brace and bundled signal leads. The support
	# connects to the power spine underneath the existing display.
	hose([Vector3(-.917,.931,.313),Vector3(-.917,1.483,.313),Vector3(-.864,1.534,.313),
		Vector3(-.222,1.534,.313),Vector3(-.163,1.478,.313),Vector3(-.163,.957,.313)],.022,STEEL)
	for x:float in [-.917,-.163]:
		var shoe := Vector3(x,1.062,.313)
		sleeve(shoe,Y,.041,.039,SEAL)
		sleeve(shoe+Y*.039,Y,.042,.031,STRIPE)
		rod(shoe+Y*.271,shoe+Y*.271-Z*.086,.025,STEEL)
		sleeve(shoe+Y*.271,X,.066,.044,INK)
	for i in 3:
		var p := Vector3(-.661+i*.065,1.257,.257)
		hose([p,p+Z*.041,p+Z*.092-Y*.062,p+Z*.097-Y*.301,p-Y*.319-Z*.044],.012,INK if i!=1 else BRASS)
	# Sample transport cassette with captive caps and a retaining latch.
	var box := Vector3(.66,.913,-.335)
	lid(box,Vector3(.497,.136,.042),.038,SEAL,TOP)
	lid(box+Y*.026,Vector3(.472,.116,.049),.036,FACE,TOP)
	for i in 5:
		var cap := box+X*((i-2)*.084)+Y*.055
		sleeve(cap,Y,.037,.034,INK,12)
		sleeve(cap+Y*.024,Y,.026,.028,JADE if i<3 else TAPE,12)
		sleeve(cap+Y*.041,Y,.012,.021,SATIN,12)
	# Toe-space service umbilical, drawn clear of the drawer pulls.
	hose([Vector3(-.778,.093,-.281),Vector3(-.778,.093,-.391),Vector3(-.718,.093,-.413),
		Vector3(.718,.093,-.413),Vector3(.778,.093,-.391),Vector3(.778,.093,-.281)],.022,STEEL)
	for s:float in SIDES:
		sleeve(Vector3(s*.545,.093,-.413),X,.279,.027,SEAL)
		for x:float in [.314,.701]:
			lid(Vector3(s*x,.103,-.371),Vector3(.072,.109,.135),.019,INK,FRONT)
			sleeve(Vector3(s*x,.103,-.439),Z,.016,.021,BRASS,6)
		# Recessed hinges on the valve cabinet and rails on the sample drawers.
		for y:float in [.291,.69]:
			sleeve(Vector3(-.473+s*.39,y,-.397),Y,.112,.018,STEEL)
			sleeve(Vector3(-.473+s*.39,y,-.397),Y,.027,.02,SATIN)
		for y:float in [.302,.494,.686]:
			sleeve(Vector3(.473+s*.331,y,-.391),Z,.018,.015,STEEL,6)


func mess() -> void:
	# Vacuum coffee pot on the magnetic pad between the two real meals.
	var foot := Vector3(.008,.716,-.251)
	sleeve(foot+Y*.009,Y,.021,.094,SEAL,20)
	sleeve(foot+Y*.028,Y,.024,.078,STEEL,20)
	sleeve(foot+Y*.093,Y,.122,.071,SATIN,20)
	sleeve(foot+Y*.089,Y,.087,.072,JADE,20)
	sleeve(foot+Y*.164,Y,.021,.076,SEAL,20)
	sleeve(foot+Y*.181,Y,.019,.071,COAT,20)
	sleeve(foot+Y*.196,Y,.015,.039,STRIPE,16)
	hose([foot+Vector3(.061,.157,0),foot+Vector3(.104,.157,0),foot+Vector3(.121,.14,0),
		foot+Vector3(.121,.064,0),foot+Vector3(.101,.051,0),foot+Vector3(.064,.051,0)],.011,INK)
	hose([foot+Vector3(-.046,.121,0),foot+Vector3(-.089,.155,0),foot+Vector3(-.108,.176,0)],.016,STEEL)
	# Underslung foot bars and folding seat release levers.
	for s:float in SIDES:
		var bar := Vector3(0,.174,s*.319)
		hose([bar-X*.646-Y*.061,bar-X*.592,bar+X*.592,bar+X*.646-Y*.061],.019,SATIN)
		for t:float in SIDES:
			sleeve(bar+X*t*.315,X,.378,.023,SEAL)
			sleeve(bar+X*t*.119,X,.017,.026,BRASS)
			var hinge := Vector3(t*.646,.323,s*.691)
			lid(hinge,Vector3(.223,.098,.074),.028,STEEL)
			sleeve(hinge+Z*s*.036,Z,.021,.038,INK,12)
			sleeve(hinge+Z*s*.05,Z,.017,.022,SATIN,6)
			block(hinge-X*t*.121+Z*s*.035,Vector3(.117,.028,.03),STRIPE)
			# Stitched cushion welts.
			rod(Vector3(t*.082,.451,s*.731),Vector3(t*.823,.451,s*.731),.008,FACE)


func bunk() -> void:
	# A folded flight blanket and a strapped bolster at the foot. No
	# mounting on the personal drawer or its two moving number plates.
	var bundle := Vector3(-.728,.858,.029)
	for i in 3:
		lid(bundle+Y*(.033*i)+X*(.013*i),Vector3(.55-.012*i,.672,.042),.073,SILK if i!=1 else FACE,TOP)
		sleeve(bundle+Y*(.033*i)+X*.244,Z,.566,.023,SILK if i!=1 else FACE)
	for s:float in SIDES:
		var strap := bundle+Z*s*.196+X*.01
		block(strap+Y*.088,Vector3(.534,.008,.053),INK)
		block(strap+X*.26+Y*.035,Vector3(.017,.104,.053),INK)
		block(strap-X*.267+Y*.035,Vector3(.023,.104,.053),INK)
		lid(strap+X*.146+Y*.098,Vector3(.074,.079,.015),.012,SATIN,TOP)
		block(strap+X*.15+Y*.109,Vector3(.046,.012,.046),STRIPE)
		var foot := Vector3(.098,.683,s*.426)
		rod(foot-X*.994,foot+X*.913,.016,INK)
		for x:float in [-.974,-.371,.331,.912]:
			sleeve(foot+X*x,X,.056,.021,FACE)
	# A notebook and the elastic holding it to the cover.
	lid(bundle+Y*.098,Vector3(.167,.247,.025),.017,BRASS,TOP)
	lid(bundle+Y*.114,Vector3(.151,.231,.013),.016,INK,TOP)
	block(bundle+Y*.123-Z*.061,Vector3(.161,.007,.017),TAPE)


func greenhouse() -> void:
	# Irrigation rails over the two plant trays. Neither the water lines
	# nor the nozzles are attached to the changing growth-stage meshes.
	for s:float in SIDES:
		var p := Vector3(s*.958,.115,-.342)
		rod(p,p+Y*1.812,.023,STEEL)
		for h:float in [.178,.438,1.148,1.476]:
			var clip := p+Y*h
			sleeve(clip,Y,.047,.033,INK)
			rod(clip,clip-X*s*.079,.023,BRASS)
	for y:float in [.885,1.853]:
		var bar := Vector3(0,y,-.329)
		rod(bar-X*.963,bar+X*.963,.023,JADE)
		for x:float in [-.57,0.,.57]:
			var tee := bar+X*x
			sleeve(tee,X,.076,.034,STEEL)
			sleeve(tee-Y*.032,Y,.044,.024,BRASS,6)
			sleeve(tee-Y*.061,Y,.029,.016,INK)
			for t:float in SIDES:
				var clamp := tee+X*t*.185
				block(clamp+Y*.057,Vector3(.042,.167,.082),INK)
				sleeve(clamp-Z*.047,Z,.023,.017,SATIN,6)

extends "res://scripts/frontier/orbit/structure_drawing.gd"
## Small fittings on the blank axial cheeks and exterior service rails.
## One fixed mesh and one moving mesh per bay. Drives use the host
## assembly's sample clock, power state and existing luminous coatings.
const TYPES := ["lab","workshop","farm","gallery","habitat","rack"]
const CODES := [ROBIN,COPPER,LIME,INDIGO,ORANGE,HONEY]
const FIT := &"bay_fittings"
var serial := 0
var fine := false
var station := Transform3D.IDENTITY


static func furnish(root: Node3D, kind: String, quality: int, index: int) -> void:
	var hull := root as Assembly
	if not hull or hull.kind != kind or kind not in TYPES or hull.has_meta(FIT):return
	var drawing := new()
	drawing.unit = hull
	drawing.serial = index
	drawing.fine = quality >= 2
	drawing._install(kind)
	hull.set_meta(FIT,true)


func _install(kind: String) -> void:
	var dye: Color = CODES[TYPES.find(kind)]
	# The nearest clear edges are x = 1.826 (transfer ring) and
	# z = -4.16 (side fittings). Stay on the solid z = -4.50 end wall.
	if kind not in ["rack","workshop"]:
		frame = Transform3D(Basis.IDENTITY,Vector3(2.242,.134,-4.5))
		_clips(dye,kind)
		station = Transform3D(Basis.IDENTITY,Vector3(-2.242,0.,-4.5))
		frame = station
		lid(Z*.025,Vector3(.646,1.705,.054),.081,FACE)
		lid(Z*.063,Vector3(.594,1.619,.034),.074,INK)
		block(Vector3(0.,.743,.084),Vector3(.423,.047,.017),dye)
		for s: float in SIDES:
			sleeve(Vector3(s*.259,0.,.091),Y,1.352,.012,SILVER,6)
		handle(Vector3(0.,-.708,.084),.41,.063,dye,Basis.IDENTITY,.012)
	match kind:
		"lab":_spectrometer()
		"workshop":_pump()
		"farm":_feed()
		"gallery":_orrery()
		"habitat":_tea()
		"rack":_reader()


func _clips(dye: Color, kind: String) -> void:
	# Magnetic retainers keep field notes and sample cards out of the
	# ventilation stream. The watch colour and clips vary by bay.
	lid(Z*.024,Vector3(.563,1.18,.051),.067,GRAPHITE)
	for i in 3:
		var side := -1. if (i+serial)%2 == 0 else 1.
		var p := Vector3(.016*side,.375-i*.374,.062)
		var b := Basis(Z,.048*side)
		block(p,Vector3(.415,.307,.014),CERAMIC,b)
		block(p+b.y*.148+Z*.023,Vector3(.159,.052,.035),dye,b)
		if kind in ["gallery","habitat"]:
			# Small instant photographs of the lunar ridge and Earth.
			block(p+Z*.011,Vector3(.371,.214,.012),INDIGO,b)
			sleeve(p+b.x*(.098*side)+b.y*.036+Z*.021,Z,.008,.042,
				LENS if i == 1 else MICA,10)
			block(p-b.y*.064+Z*.022,Vector3(.344,.061,.012),STEEL,b)
			for k in 3:
				var slope := b*Basis(Z,(k-1)*.266)
				var crest := p+b.x*(k-1)*.102-b.y*.037+Z*(.028+k*.002)
				block(crest,Vector3(.116,.048,.009),FACE,slope)
		else:
			# Three retained test strips beside the written observations.
			for k in 3:
				var line := p+b.y*(.052-k*.069)+Z*.011
				var width := .124+.028*posmod(serial+i+k,4)
				block(line-b.x*.064,Vector3(width,.015,.009),GRAPHITE,b)
				block(line+b.x*.131,Vector3(.043,.041,.01),dye if k%2 else HONEY,b)
		if fine:
			for s: float in SIDES:
				sleeve(p+X*(s*.236)+Y*.151,Z,.024,.016,SATIN,8)


func _mount(label: String, point: Vector3) -> Node3D:
	release("BayEquipment",[],29.,false)
	return pivot(label,station*point,station.basis)


func _drive(part: Node3D, rate: float, axis := Z, stroke := 0.) -> void:
	release("Indicator",[],28.,false,unit.signal_paint,part)
	# Assembly.Drive takes rotation axes in part space and slide
	# directions in parent space. Its unpowered state holds the last pose.
	var motion := station.basis*axis if stroke > 0. else axis
	unit.motor(part,motion,rate,stroke,stroke>0.)


func _spectrometer() -> void:
	# A slit scans the emission bands. The reference blanks and large
	# sample carousel on the side wall remain independently accessible.
	lid(Y*.306+Z*.095,Vector3(.464,.625,.032),.046,CARBON)
	for i in 15:
		var x := (i-7)*.026
		var length := .072+.32*pow(sin(i*2.39+.42),2.)
		var p := Vector3(x,.071+length*.5,.116)
		var shade: Color = [INDIGO,ROBIN,LIME,HONEY,ORANGE][floori(i/3.)]
		block(p,Vector3(.016,length,.008),shade)
		if i%3 == 1:block(p+Y*(length*.5+.014),Vector3(.018,.011,.008),LENS)
	for i in 3:
		var p := Vector3((i-1)*.153,-.201,.121)
		sleeve(p,Y,.276,.052,SILVER,8)
		sleeve(p+Y*.115,Y,.038,.059,ROBIN,8)
		sleeve(p-Y*.058,Y,.036,.057,SEAL,8)
	grille(Y*-.491+Z*.098,.398,.185,4)
	var carriage := _mount("Slit",Y*.306+Z*.145)
	block(Vector3.ZERO,Vector3(.034,.561,.023),STEEL)
	block(Z*.013,Vector3(.011,.521,.008),LENS)
	for s: float in SIDES:
		block(Y*(s*.27),Vector3(.075,.061,.056),COPPER)
	_drive(carriage,.87,X,.179)


func _feed() -> void:
	# A peristaltic recirculator with a replaceable hose and two visible
	# pump rollers. The adjacent root cassettes own their existing sweeps.
	var hub := Y*.39+Z*.105
	sleeve(hub,Z,.043,.223,CARBON,16)
	hoop(hub+Z*.037,.175,.198,.026,LIME,Basis.IDENTITY,16)
	for s: float in SIDES:
		var line := X*(s*.137)
		hose([hub+line+Z*.037-Y*.123,line+Z*.144-Y*.022,
			line+Z*.154-Y*.467,line+Z*.124-Y*.547],.014,JADE if s>0. else COPPER,6)
		sleeve(line-Y*.25+Z*.145,Y,.343,.055,CERAMIC,8)
		for t: float in SIDES:
			sleeve(line-Y*(.25+t*.161)+Z*.145,Y,.051,.065,STEEL,8)
		for j in 4:
			var point := line-Y*(.167+j*.055)+Z*.202
			block(point,Vector3(.048,.022,.012),LENS if j == 0 else LAGOON)
	var pump := _mount("HosePump",hub+Z*.067)
	sleeve(Vector3.ZERO,Z,.053,.057,COPPER,12)
	block(Vector3.ZERO,Vector3(.26,.047,.022),SATIN)
	for s: float in SIDES:
		sleeve(X*(s*.121),Z,.054,.053,FACE,10)
		sleeve(X*(s*.121)+Z*.029,Z,.011,.019,LENS if s > 0. else SILVER,8)
	_drive(pump,1.98)


func _orrery() -> void:
	# A mechanical teaching model and star cards beside the finder.
	var centre := Y*.365+Z*.109
	sleeve(centre,Z,.055,.236,INDIGO,24)
	hoop(centre+Z*.033,.206,.22,.026,COPPER,Basis.IDENTITY,24)
	sleeve(centre+Z*.056,Z,.067,.082,ROBIN,16)
	block(centre+Z*.092,Vector3(.126,.026,.014),MICA,Basis(Z,.37))
	for i in 12:
		var angle := Basis(Z,i*PI/6.)
		block(centre+angle.y*.217+Z*.048,Vector3(.01,.036,.011),
			LENS if i%3==0 else STEEL,angle)
	for i in 2:
		var p := Y*(-.083-i*.334)+Z*.098
		lid(p,Vector3(.438,.29,.032),.032,INDIGO)
		var previous := Vector3.ZERO
		for j in 6:
			var star := p+Vector3((j-2.5)*.06,.09*sin(i*4.+j*2.21),.021)
			if j:rod(previous,star,.003,ROBIN,5)
			sleeve(star,Z,.012,.018 if j%3==1 else .009,LENS,6)
			previous = star
	var moon := _mount("Orrery",centre+Z*.058)
	block(X*.129,Vector3(.091,.01,.01),BRASS)
	sleeve(X*.159,Z,.048,.033,MICA,12)
	_drive(moon,.353)


func _tea() -> void:
	# The shared tea locker uses a sprung minute dial and two sippers.
	var p := Y*.423+Z*.121
	sleeve(p,Z,.068,.191,SEAL,16)
	hoop(p+Z*.042,.166,.192,.031,COPPER,Basis.IDENTITY,20)
	for i in 12:
		var b := Basis(Z,i*PI/6.)
		block(p+b.y*.138+Z*.047,Vector3(.016,.034,.013),MICA,b)
	for s: float in SIDES:
		var pack := X*(s*.108)-Y*.241+Z*.133
		lid(pack,Vector3(.187,.433,.113),.054,ROBIN if s>0 else ORANGE)
		block(pack+Z*.062,Vector3(.141,.112,.018),MICA)
		block(pack+Z*.073,Vector3(.081,.017,.011),INK)
		hose([pack+Y*.163,pack+Y*.288,pack+X*.034+Y*.347],.014,CERAMIC,6)
		sleeve(pack+Y*.218,Y,.06,.034,STEEL,8)
	block(Y*-.378+Z*.202,Vector3(.47,.063,.034),GRAPHITE)
	var timer := _mount("GalleyTimer",p+Z*.075)
	block(Y*.071,Vector3(.021,.131,.014),HONEY)
	sleeve(Vector3.ZERO,Z,.036,.034,LENS,10)
	_drive(timer,-TAU/60.)


func _pump() -> void:
	# Two outboard extractor guards on the vacuum cell plinth.
	for s: float in SIDES:
		frame = Transform3D(AFT,Vector3(s*2.805,-1.951,-4.859))
		lid(Z*.038,Vector3(.689,.961,.081),.082,STEEL)
		if s < 0.:
			grille(Z*.094,.583,.572,8)
			continue
		station = frame
		sleeve(Z*.093,Z,.046,.303,SEAL,16)
		hoop(Z*.128,.231,.292,.091,COPPER,Basis.IDENTITY,16)
		for t: float in SIDES:
			block(Y*(t*.382)+Z*.085,Vector3(.419,.061,.028),HONEY)
	var fan := _mount("RecoveryPump",Z*.153)
	for i in 6:
		var b := Basis(Z,i*TAU/6.)
		block(b.x*.13,Vector3(.167,.048,.036),SILVER if i else HONEY,b*Basis(Z,.29))
	sleeve(Vector3.ZERO,Z,.071,.071,GRAPHITE,10)
	_drive(fan,1.767)


func _reader() -> void:
	# Stay on the outside face of the middle rail. No fake freight.
	for s: float in SIDES:
		frame = Transform3D(RIGHT if s>0. else LEFT,Vector3(4.752*s,0.,-.605))
		lid(Z*.016,Vector3(2.084,.206,.038),.044,SEAL)
		for j in 3:
			var p := X*((j-1)*.63)+Z*.043
			block(p,Vector3(.474,.139,.015),MICA)
			for k in 11:
				var w := .009+.009*posmod(k*7+j+serial,3)
				block(p+X*((k-5)*.037)+Z*.01,Vector3(w,.106,.011),INK)
		if s > 0.:station = frame
	var eye := _mount("SealReader",Z*.093)
	block(Vector3.ZERO,Vector3(.119,.207,.055),ORANGE)
	block(Z*.031,Vector3(.038,.161,.014),LENS)
	_drive(eye,.633,X,.917)

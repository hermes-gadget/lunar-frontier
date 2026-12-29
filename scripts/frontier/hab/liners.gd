extends "res://scripts/frontier/hab/milling.gd"
## Pressure liners and overhead service spaces. X is across the aisle,
## the shell's front is -Z. The removable headliners face down.
const CEILING := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const FLOOR := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)


func _extractor(at:Vector3,reach:float) -> void:
	lid(at,Vector3(reach*2.62,reach*2.62,.124),reach*.37,FACE,CEILING)
	sleeve(at-Y*.064,Y,.061,reach,INK,24)
	sleeve(at-Y*.094,Y,.041,reach*.88,SEAL,24)
	for i in 10:
		var blade := Basis(Y,i*TAU/10)
		var p := at-Y*.119+blade.x*reach*.533
		block(p,Vector3(reach*.511,.025,reach*.132),STEEL,blade*Basis(Y,.396))
	sleeve(at-Y*.136,Y,.037,reach*.278,FACE,12)
	sleeve(at-Y*.158,Y,.016,reach*.157,BRASS,6)
	for s:float in SIDES:
		for t:float in SIDES:
			sleeve(at+Vector3(reach*s,-.064,reach*t),Y,.029,.027,INK,6)


# Light traps and removable filters in the upper corner. The contact
# blocks at each end take a contrasting folded grab loop.
func _filter(at:Vector3) -> void:
	lid(at,Vector3(.366,1.367,.147),.08,FACE,CEILING)
	lid(at-Y*.079,Vector3(.277,1.121,.045),.064,SEAL,CEILING)
	for j in 15:
		block(at+Vector3(0,-.108,-.49+.07*j),Vector3(.238,.018,.043),STEEL,Basis(X,.37))
	for t:float in SIDES:
		var eye := at+Z*t*.614
		block(eye-Y*.077,Vector3(.184,.046,.089),INK)
		hose([eye-X*.064-Y*.083,eye-X*.064-Y*.152,eye+X*.064-Y*.152,eye+X*.064-Y*.083],.014,STRIPE)


func liner(annex:bool) -> void:
	var beam := 1.976 if annex else 1.184
	var ceiling := 2.859 if annex else 2.806
	for s:float in SIDES:
		var root := Vector3(s*beam,ceiling,0)
		rod(root-Z*4.509,root+Z*4.509,.045,INK)
		rod(root+X*s*.097-Z*4.509,root+X*s*.097+Z*4.509,.033,BRASS)
		for z:float in [-4.316,-2.328,0.,2.328,4.316]:
			var shoe := root+X*s*.046+Z*z
			block(shoe+Y*.071,Vector3(.286,.25,.143),STEEL)
			lid(shoe-Y*.051,Vector3(.244,.163,.062),.032,FACE,CEILING)
			sleeve(shoe-Y*.092,Y,.036,.034,INK,6)
		for z:float in [-3.439,-1.153,1.153,3.439]:
			var loop := root+Z*z
			hose([loop-Z*.437,loop-Y*.13-Z*.376,loop-Y*.13+Z*.376,loop+Z*.437],.024,STEEL)
			sleeve(loop-Y*.13,Z,.436,.029,STRIPE)
			for t:float in SIDES:
				sleeve(loop-Y*.13+Z*t*.252,Z,.038,.031,SEAL)
		# Individually removable kick plates and guide lights stay
		# outside the central path. No changes to the walk surface.
		var rail := Vector3(s*.975,.006,0)
		for j in 8:
			var anchor := rail+Z*((j-3.5)*1.093)
			lid(anchor,Vector3(.11,.292,.018),.029,STEEL,FLOOR)
			lid(anchor+Y*.011,Vector3(.061,.208,.008),.016,INK,FLOOR)
			block(anchor+Y*.017,Vector3(.024,.006,.139),LENS)
		if annex:
			for z:float in [-3.44,0.,3.44]:
				_filter(Vector3(s*2.237,2.949,z))
		else:
			_lock_liner(s)
	for z:float in [-2.331,0.,2.331]:
		var splice := Vector3(0,ceiling+.042,z)
		block(splice,Vector3(beam*2,.131,.156),INK)
		lid(splice-Y*.064,Vector3(beam*1.851,.121,.047),.034,FACE,CEILING)
		for s:float in SIDES:
			block(splice+X*s*.527-Y*.093,Vector3(.312,.015,.051),LENS)
		sleeve(splice-Y*.093,Y,.026,.038,BRASS,6)
	for z:float in [-3.368,3.368]:
		_extractor(Vector3(0,ceiling+.071,z),.24)
	if not annex:_extractor(Vector3(0,2.579,-6.708),.197)


func _lock_liner(s:float) -> void:
	var start := Vector3(s*1.038,2.362,-7.924)
	hose([start+X*s*.217,start+X*s*.048,start+Z*.137,start+Z*2.372,
		start+X*s*.056+Z*2.481,start+X*s*.253+Z*2.481],.059,STEEL,10)
	rod(start+Z*.073-X*s*.114,start+Z*2.431-X*s*.114,.032,BRASS)
	for z:float in [.141,.717,1.842,2.381]:
		var saddle := start+Z*z
		block(saddle+Y*.063,Vector3(.379,.219,.095),INK)
		sleeve(saddle-Y*.052,Y,.041,.037,FACE,6)
	hose([start+Z*.736,start+Z*.83-Y*.111,start+Z*1.695-Y*.111,start+Z*1.789],.023,SATIN)
	sleeve(start+Z*1.262-Y*.111,Z,.479,.032,STRIPE)
	var rail := Vector3(s*.997,.006,-6.696)
	lid(rail,Vector3(.163,3.04,.023),.057,STEEL,FLOOR)
	for j in 9:
		var p := rail+Z*(.327*(j-4))
		block(p+Y*.013,Vector3(.097,.012,.184),SEAL,Basis(Y,-s*.192))
		if j%2==0:block(p+Y*.021,Vector3(.046,.008,.141),LENS,Basis(Y,-s*.192))


# Eight metre living modules and control rooms share the same overhead
# feeds. Ducts are stepped around the watch station's panoramic glazing.
func module(control:bool) -> void:
	for s:float in SIDES:
		var line := Vector3(s*1.208,3.567,0)
		for t:float in SIDES:
			var p := line+X*t*.112
			hose([p-Z*3.732+Y*.141,p-Z*3.529,p+Z*3.529,p+Z*3.732+Y*.141],
				.077 if s==t else .059,STEEL if s==t else BRASS,10)
		for i in 7:
			var p := line+Z*((i-3)*1.087)
			block(p+Y*.088,Vector3(.489,.311,.267),INK)
			lid(p-Y*.074,Vector3(.466,.231,.056),.051,FACE,CEILING)
			for t:float in SIDES:
				sleeve(p-Y*.112+X*.141*t,Y,.041,.038,STEEL,6)
		for t:float in SIDES:
			_extractor(Vector3(s*2.41,3.702,t*2.31),.371)
			_filter(Vector3(s*2.41,3.702,t*.758))
		# Service trunk over the lockers. Shallow end lights are part
		# of the active room circuit and follow all four lamp settings.
		for t:float in SIDES:
			var rail := Vector3(s*3.446,3.59,t*2.505)
			lid(rail,Vector3(.44,1.819,.316),.131,INK,CEILING)
			lid(rail-Y*.163,Vector3(.298,1.603,.068),.097,COAT,CEILING)
			lid(rail-Y*.206,Vector3(.176,1.413,.047),.057,LENS,CEILING)
			for j in 4:
				block(rail-Y*.232+Z*((j-1.5)*.31),Vector3(.277,.029,.041),STEEL)
	for wall in 4:
		frame = Transform3D(Basis(Y,wall*PI*.5),Vector3.ZERO)
		# Narrow expansion joint and tie-downs in the original wall
		# between the hatch controls and the side window reveal.
		if not control or wall==2:
			for s:float in SIDES:
				var root := Vector3(s*1.965,.153,-3.628)
				block(root+Y*1.608-Z*.047,Vector3(.106,3.167,.193),INK)
				rod(root,root+Y*3.246,.036,BRASS)
				for y:float in [.079,.769,1.984,2.831,3.216]:
					var point := root+Y*y
					lid(point,Vector3(.171,.136,.141),.033,FACE)
					sleeve(point+Z*.072,Z,.047,.029,STEEL,6)
				var ankle := Vector3(s*1.422,.157,-3.666)
				lid(ankle,Vector3(.733,.135,.143),.043,INK)
				block(ankle+Z*.076,Vector3(.378,.022,.025),LENS)
				for t:float in SIDES:
					block(ankle+X*t*.287+Z*.079,Vector3(.038,.088,.02),STRIPE,Basis(Z,-.37))
		# The sill follows the diagonal pane corners. The main nameplate
		# and the separate crew wall print both retain their clear faces.
		if control and wall==0:continue
		var knee := Vector3(3.55,.419,-3.661)
		hose([knee-Z*.104,knee+Y*.074,knee+Y*2.679,knee+Y*2.774-Z*.102],.05,STEEL)
		for y:float in [.208,1.28,2.544]:
			lid(knee+Y*y-Z*.023,Vector3(.199,.154,.189),.05,INK)
			sleeve(knee+Y*y+Z*.082,Z,.028,.036,FACE,6)

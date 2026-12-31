extends RefCounted
## Small screen prints on the spare panel beside a room's rear hatch.
## The wall engraving and field book proof use the same ink separations.
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")
const TITLES := ["Bare wall","Earthrise","First light","Third place","Night garden","Ascent",
	"Blue seam","Switchback","Long watch","Ice road","Crossing","Full circle",
	"Daybreak","Second light","Formation","Freight yard"]
const NOTES := ["","SOUTH POLE","LUNAR DAWN","CREW QUARTERS","FIRST HARVEST","FLIGHT SERIES",
	"UNDERGROUND","ORE EXPRESS","FAR SIGNAL","CRATER DRIVE","EARTHBOUND","EIGHTY RECORDS",
	"QUICK TURN","TWO TOWERS","TRIPLE WATCH","SURFACE SERVICE"]
const SERIES := 6
const FLEET := 12
const YARD := 15
const MILESTONES := [1,5,15,30,50,80]
const SCALE := .002
const PAPER := Color("fff4d9")
const NAVY := Color("142735")
const INK := Color("233e48")
const COPPER := Color("ee652c")
const GOLD := Color("ffa640")
const MIST := Color("bed7d0")
const SEA := Color("42989e")
const LEAF := Color("2e6866")
static var _blocks:={}
static var _meshes:={}
var blocks:=[]

static func available(w)->Array:
	var keys:=[0,1,2]
	if w.career.crew:keys.append(3)
	if w.hab.galley.harvests:keys.append(4)
	if w.port.flights:keys.append(5)
	var filed:int=w.ops.collection.notes.size()
	for i in MILESTONES.size():
		if filed>=MILESTONES[i]:keys.append(SERIES+i)
	if w.port.flights>3:
		for i in Trials.earned(w.port.history):keys.append(FLEET+i)
	if w.career.contract>=w.career.YARD_DELIVERIES:keys.append(YARD)
	return keys

static func survey_hint(filed:int)->String:
	for i in MILESTONES.size():
		var left:int=MILESTONES[i]-filed
		if left>0:
			var count:="one more log" if left==1 else "%d more logs"%left
			if filed==0:count="your first log"
			return "Transcribe %s for %s."%[count,TITLES[SERIES+i]]
	return "All six survey prints collected."

static func next_print(w,key:int,direction:int)->int:
	var keys:=available(w)
	return keys[posmod(keys.find(key)+direction,keys.size())]

func _ink(color:Color,coords:Array)->void:
	var path:=PackedVector2Array()
	for i in range(0,coords.size(),2):path.append(Vector2(coords[i],coords[i+1]))
	blocks.append([color,path])

func _box(color:Color,x:float,y:float,w:float,h:float)->void:
	_ink(color,[x,y,x+w,y,x+w,y+h,x,y+h])

func _disc(color:Color,x:float,y:float,r:float,n:=36)->void:
	var points:=PackedVector2Array()
	for i in n:points.append(Vector2(x,y)+Vector2.RIGHT.rotated(TAU*i/n)*r)
	blocks.append([color,points])

func _earthrise()->void:
	_disc(SEA,159,193,76)
	_ink(MIST,[85,176,101,145,122,127,155,117,189,124,205,133,175,130,161,139,133,135,147,146,134,151,128,168,104,163])
	_ink(PAPER,[91,163,107,138,144,118,159,117,133,126,119,143,128,147,106,148])
	_ink(MIST,[84,198,106,192,111,202,136,196,170,210,155,213,155,226,139,238,135,254,123,231,124,221,106,213,87,217])
	_ink(PAPER,[115,172,179,155,201,158,223,171,188,165,155,175,147,170])
	_ink(LEAF,[158,188,177,174,191,183,221,176,232,210,216,228,206,207,184,208,175,198])
	_ink(NAVY,[198,128,218,143,233,172,237,211,223,237,184,266,116,272,153,256,191,236,210,206,214,170])
	_ink(MIST,[18,291,65,265,89,270,101,258,123,267,195,250,210,253,251,231,282,220,282,353,18,353])
	_ink(SEA,[18,312,64,268,51,287,74,279,81,287,135,273,193,255,167,278,215,272,239,249,282,219,282,353,18,353])
	_ink(INK,[18,320,82,301,111,312,144,301,196,306,255,254,282,247,282,353,18,353])
	_ink(NAVY,[18,333,114,326,175,338,253,307,282,311,282,353,18,353])
	_ink(COPPER,[42,318,194,309,109,317])

func _dawn()->void:
	for i in 6:
		var d:=i*7
		_disc(COPPER if i%2==0 else INK,166,219,105-d,60)
	_disc(GOLD,166,219,64)
	_ink(PAPER,[18,271,54,254,83,232,96,234,139,194,171,217,185,213,225,256,257,253,282,241,282,353,18,353])
	_ink(MIST,[18,274,82,234,84,241,99,236,132,206,118,230,145,213,162,230,167,226,188,249,184,225,209,257,282,244,282,353,18,353])
	_ink(SEA,[18,299,76,269,143,208,136,234,182,258,202,243,273,272,282,270,282,353,18,353])
	_ink(INK,[18,316,84,277,117,283,137,264,180,242,217,280,251,271,282,298,282,353,18,353])
	_ink(NAVY,[18,309,73,294,130,315,184,287,206,298,261,240,282,245,282,353,18,353])
	for i in 3:
		_ink(COPPER,[40+23*i,333,50+23*i,326,54+23*i,326,47+23*i,333])

func _home()->void:
	_disc(GOLD,237,142,21)
	_ink(SEA,[18,265,84,193,95,198,153,256,198,230,227,240,282,210,282,353,18,353])
	_ink(LEAF,[18,266,84,193,72,228,98,211,116,254,209,258,265,225,282,219,282,353,18,353])
	_ink(INK,[18,250,61,225,129,263,150,258,221,268,282,239,282,353,18,353])
	_ink(NAVY,[18,301,159,289,282,292,282,353,18,353])
	for x in [75,210]:
		_box(COPPER,x,267,4,41)
		_box(MIST,x-7,307,18,3)
	_box(PAPER,193,160,2,72)
	_disc(COPPER,194,159,4)
	_box(MIST,189,196,11,29)
	_ink(MIST,[55,244,75,225,209,225,232,246,232,272,218,286,68,286,55,273])
	_ink(PAPER,[55,244,76,225,210,225,227,243,151,237,88,242,72,253,55,255])
	_box(COPPER,55,263,177,6)
	_box(INK,88,225,6,61)
	_box(INK,196,225,6,61)
	for x in [106,139,172]:
		_box(NAVY,x-2,245,19,14)
		_box(GOLD,x,247,15,10)
	_ink(MIST,[95,324,235,318,205,325,170,322])

func _garden()->void:
	_disc(COPPER,206,163,41)
	_disc(NAVY,218,154,35)
	for i in 4:
		var y:=292-i*41
		var r:=112-i*17
		_ink(SEA if i%2 else LEAF,[147,y,147-r,y-7,130-r,y-55,116,y-40,149,y-13])
		_ink(MIST if i%2 else SEA,[151,y-12,169,y-22,160+r,y-48,144+r,y-9,151,y])
		_ink(PAPER,[150,y-1,159+r,y-39,150,y-7,143-r,y-39])
	_ink(MIST,[150,172,124,141,146,109,166,133])
	_box(PAPER,147,147,5,189)
	_box(COPPER,18,310,264,43)
	_box(INK,18,315,264,38)
	_ink(PAPER,[149,311,105,337,147,319,161,346,152,319,192,339])
	for x in [49,79,236,250]:_disc(GOLD,x,331,3,7)

func _ascent()->void:
	_disc(COPPER,115,225,86)
	_ink(PAPER,[136,229,206,136,242,114,232,157,164,248])
	_ink(MIST,[148,236,242,114,232,157,164,248])
	_ink(INK,[166,190,207,135,233,119,213,141,186,190])
	_ink(NAVY,[119,233,126,203,158,194,162,200])
	_ink(NAVY,[166,233,190,214,185,245,161,265])
	_ink(GOLD,[129,227,164,249,112,295,54,339])
	_ink(PAPER,[140,230,154,239,88,296])
	for x in [50,89,141,169,211,251]:
		_disc(MIST,x,320,31)
		_disc(SEA,x,329,22)
	_box(SEA,18,330,264,23)

# The second set hangs on the same fittings as the settlement prints.
# Its six designs are earned from survey records, wherever they were found.
func _beam(col:Color,a:Vector2,b:Vector2,width:float)->void:
	var n:=(b-a).normalized().orthogonal()*(width*.5)
	blocks.append([col,PackedVector2Array([a+n,b+n,b-n,a-n])])

func _seam()->void:
	# Angular basalt, an ice-blue crystal and a headlamp in silhouette.
	_ink(LEAF,[18,251,47,213,100,200,140,155,207,162,246,213,282,187,282,353,18,353])
	_ink(SEA,[18,265,44,242,83,228,140,206,251,222,282,201,282,353,18,353])
	_ink(INK,[18,94,282,94,282,186,263,140,234,134,187,108,121,128,101,146,84,154,69,199,50,204,18,256])
	_ink(NAVY,[18,94,183,94,106,112,79,139,42,153,18,209])
	_ink(NAVY,[282,118,282,338,234,289,219,201,249,242,267,222])
	_ink(PAPER,[92,251,179,156,225,302])
	for q in [[216,282,25,60,30],[147,306,42,89,-35],[180,310,45,143,14]]:
		var x:float=q[0]
		var y:float=q[1]
		var w:float=q[2]*.5
		var h:float=q[3]
		var dx:float=q[4]
		var top:=x+dx
		_ink(LEAF,[x-w,y,top-w,y-h+19,top,y-h,top+w,y-h+28,x+w,y])
		_ink(MIST,[x-w,y,top-w,y-h+19,top,y-h+32,x+2,y])
		_ink(PAPER,[top-w,y-h+19,top,y-h,top+w,y-h+28,top,y-h+32])
		_beam(SEA,Vector2(top,y-h+32),Vector2(x+2,y),3.)
	_ink(INK,[18,290,48,247,76,293,134,285,173,297,208,279,243,286,282,258,282,353,18,353])
	_ink(NAVY,[18,314,80,290,125,314,159,312,192,334,282,302,282,353,18,353])
	_disc(COPPER,85,252,10)
	_box(GOLD,88,248,9,6)
	_box(COPPER,77,262,14,20)
	_box(GOLD,71,259,6,18)
	_beam(COPPER,Vector2(81,280),Vector2(75,299),6.)
	_beam(COPPER,Vector2(88,280),Vector2(94,298),6.)
	_beam(PAPER,Vector2(97,269),Vector2(104,299),2.)

func _switchback()->void:
	# Evening train on the ridge. All sleepers share the same vanishing point.
	_disc(COPPER,206,170,49)
	_ink(MIST,[18,245,79,176,107,200,130,186,168,212,224,153,282,208,282,353,18,353])
	_ink(SEA,[18,253,83,177,69,220,89,213,117,247,202,194,226,156,203,213,244,190,282,208,282,353,18,353])
	_ink(INK,[18,228,63,203,121,251,212,213,238,224,282,200,282,353,18,353])
	_ink(NAVY,[18,296,154,242,221,262,282,247,282,353,18,353])
	for i in 9:
		var d:=pow(float(i+1)/9.,2.)
		var a:=Vector2(163.,251.).lerp(Vector2(21.,344.),d)
		var b:=Vector2(190.,251.).lerp(Vector2(242.,344.),d)
		_beam(SEA,a,b,2.+5.*d)
	_ink(MIST,[162,251,169,251,58,353,41,353])
	_ink(MIST,[185,251,191,251,235,353,216,353])
	_ink(COPPER,[81,242,141,208,174,211,193,239,193,252,150,281,81,287])
	_ink(GOLD,[81,242,97,201,142,201,151,242,151,279,81,287])
	_ink(INK,[89,233,101,208,135,208,141,231])
	_box(NAVY,89,246,52,10)
	for x in [94,136]:_disc(PAPER,x,251,4)
	for i in 4:
		var x:=152+7*i
		_ink(NAVY,[x,214+i,x+4,215+i,x+10,231-i,x+6,232-i])
	_ink(INK,[81,278,151,271,193,246,193,257,152,285,81,293])
	_box(PAPER,100,263,23,4)

func _signal()->void:
	# A receiver on a tripod points at Earth just above the horizon.
	_disc(SEA,229,144,25)
	_ink(MIST,[208,132,219,121,234,121,242,128,232,126,222,132,218,142])
	_ink(PAPER,[204,146,215,153,229,150,251,141,248,151,233,158,217,157])
	_ink(LEAF,[18,240,80,193,131,218,184,214,211,178,249,204,282,180,282,353,18,353])
	_ink(SEA,[18,241,80,193,39,244,18,254])
	_ink(SEA,[169,242,211,178,207,200,221,201,211,211])
	_ink(INK,[18,285,46,258,94,275,184,247,282,226,282,353,18,353])
	_ink(NAVY,[18,305,123,282,154,297,282,261,282,353,18,353])
	for q in [[54,317],[120,294],[161,322]]:
		_beam(COPPER,Vector2(104,229),Vector2(q[0],q[1]),7.)
		_box(GOLD,q[0]-9,q[1],18,5)
	_box(GOLD,96,224,17,30)
	_ink(MIST,[59,146,174,221,157,232,123,238,97,233,75,218,62,198,56,173])
	_ink(SEA,[59,146,82,197,118,220,174,221,157,232,123,238,97,233,75,218,62,198,56,173])
	_beam(PAPER,Vector2(59,146),Vector2(174,221),5.)
	for q in [Vector2(65,150),Vector2(166,215),Vector2(102,219)]:
		_beam(GOLD,q,Vector2(161,137),2.5)
	_disc(COPPER,161,137,7)
	_beam(PAPER,Vector2(161,137),Vector2(174,124),3.)

func _ice_road()->void:
	# Two cones of light from a six-wheel survey rover below the icy rim.
	_disc(SEA,221,136,23)
	_disc(MIST,217,135,20)
	_disc(NAVY,212,131,21)
	_ink(MIST,[18,242,49,160,86,180,136,224,165,206,193,190,222,198,282,168,282,353,18,353])
	_ink(SEA,[18,245,49,160,74,202,93,212,121,246,175,222,193,190,222,198,249,190,282,168,282,353,18,353])
	_ink(LEAF,[18,188,54,215,71,229,89,220,117,245,153,237,193,190,184,221,216,210,249,226,282,215,282,353,18,353])
	_ink(INK,[18,265,87,242,147,268,216,236,230,238,282,202,282,353,18,353])
	_ink(NAVY,[18,299,82,272,147,276,188,259,232,249,282,251,282,353,18,353])
	_ink(SEA,[18,331,105,302,214,286,282,292,282,353,18,353])
	_ink(LEAF,[18,334,117,305,208,299,254,305,282,299,282,353,18,353])
	_ink(MIST,[145,276,282,259,282,311,244,308])
	_ink(PAPER,[145,276,282,272,282,291])
	_ink(INK,[18,341,81,321,141,324,214,316,282,334,282,353,18,353])
	_beam(PAPER,Vector2(58,242),Vector2(55,201),3.)
	_disc(COPPER,55,201,5)
	_box(COPPER,36,241,111,37)
	_box(GOLD,48,230,71,17)
	_box(INK,53,233,27,8)
	_ink(PAPER,[79,266,81,236,92,221,125,221,149,252,148,274,86,274])
	_ink(LEAF,[88,248,90,237,96,226,108,226,107,249])
	_ink(INK,[114,226,123,226,142,250,114,249])
	_box(COPPER,77,255,73,21)
	_box(GOLD,40,260,35,10)
	_box(PAPER,141,263,11,7)
	_box(GOLD,32,273,123,10)
	for x in [53,93,133]:
		_disc(NAVY,x,285,18,16)
		_disc(SEA,x,285,11,16)
		_disc(MIST,x,285,6,12)
		_disc(INK,x,285,3,8)

func _crossing()->void:
	# A transfer ship seen broadside, aligned with the Earth on the horizon.
	_disc(SEA,217,157,47)
	_ink(MIST,[170,150,185,122,212,110,235,114,248,123,212,124,201,134,185,136,183,151])
	_ink(LEAF,[171,157,206,150,207,164,225,171,227,185,200,178,195,192,186,190])
	_ink(PAPER,[171,165,194,159,215,164,235,157,253,140,244,165,212,170])
	_ink(INK,[186,191,208,189,238,177,252,157,256,134,264,152,260,175,241,198,222,204,200,201])
	_ink(MIST,[18,306,73,270,116,260,153,262,231,278,282,304,282,353,18,353])
	_ink(SEA,[18,309,61,281,117,265,148,270,165,267,215,279,241,295,282,304,282,353,18,353])
	_ink(LEAF,[18,327,59,291,112,277,86,289,118,293,129,286,168,276,156,297,211,291,282,319,282,353,18,353])
	_ink(INK,[18,333,75,303,102,312,153,298,182,311,234,304,282,336,282,353,18,353])
	_ink(NAVY,[18,345,112,321,135,330,175,321,226,320,268,340,282,339,282,353,18,353])
	var spine:=Vector2(83,208)
	var arm:=Vector2(1.,-.32).normalized()
	var up:=arm.orthogonal()
	_beam(SEA,spine-60.*arm,spine,8.)
	_beam(PAPER,spine-28.*arm,spine,3.)
	_beam(COPPER,spine,spine+98.*arm,11.)
	for i:int in [17,69]:
		var c:=spine+arm*i
		_beam(MIST,c+up*40.,c-up*40.,6.)
		for sign_y:float in [-1.,1.]:
			_beam(SEA,c+up*39.*sign_y,c+up*12.*sign_y,19.)
			for j in 4:_beam(LEAF,c+up*(14.+6.*j)*sign_y-9.*arm,c+up*(14.+6.*j)*sign_y+9.*arm,2.)
	_beam(GOLD,spine+arm*3.,spine+arm*29.,22.)
	_beam(PAPER,spine+arm*33.,spine+arm*57.,18.)
	_beam(MIST,spine+77.*arm,spine+99.*arm,25.)
	_disc(PAPER,spine.x+99.*arm.x,spine.y+99.*arm.y,12.)
	_beam(COPPER,spine+86.*arm,spine+92.*arm,24.)

func _circle()->void:
	# Eighty ticks, one for every record. Rings come from the polar survey.
	var centre:=Vector2(150,224)
	_disc(INK,150,224,105,64)
	_disc(SEA,150,224,88,64)
	_disc(MIST,150,224,75,64)
	_disc(LEAF,165,209,49)
	_disc(INK,168,204,40)
	_disc(SEA,113,259,18)
	_disc(LEAF,111,257,14)
	_disc(PAPER,186,263,11)
	_disc(SEA,187,261,9)
	_disc(COPPER,150,224,11)
	_disc(GOLD,150,224,5)
	for i in 80:
		var axis:=Vector2.UP.rotated(TAU*i/80.)
		var major:=i%10==0
		_beam(GOLD if major else PAPER,centre+axis*(94. if major else 106.),centre+axis*117.,5. if major else 2.5)

# Printed as a set. The same little Harrier flies one, two and then
# three sorties as you turn the page. No scene or texture is captured.
func _harrier(base:Vector2,tip:Vector2,trail:float)->void:
	var heading:=(tip-base).normalized()
	var across:=heading.orthogonal()
	var size:=(tip-base).length()
	var heel:=base-heading*trail
	_beam(COPPER,base,heel,.16*size)
	_beam(GOLD,base,heel,.07*size)
	_beam(SEA,base,base+heading*size*.68,size*.27)
	_beam(MIST,base+heading*size*.13,base+heading*size*.80,size*.21)
	_beam(PAPER,base+heading*size*.19+across*size*.04,base+heading*size*.82+across*size*.04,size*.13)
	_beam(COPPER,base+heading*size*.64,base+heading*size*.73,size*.25)
	blocks.append([PAPER,PackedVector2Array([base+heading*.78*size+across*.11*size,tip,base+heading*.78*size-across*.11*size])])
	_beam(NAVY,base+heading*size*.03,base+heading*size*.08,size*.28)

func _morning()->void:
	_disc(COPPER,151,229,104,54)
	for i in 8:
		var y:=220.+i*16.
		var half:=sqrt(104.*104.-pow(y-229.,2.))
		_box(GOLD,151.-half,y,2.*half,3.+.7*i)
	_harrier(Vector2(151,222),Vector2(151,106),128.)
	_ink(INK,[18,215,60,248,81,251,120,293,168,309,234,254,282,237,282,353,18,353])
	_ink(SEA,[18,215,60,248,81,251,120,293,80,269,60,256,71,275,18,246])
	_ink(SEA,[190,293,234,254,282,237,282,261,256,255,232,282,241,260])
	_ink(NAVY,[18,274,108,321,168,332,226,293,282,285,282,353,18,353])
	_disc(PAPER,151,294,5)
	_ink(GOLD,[151,274,154,291,165,294,154,297,151,321,148,297,137,294,148,291])

func _pads()->void:
	_disc(SEA,164,201,68)
	_disc(LEAF,167,210,58)
	_disc(SEA,172,205,41)
	_disc(MIST,195,164,18)
	_disc(SEA,189,170,16)
	_disc(MIST,140,233,15)
	_disc(LEAF,142,235,12)
	_ink(LEAF,[18,266,76,238,137,294,174,258,211,278,282,235,282,353,18,353])
	_ink(INK,[18,293,112,266,158,283,184,277,222,288,282,255,282,353,18,353])
	_harrier(Vector2(102,178),Vector2(102,104),121.)
	_harrier(Vector2(230,231),Vector2(230,169),75.)
	for x:int in [71,200]:
		_box(SEA,x-5,229,11,73)
		_box(PAPER,x-4,227,3,74)
		_box(MIST,x+2,234,16,4)
		_box(MIST,x+2,267,16,4)
		_beam(MIST,Vector2(x,245),Vector2(x+14,236),3.)
		_beam(MIST,Vector2(x,279),Vector2(x+14,269),3.)
		_box(SEA,x-11,298,57,12)
		_disc(GOLD,x,223,4)
	_ink(NAVY,[18,289,74,303,135,301,225,307,282,277,282,353,18,353])
	_box(COPPER,71,316,164,3)
	for x in [72,232]:_disc(GOLD,x,318,5)

func _formation()->void:
	_disc(SEA,80,173,56)
	_disc(LEAF,70,170,45)
	_disc(INK,65,168,38)
	_disc(SEA,51,150,11)
	_disc(LEAF,49,148,9)
	_disc(MIST,97,184,12)
	_disc(LEAF,100,181,10)
	_harrier(Vector2(80,237),Vector2(171,146),81.)
	_harrier(Vector2(155,225),Vector2(258,122),149.)
	_harrier(Vector2(169,276),Vector2(245,200),90.)
	_ink(SEA,[18,280,59,298,102,290,162,322,193,307,221,297,282,268,282,353,18,353])
	_ink(INK,[18,284,59,301,102,290,83,304,116,315,161,329,219,300,244,307,282,271,282,353,18,353])
	_ink(NAVY,[18,324,58,315,119,333,164,337,242,315,282,317,282,353,18,353])

func _yard()->void:
	# A low sun behind a lattice gantry. One container hangs above a flatbed.
	_disc(GOLD,206,213,64)
	_ink(SEA,[18,235,65,209,117,234,196,213,243,239,282,231,282,353,18,353])
	_ink(LEAF,[18,245,64,228,108,248,173,237,259,256,282,252,282,353,18,353])
	_box(INK,18,271,264,82)
	_box(MIST,18,301,264,3)
	_box(NAVY,18,306,264,5)
	for x in [40,244]:
		_box(NAVY,x,154,13,143)
		_box(PAPER,x,169,3,96)
		_box(COPPER,x,265,3,32)
		_box(NAVY,x-6,292,25,9)
	for i in 8:
		var x:=31+i*30
		_ink(MIST,[x,158,x+13,137,x+17,137,x+4,158])
		_ink(MIST,[x+13,137,x+17,137,x+30,158,x+26,158])
	_box(COPPER,27,133,247,5)
	_box(PAPER,27,158,247,5)
	_box(NAVY,113,155,42,13)
	_box(COPPER,119,160,29,5)
	for x in [125,141]:_box(NAVY,x,168,2,30)
	_ink(NAVY,[95,218,126,195,142,195,173,218,166,218,140,198,128,198,102,218])
	_box(NAVY,94,215,80,42)
	_box(COPPER,95,217,78,32)
	_box(PAPER,95,217,78,4)
	for x in range(100,170,9):_box(GOLD,x,224,3,22)
	for x in [84,110,170,199]:
		_disc(NAVY,x,292,10,16)
		_disc(MIST,x,292,4,12)
	_box(PAPER,67,277,152,8)
	_ink(PAPER,[177,277,177,251,205,251,219,268,219,277])
	_ink(NAVY,[183,256,203,256,211,267,183,267])
	_box(COPPER,67,280,98,5)
	_ink(NAVY,[18,346,89,322,109,322,41,353,18,353])
	_ink(NAVY,[154,353,183,322,204,322,232,353])
	for i in 6:_box(GOLD,31+i*41,316,29,3)

func _engrave(index:int)->Array:
	_box(PAPER,0,0,300,397)
	_box(COPPER,18,19,53,8)
	_box(INK,80,19,202,8)
	_box(NAVY,18,94,264,259)
	for s in [[42,117],[226,165],[198,191],[61,174],[251,119],[99,130],[79,202]]:
		var x:int=s[0]
		var y:int=s[1]
		_ink(PAPER,[x,y-5,x+1,y-1,x+4,y,x+1,y+1,x,y+5,x-1,y+1,x-4,y,x-1,y-1])
	match index:
		1:_earthrise()
		2:_dawn()
		3:_home()
		4:_garden()
		5:_ascent()
		6:_seam()
		7:_switchback()
		8:_signal()
		9:_ice_road()
		10:_crossing()
		11:_circle()
		12:_morning()
		13:_pads()
		14:_formation()
		YARD:_yard()
	for i in 3:_box([COPPER,LEAF,INK][i],18+12*i,371,9,9)
	return blocks

static func shapes(index:int)->Array:
	if not _blocks.has(index):_blocks[index]=new()._engrave(index)
	return _blocks[index]

static func mesh(index:int)->ArrayMesh:
	if _meshes.has(index):return _meshes[index]
	var stamp:=SurfaceTool.new()
	stamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z:=0.
	for form in shapes(index):
		var points:PackedVector2Array=form[1]
		stamp.set_color(form[0])
		stamp.set_normal(Vector3.BACK)
		for v in Geometry2D.triangulate_polygon(points):
			stamp.add_vertex(Vector3((points[v].x-150.)*SCALE,(198.-points[v].y)*SCALE,z))
		z+=.00022
	var paper:=StandardMaterial3D.new()
	paper.vertex_color_use_as_albedo=true
	paper.vertex_color_is_srgb=true
	paper.cull_mode=BaseMaterial3D.CULL_DISABLED
	paper.roughness=.9
	stamp.set_material(paper)
	_meshes[index]=stamp.commit()
	return _meshes[index]

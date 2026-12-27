extends RefCounted
## Small screen prints on the spare panel beside a room's rear hatch.
## The wall engraving and field book proof use the same ink separations.
const TITLES := ["Bare wall","Earthrise","First light","Third place","Night garden","Ascent"]
const NOTES := ["","SOUTH POLE","LUNAR DAWN","CREW QUARTERS","FIRST HARVEST","FLIGHT SERIES"]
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
	return keys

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

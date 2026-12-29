extends "res://scripts/frontier/industry/enclosure_kit.gd"
## A nearby drive's primary output and last minute of activity. Labels and
## one small instanced strip keep the display off the render-target budget.
const Meter:=preload("res://scripts/frontier/industry/meters.gd")
const OutputPlate:=preload("res://scripts/frontier/industry/output_plate.gd")
const TEXT:=Color("effff3")
const TONES:=[Color("77878e"),Color("6ae7c6"),Color("ffb261"),Color("ff804b"),
		Color("ffc484"),Color("ff5a3e"),Color("bfb7d2")]
const WORDS:=["IDLE","RUNNING","NO FEED","BLOCKED","NO POWER","OVERHEAT","ON HOLD"]
const BARS:=24
const LIMIT:=16.
var heading:Label3D
var rate:Label3D
var energy:Label3D
var strip:MultiMesh
var plate:OutputPlate
var _nameplate:=""

func _label(y:float,height:float,tone:Color)->Label3D:
	var word:=Label3D.new()
	word.position=Vector3(0,y,.075)
	word.font=Lettering
	word.font_size=80
	word.pixel_size=height/59.
	word.modulate=tone
	word.outline_size=0
	word.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	word.visibility_range_end=LIMIT
	add_child(word)
	return word

func install(parent:Node3D,m:Dictionary)->void:
	parent.add_child(self)
	name="RateMeter"
	_nameplate="%03d"%m.id
	position=Vector3(minf(.24*m.size.x,.83),minf(1.51,m.size.y*.68),-m.size.z*.5-.114)
	rotation.y=PI
	if m.kind=="press":
		plate=OutputPlate.new()
		plate.install(self,m.id)
	_kit=Kit.new()
	_case(Vector3.ZERO,Vector3(1.076,.645,.1),.043,"shell")
	_case(Vector3(0,0,.05),Vector3(1.006,.576,.036),.021,"rubber")
	for s:float in [-1.,1.]:
		_kit.put("box","dark",Vector3(s*.367,0,-.275),Vector3(.065,.181,.496))
		_kit.put("box","copper",Vector3(s*.526,.037,.042),Vector3(.058,.321,.069))
		for t:float in [-1.,1.]:_cap(Vector3(s*.51,t*.278,.05),.033,.035,"alloy")
	_kit.flush(self)
	heading=_label(.208,.061,TEXT)
	rate=_label(.075,.091,TEXT)
	energy=_label(-.21,.066,Color("bbcfda"))
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	var box:=BoxMesh.new()
	box.material=material
	strip=MultiMesh.new()
	strip.transform_format=MultiMesh.TRANSFORM_3D
	strip.use_colors=true
	strip.mesh=box
	strip.instance_count=BARS
	var history:=MultiMeshInstance3D.new()
	history.multimesh=strip
	history.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(history)

func sample(reading:Dictionary)->void:
	var recent:PackedByteArray=reading.history
	var state:int=recent[-1] if not recent.is_empty() else Meter.IDLE
	var title:="M%s   %s"%[_nameplate,WORDS[state]]
	if heading.text!=title:
		heading.text=title
		heading.pixel_size=minf(.061/59.,.916/Lettering.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x)
		heading.modulate=TONES[state]
	var actual:="%.1f of %.1f /min"%[reading.rate,reading.rated]
	if rate.text!=actual:
		rate.text=actual
		rate.pixel_size=minf(.091/59.,.916/Lettering.get_string_size(actual,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x)
	var sub:="%.2f kW    %.0f °C"%[reading.power,reading.heat]
	if energy.text!=sub:
		energy.text=sub
		energy.pixel_size=minf(.066/59.,.916/Lettering.get_string_size(sub,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x)
	# Group the exact 120 half-second samples into 24 columns. Height shows
	# productive time, colour identifies the most recent state in the span.
	for i in BARS:
		var head:=recent.size()-(BARS-i)*5
		var current:=-1
		var run:=0
		for j in range(maxi(0,head),head+5):
			current=recent[j]
			if current==Meter.RUN:run+=1
		var h:=.013+.016*run
		var p:=Vector3((i-11.5)*.038,-.125+h*.5,.072)
		strip.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(.029,h,.005)),p))
		strip.set_instance_color(i,TONES[current] if current>=0 else Color("324751"))

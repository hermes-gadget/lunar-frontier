extends Control
## The desk's locator uses the same north-up survey as the full atlas.
## No scanner returns, cave positions or unrevealed resources are exposed.
const CHART:=preload("res://shaders/survey_chart.gdshader")
const Style:=preload("res://scripts/frontier/ui/field_style.gd")
const TRANSIT:=preload("res://assets/identity/transit.ttf")
const SCALE:=3. # metres per instrument unit
var paper:=ColorRect.new()
var relief:=ShaderMaterial.new()
var _origin:=Vector2.ZERO
var _bearing:=0.
var _pin:={}
var _stations:PackedVector2Array
var _last_cell:=Vector2i.ZERO
var _count:=-1
var _hot:=false

func setup(b)->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	relief.shader=CHART
	relief.set_shader_parameter("height_field",b.w.geo.texture())
	relief.set_shader_parameter("interval",6.)
	relief.set_shader_parameter("slice",false)
	paper.material=relief
	paper.show_behind_parent=true
	hide()
	b.add_child(self)
	add_child(paper)

func present(b,box:Rect2)->void:
	if b.lettering.active:return
	b.area(box,"desk_map")
	var w:Node=b.w
	var here:Vector3=w.actor.position
	_origin=Vector2(here.x,here.z)
	_bearing=-w.actor.yaw
	_pin=w.pilot.pin
	_hot=b.hovered=="desk_map"
	position=box.position*b.units
	scale=Vector2.ONE*b.units
	size=box.size
	paper.size=size
	relief.set_shader_parameter("origin",_origin)
	relief.set_shader_parameter("extent",size*SCALE)
	if _count!=w.works.sites.size() or _last_cell!=Vector2i(_origin/65.):
		_count=w.works.sites.size()
		_last_cell=Vector2i(_origin/65.)
		_stations.clear()
		for p in w.works.sites.values():
			if p.kind not in ["hearth","mast","pad","terminal","station","depot"]:continue
			_stations.append(Vector2(p.pos.x,p.pos.z))
	show()
	queue_redraw()

func _draw()->void:
	var bounds:=Rect2(Vector2.ZERO,size)
	var center:=size*.5
	var direction:=Vector2.UP.rotated(_bearing)
	for p in _stations:
		var at:=center+(p-_origin)/SCALE
		if not bounds.grow(-12.).has_point(at):continue
		draw_rect(Rect2(at-Vector2.ONE*4.,Vector2.ONE*8.),Style.SHELL)
	draw_circle(center,20.,Style.DEEP,true,-1.,true)
	draw_circle(center,20.,Style.ACCENT,false,2.,true)
	var across:=direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([center+direction*14.,
		center+across*10.-direction*10.,center-direction*5.,center-across*10.-direction*10.]),Style.ACCENT)
	if not _pin.is_empty():
		var v:Vector3=_pin.pos
		var to_pin:=(Vector2(v.x,v.z)-_origin)/SCALE
		var target:=center+to_pin
		if to_pin.length()>32. and bounds.grow(-18.).has_point(target):
			draw_dashed_line(center+to_pin.normalized()*24.,target,Style.LACK,2.,6.,true,true)
			Style.Marks.draw(self,"pin",Rect2(target-Vector2(15,28),Vector2.ONE*30.),Style.LACK)
	draw_rect(Rect2(0,size.y-38.,size.x,38.),Color(.04,.08,.1,.84))
	var loc:="E %+.0f   N %+.0f m"%[_origin.x,-_origin.y]
	draw_string(TRANSIT,Vector2(15,size.y-13),loc,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Style.TEXT)
	draw_string(TRANSIT,Vector2(size.x-107,size.y-13),"300 M",HORIZONTAL_ALIGNMENT_CENTER,94,16,Style.TEXT)
	var x:=size.x-61.
	draw_line(Vector2(x-50.,size.y-32.),Vector2(x+50.,size.y-32.),Style.TEXT,2.)
	draw_rect(Rect2(10,10,38,38),Style.DEEP)
	draw_string(TRANSIT,Vector2(10,36),"N",HORIZONTAL_ALIGNMENT_CENTER,38,21,Style.TEXT)
	draw_rect(Rect2(size.x-51,10,41,38),Style.DEEP)
	Style.Marks.draw(self,"atlas",Rect2(size.x-44,15,28,28),Style.ACCENT if _hot else Style.TEXT)
	draw_rect(bounds,Style.ACCENT if _hot else Style.RIM,false,2.)

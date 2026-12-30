class_name FlightCanvas
extends Control
## All drawing uses a logical 1080-line canvas. Extra horizontal area stays
## free for wide screens. Letter sizes here are source-size pixels.
const DISPLAY := preload("res://assets/identity/meridian.ttf")
const SMALL := preload("res://assets/identity/transit.ttf")
const PAPER := Color("f4f3ea")
const TEXT := Color("dae5e8")
const SUB := Color("a5b8c2")
const FAINT := Color("6f8a96")
const COPPER := Color("ff8b49")
const HOT := Color("ff6532")
const OKAY := Color("8fe6da")
const WARN := Color("ffbf69")
const ERROR := Color("ff8376")
const INK := Color("0b141c")
const NAVY := Color("12222e")
const BORDER := Color("547485")
const SHADE := Color(.011,.023,.036,.83)
const DARK := Color(.005,.013,.024,.92)
const CLEAR := Color(0.,0.,0.,0.)
var interface_scale := 1.
var margin := 54.
var span := Vector2(1920,1080)
var center := span*.5
var units := 1.
var capturing:=false
var cap_texts:Array=[]
var tight := false
var typeface := _body_font()
var strong := _body_font(.52)
var _gradients := {}


# A portable install may lack a system font for the arrows on the keycaps.
# Give body text and bold controls a local fallback without changing the theme.
static func _body_font(weight := 0.) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = weight
	face.fallbacks = [SMALL]
	return face


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func layout(minimum := Vector2(1248,850),base_scale:=1.) -> void:
	units = minf(base_scale*interface_scale*size.y/1080.,minf(size.x/minimum.x,size.y/minimum.y))
	units = maxf(units,.001)
	span = size / units
	center = span * .5
	tight = span.x < 1600.
	margin = clampf(span.y*.048,32.,66.)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*units)


func measure(s: String, pixels: int, face: Font = null) -> float:
	var font := face if face else typeface
	return font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x


func copy(p: Vector2, s: String, px: int, colour := PAPER, face: Font = null, align := 0., shadow := false) -> void:
	if s.is_empty(): return
	var font := face if face else typeface
	var point := p
	if align>0:
		point.x -= measure(s,px,font)*align
	point.y += (font.get_ascent(px)-font.get_descent(px))*.5
	point = (point*units).round()/units
	if capturing:
		cap_texts.append({"s":s,"px":px,"x":point.x,"y":point.y,"w":measure(s,px,font)})
	if shadow:
		draw_string_outline(font,point,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(.015,.023,.035,.6*colour.a))
	draw_string(font,point,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,colour)


func wrap_text(s: String, px: int, width: float, face: Font = null) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph: String in s.split("\n"):
		var line := ""
		for word: String in paragraph.split(" ",false):
			var joined := word if line.is_empty() else line+" "+word
			if not line.is_empty() and measure(joined,px,face)>width:
				lines.append(line)
				line = word
			else:
				line = joined
		lines.append(line)
	return lines


func paragraph(start: Vector2, s: String, px: int, width: float, colour := TEXT,
		face: Font = null, line_spacing := 1.33, align := 0., shadow := false) -> float:
	var p := start
	for line in wrap_text(s,px,width,face):
		copy(p,line,px,colour,face,align,shadow)
		p.y += px*line_spacing
	return p.y


func clipped(p: Vector2, s: String, px: int, w: float, colour := TEXT, face: Font = null) -> void:
	if measure(s,px,face)>w:
		while not s.is_empty() and measure(s+"…",px,face)>w: s=s.left(-1)
		s += "…"
	copy(p,s,px,colour,face)


func line(a: Vector2, b: Vector2, colour := BORDER, width := 1.5) -> void:
	draw_line(a,b,colour,width,true)


func fade(area: Rect2, first: Color, last: Color, along_y := false) -> void:
	var key := Vector3i(first.to_rgba32(),last.to_rgba32(),int(along_y))
	if not _gradients.has(key):
		var texture := GradientTexture2D.new()
		texture.gradient = Gradient.new()
		texture.gradient.set_color(0,first)
		texture.gradient.set_color(1,last)
		texture.width = 4 if along_y else 256
		texture.height = 256 if along_y else 4
		texture.fill_from = Vector2.ZERO
		texture.fill_to = Vector2.DOWN if along_y else Vector2.RIGHT
		_gradients[key]=texture
	draw_texture_rect(_gradients[key],area,false)


func veil(area: Rect2, corner: Vector2, opacity := .8) -> void:
	# A feathered corner darkens the ground behind the telemetry without a
	# visible rectangular edge on sunlit metal.
	if not _gradients.has(corner):
		var texture := GradientTexture2D.new()
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.84),Color(1,1,1,0.)])
		grad.offsets = PackedFloat32Array([0.,.48,1.])
		grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		texture.gradient = grad
		texture.width = 192
		texture.height = 128
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = corner
		texture.fill_to = Vector2(1.-corner.x,corner.y)
		_gradients[corner] = texture
	draw_texture_rect(_gradients[corner],area,false,Color(.005,.014,.022,opacity))


func tag_width(s: String, px := 20) -> float:
	return maxf(35.,measure(s,px,strong)+20.)


func keycap(p: Vector2, s: String, px := 20, ink := PAPER, background := INK) -> float:
	var w := tag_width(s,px)
	var rect := Rect2(p.x,p.y-(px+12.)*.5,w,px+12.)
	draw_rect(rect,background)
	draw_rect(rect,ink,false,1.6)
	copy(rect.get_center(),s,px,ink,strong,.5)
	return w


func chevron(p: Vector2, direction: Vector2, r: float, ink: Color, width := 2.) -> void:
	var n := direction.orthogonal()
	line(p-direction*r*.4+n*r,p+direction*r*.52,ink,width)
	line(p+direction*r*.52,p-direction*r*.4-n*r,ink,width)


func badge(p: Vector2, radius: float, tint := PAPER, accent := HOT) -> void:
	var shapes := [
		[Vector2(12,122),Vector2(260,8),Vector2(505,122),Vector2(318,93),Vector2(260,131),Vector2(201,93)],
		[Vector2(52,152),Vector2(195,119),Vector2(241,156),Vector2(241,333),Vector2(174,188)],
		[Vector2(468,152),Vector2(325,119),Vector2(279,156),Vector2(279,333),Vector2(346,188)],
		[Vector2(260,329),Vector2(277,378),Vector2(243,378)]
	]
	for i in shapes.size():
		var path := PackedVector2Array()
		for v: Vector2 in shapes[i]: path.append(p+(v-Vector2(260,192))*(radius/247.))
		draw_colored_polygon(path,tint if i<2 else accent)


func ring(p: Vector2, r: float, ratio: float, ink: Color, width := 3.) -> void:
	draw_arc(p,r,0,TAU,48,Color(ink,.23),width,true)
	if ratio>0.: draw_arc(p,r,-PI/2,-PI/2+TAU*minf(ratio,1.),48,ink,width,true)


func pip(p: Vector2, r: float, ink: Color, fill := false) -> void:
	var points := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,
			p+Vector2.LEFT*r,p+Vector2.UP*r])
	if fill: draw_colored_polygon(points,ink)
	else: draw_polyline(points,ink,2.,true)


func distance_text(metres: float) -> String:
	return "%d m" % roundi(metres) if metres<999.5 else "%.2f km" % (metres/1000.)

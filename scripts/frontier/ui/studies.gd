extends RefCounted
## Two projections of the same workshop components, in the render order from
## art/ui/components.py. A specimen and its orthographic view share an address.
const STUDY:=preload("res://assets/identity/study.png")
const FRONT:=preload("res://assets/identity/elevation.png")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const KEYS:=[
	"frame","plate","titanium","iron","ceramic","water","oxygen",
	"cable","clad","seal","anchor","steel","fibre","alloy",
	"foil","bearing","drive","winding","toolkit","hydrogen","nitrogen",
	"resin","mesh","coolant","cathode","battery_cell","fuel_cell","scrubber",
	"medical","substrate","chip","controller","lenses","shield","vacuum_jacket",
	"rotor","alternator","oxygen_liquid","camera","gear","pack","flight_rack",
	"instrument","crystal","inclusion","log","transceiver","motor","processor"
]

static func specimen(b,k:String,centre:Vector2,side:float,front:=false,tint:=Color.WHITE)->void:
	var i:=KEYS.find(k)
	var rect:=Rect2(centre-Vector2.ONE*side*.5,Vector2.ONE*side)
	if i<0:
		D.Parts.draw(b,k,rect)
		return
	var d:=192 if front else 384
	var src:=Rect2((i%7)*d,(i/7)*d,d,d)
	b.draw_texture_rect_region(FRONT if front else STUDY,rect,src,tint)

static func study(b,rect:Rect2,k:String,ink_view:=false)->void:
	# A radial layout guide is printed on the sheet, behind the subject.
	var centre:=rect.get_center()
	var side:=minf(rect.size.x,rect.size.y)
	var radius:=side*.436
	var outline:=Color("c3c8bf")
	var print_guide:=Color("a5b3aa")
	b.draw_arc(centre,radius,0.,TAU,96,outline,1.65,true)
	for q in 4:
		var n:=Vector2.from_angle(q*PI/2.)
		var t:=n.orthogonal()
		var end:=centre+n*(radius+7.)
		b.draw_line(end,end-n*(radius*.25),print_guide,1.7,true)
		for tick in [-2.,-1.,1.,2.]:
			var p:=centre+(n*radius).rotated(tick*.11)
			b.draw_line(p,p-n*5.,print_guide,1.65,true)
		if ink_view and q%2==0:
			b.draw_line(centre+t*radius-n*radius,centre+t*radius+n*radius,outline,1.3,true)
	var angle:float=side*.029
	if not ink_view:
		for i in 4:
			specimen(b,k,centre+Vector2(-.19,1.)*(angle+i*2.),side,false,Color("1723280d"))
	specimen(b,k,centre,side,ink_view)

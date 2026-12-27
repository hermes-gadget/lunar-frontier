extends RefCounted
## Exploded Harrier 01 elevation, thrust end at left. Read the selected
## pad's installed set and cryogens, never the network's available stock.
const PRINT:=preload("res://assets/tanker/harrier_plate.svg")
const SIZE:=Vector2(720.,240.)
const GAUGE:=Vector2(146.,44.)
const RESOLUTION:=3.
const GHOST:=Color(.70,.78,.81,.49)
const PIN:=Color("182c36")

static func _fraction(stock:Dictionary,need:Dictionary,key:String)->float:
	var units:=float(need.get(key,0))
	if units<=0.:return 0.
	return clampf(float(stock.get(key,0))/units,0.,1.)

static func _vessel(b,origin:Vector2,k:float,pocket:Vector2,sample:Vector2,lamps:float,tint:Color,level:float)->void:
	# The paper cutaway is continuous. The eight pilot lamps use the
	# physical ship's three units per band for a 24-unit flight load.
	var lit:=floori(level*8.)
	for i in 8:
		var pos:=Vector2(pocket.x+i*18.5,lamps)
		b.draw_rect(Rect2(origin+pos*k,Vector2(15.8,7.5)*k),tint if i<lit else Color("41525a"))
	if level<=0.:return
	var size:=Vector2(GAUGE.x*level,GAUGE.y)
	var to:=Rect2(origin+pocket*k,size*k)
	b.draw_texture_rect_region(PRINT,to,Rect2(sample*RESOLUTION,size*RESOLUTION))
	if level>=1.:return
	# The free surface stops at the curved vessel wall.
	var edge:=minf(level,1.-level)*GAUGE.x
	var half:=GAUGE.y*.5
	var dy:=sqrt(maxf(0.,half*half-pow(maxf(half-edge,0.),2.)))*k
	var p:=Vector2(to.end.x,to.get_center().y)
	b.draw_line(p-Vector2.UP*dy,p+Vector2.UP*dy,PIN,4.5*k,true)
	b.draw_line(p-Vector2.UP*dy,p+Vector2.UP*dy,tint,2.2*k,true)

static func draw(b,box:Rect2,on_pad:Dictionary,required:Dictionary)->void:
	var k:=minf(box.size.x/SIZE.x,box.size.y/SIZE.y)
	if k<=0.:return
	var p:=box.get_center()-SIZE*k*.5
	var installed:=_fraction(on_pad,required,"tanker")>=1.
	b.draw_texture_rect_region(PRINT,Rect2(p,SIZE*k),Rect2(Vector2.ZERO,SIZE*RESOLUTION),Color.WHITE if installed else GHOST)
	if not installed:return
	_vessel(b,p,k,Vector2(316,36),Vector2(8,250),87.3,Color("d9b6ff"),_fraction(on_pad,required,"hydrogen_liquid"))
	_vessel(b,p,k,Vector2(259,160),Vector2(166,250),145.3,Color("86eeb7"),_fraction(on_pad,required,"oxygen_liquid"))

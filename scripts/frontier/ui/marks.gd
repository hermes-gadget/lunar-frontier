extends RefCounted
## Single tinted symbol sheet shared by the physical field instruments.
## Coordinates are in 32-unit cells in assets/identity/marks.svg.
const SHEET:=preload("res://assets/identity/marks.svg")
const COLUMNS:=10
const IDS:={
	"legacy":99,
	"orders":0,"craft":1,"inventory":2,"locator":3,"packing":4,
	"build":5,"blueprints":6,"links":7,"atlas":8,"catalog":9,
	"grid":10,"sites":11,"research":12,"dispatch":13,"port":14,
	"shift":15,"reference":16,"earth":17,"scanner":18,"dismantle":19,
	"mast":20,"jet":21,"seam":22,"oxygen":23,"battery":24,
	"pack":25,"sun":26,"sample":27,"settings":28,"desk":29,
	"available":30,"home":31,"structure":32,"production":33,"power":34,
	"logistics":35,"favourites":36,"recent":37,"access":38,"pressure":39,
	"furnishings":40,"vehicles":41,"utilities":42,"weight":43,"belt":44,
	"lift":45,"pipe":46,"filter":47,"crew":48,"lock":49,
	"search":50,"back":51,"forward":52,"close":53,"check":54,
	"pinned":55,"swap":56,"more":57,"less":58,"rotate":59,
	"config":60,"repeat":61,"batch":62,"queue":63,"pace":64,
	"temperature":65,"switch":66,"trace":67,"inputs":68,"service":69,
	"haul":70,"collect":71,"deposit":72,"withdraw":73,"plan":74,
	"limits":75,"importance":76,"warning":77,"notice":78,"checkmark":79,
	"gas":80,"walk":81,"beacon":82,"light":83,"helmet":84,
	"airlock":85,"clinic":86,"greenhouse":87,"moon":88,"signal":89,
	"polar":90,"pin":91,"cancel":92,"floor":93,"rename":94,
	"pause":95,"play":96,"stop":97,"speed":98,"star":99,
	"spaceport":14,"equipment":84,"transfer":56,"tools":28,"storage":2,
}

static func draw(canvas:Control,key:String,box:Rect2,ink:Color=Color("ebe8dc"))->void:
	var n:int=IDS.get(key,-1)
	if n<0:return
	var cell:=SHEET.get_width()/float(COLUMNS)
	var origin:=Vector2(n%COLUMNS,n/COLUMNS)*cell
	var side:=minf(box.size.x,box.size.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(box.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side),
			Rect2(origin,Vector2.ONE*cell),ink)

extends RefCounted
## Contact sheet addresses remain independent of catalogue insertion order.
const SHEET:=preload("res://assets/identity/designs.png")
const COLUMNS:=10
const TILE:=144
const ORDER:=[
	"hearth","corridor","bend","crossway","room","control",
	"airlock","shaft","crew_wing","workshop","deck","half_deck",
	"quarter_deck","wall","half_wall","window","gate","roof",
	"foot","beam","ramp","stairs","walkway","rail",
	"lift","pressure_floor","pressure_roof","pressure_wall","pressure_glass","pressure_port",
	"bulkhead","air_plant","air_reservoir","bunk","mess","workbench",
	"lab","clinic","greenhouse","observatory","recreation","chair",
	"lamp","plant","sign","solar","battery","mast",
	"digger","press","depot","junction","pylon","smelter",
	"assembler","purifier","electrolyser","tank","pump","manifold",
	"thermal","fuel_cell","tracking","separator","chemical","radiator",
	"bore","roadheader","iris","fission","cold","receiver",
	"kestrel","terminal","station","signal","hopper","pad",
	"assembly_hall","telemetry",
	"half_roof","quarter_roof","pressure_half_floor","pressure_quarter_floor",
	"pressure_half_roof","pressure_quarter_roof","pressure_half_wall","pressure_half_port","half_bulkhead",
	"oxy_station","heat_exchanger",
	"field_crate","store","warehouse","cradle","cargo_bay",
	"mill","foundry","machine_shop","reclaimer","pressure_shop","autoclave","cleanroom","coachworks","shipworks",
	"concourse","skybridge","portico",
	"substation","solar_tower","heliostat","reactor_hall","reactor_pod","beam_dish","rectenna","district_heat",
	"wayfarer","survey_lamp","drop_anchor","strata_probe","field_tent","rock_jack","storm_lining","jump_seats","outrigger","field_rack",
]

static func draw(canvas:Control,key:String,box:Rect2,tint:=Color.WHITE)->void:
	var i:=ORDER.find(key)
	if i<0:return
	var uv:=Rect2(Vector2(i%COLUMNS,i/COLUMNS)*TILE,Vector2.ONE*TILE)
	var side:=Vector2.ONE*minf(box.size.x,box.size.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(box.get_center()-side*.5,side),uv,tint)

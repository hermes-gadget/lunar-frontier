extends RefCounted
## Addresses for the fabrication drawings. Generated with art/ui/components.py.
const Minerals:=preload("res://scripts/frontier/ui/mineral_icons.gd")
const SHEET:=preload("res://assets/identity/components.png")
const COLUMNS:=16
const TILE:=256
const INDEX:={
	"adapter":0,"aerogel":1,"aggregate":2,"air":3,"air_loop":4,
	"alloy":5,"alternator":6,"ammonia":7,"anchor":8,"anode":9,
	"argon":10,"armature":11,"avionics":12,"axle":13,"battery_cell":14,
	"beacon":15,"bearing":16,"bellows":17,"biomat":18,"bit":19,
	"blade":20,"blank":21,"blanket":22,"block":23,"board":24,
	"bottled_air":25,"bottled_argon":26,"bottled_brine":27,"bottled_coolant":28,"bottled_distillate":29,
	"bottled_helium":30,"bottled_hydrogen":31,"bottled_hydrogen_liquid":32,"bottled_nitrogen":33,"bottled_oxygen":34,
	"bottled_oxygen_liquid":35,"bottled_spent_coolant":36,"bottled_water":37,"bracket":38,"breaker":39,
	"breaker_box":40,"brine":41,"bulkhead":42,"bus":43,"cable":44,
	"camera":45,"capacitor":46,"capillary":47,"carbon":48,"cartridge":49,
	"cassette":50,"cathode":51,"cell":52,"ceramic":53,"cermet":54,
	"chamber":55,"chassis":56,"chip":57,"circuit":58,"clad":59,
	"clean_water":60,"cloth":61,"coil":62,"collector":63,"condenser":64,
	"contact":65,"controller":66,"coolant":67,"coupler":68,"coupling":69,
	"crawler":70,"cryoloop":71,"crystal":72,"cylinder":73,"dewar":74,
	"diode":75,"distillate":76,"dopant":77,"drive":78,"drum":79,
	"dust_boot":80,"electrolyte":81,"encoder":82,"encoder_disc":83,"engine":84,
	"extrusion":85,"fasteners":86,"felt":87,"ferrule":88,"fibre":89,
	"filter":90,"fin":91,"flange":92,"flight_rack":93,"foil":94,
	"frame":95,"fuel_cell":96,"fuse":97,"gasket":98,"gauze":99,
	"gear":100,"gel":101,"gimbal":102,"glass":103,"graphite":104,
	"grating":105,"grow_bed":106,"guidance":107,"harness":108,"hauler":109,
	"heat_core":110,"heat_pipe":111,"heat_sink":112,"helium":113,"hose":114,
	"housing":115,"hydrogen":116,"hydrogen_liquid":117,"impeller":118,"imu":119,
	"inclusion":120,"inert_pack":121,"injector":122,"instrument":123,"insulation":124,
	"invar":125,"inverter":126,"iron":127,"jacket":128,"jacketed_line":129,
	"jewel":130,"launch_core":131,"lenses":132,"liner":133,"liner_hot":134,
	"log":135,"magnet":136,"magnetite":137,"manifold":138,"mask":139,
	"medical":140,"membrane":141,"memory":142,"mesh":143,"mirror":144,
	"mirror_blank":145,"mortar":146,"motor":147,"nickel_bar":148,"nitrogen":149,
	"nozzle":150,"nutrient":151,"optic":152,"oscillator":153,"oxygen":154,
	"oxygen_liquid":155,"oxygen_pack":156,"oxygenator":157,"pack":158,"pad":159,
	"panel":160,"pellet":161,"photoresist":162,"pin":163,"plate":164,
	"polymer":165,"porcelain":166,"processor":167,"pump":168,"radiation_chip":169,
	"radiator":170,"railstock":171,"regenerator":172,"regulator":173,"relief":174,
	"resin":175,"rim":176,"rope":177,"rotor":178,"rubber":179,
	"salts":180,"scrubber":181,"seal":182,"seal_kit":183,"sensor":184,
	"separator_film":185,"service":186,"servo":187,"shard":188,"shield":189,
	"silane":190,"silicon":191,"slag":192,"sleeve":193,"solvent":194,
	"sorbent":195,"spent_coolant":196,"spindle":197,"spring":198,"stator":199,
	"steel":200,"stirling":201,"strut":202,"substrate":203,"suit_pack":204,
	"sulphate":205,"superalloy":206,"suspension":207,"tank":208,"tanker":209,
	"thermocouple":210,"throat":211,"tiles":212,"titanium":213,"toolkit":214,
	"tps":215,"tracker":216,"tracking_kit":217,"traction":218,"transceiver":219,
	"transfer":220,"truss":221,"tube":222,"turbine":223,"turbopump":224,
	"umbilical":225,"vacuum_foil":226,"vacuum_jacket":227,"valves":228,"wafer":229,
	"water":230,"wick":231,"winding":232,"wire":233,"zirconia":234,
	"zirconium":235,"frost":236,"oxy_housing":237,"warm_water":238,"tank_mk2":239,
	"tank_mk3":240,"ration":241,"produce":242,"meal":243,"life_kit":244,
	"spent_kit":245,"morrow_probe":246,"sable_probe":247,"mineral_fines":248,
}

const Freight:=preload("res://scripts/frontier/orbit/freight_prints.gd")
const Kit:=preload("res://scripts/frontier/range/reliefs.gd")
const Designs:=preload("res://scripts/frontier/ui/prints.gd")
const Plates:=[preload("res://scripts/frontier/ui/forge_prints.gd"),
	preload("res://scripts/frontier/ui/cabinet_prints.gd"),
	preload("res://scripts/frontier/ui/pressure_prints.gd"),
	preload("res://scripts/frontier/ui/assay_prints.gd")]

static func has_sample(key:String)->bool:
	if key in INDEX or key in Minerals.INDEX or key in Freight.KEYS:return true
	if key in Kit.KIT:return key in Designs.ORDER
	for book in Plates:
		if key in book.ITEMS:return true
	return false

static func draw(canvas:Control,key:String,box:Rect2)->void:
	if not box.has_area():return
	if key in Freight.KEYS:
		Freight.draw(canvas,key,box)
		return
	if key in Kit.KIT:
		Designs.draw(canvas,key,box)
		return
	if key in Minerals.INDEX:
		Minerals.draw(canvas,key,box)
		return
	var i:int=INDEX.get(key,-1)
	if i<0:
		for book in Plates:
			if key in book.ITEMS:
				var page=book.new()
				page.mount(canvas,box)
				page.paint(key)
				break
		return
	var uv:=Rect2(Vector2(i%COLUMNS,i/COLUMNS)*TILE,Vector2.ONE*TILE)
	var side:=Vector2.ONE*minf(box.size.x,box.size.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(box.get_center()-side*.5,side),uv)

extends RefCounted
## Persist these serials independently of the numbered legacy instrument pool.
## Use only the main galleries' authored side passages, never random draws.
const Cavern:=preload("res://scripts/frontier/geo/cavern.gd")
const SITES:={
	"morrow_probe":{
		"id":"morrow_000","title":"Morrow Traverse","cave":"Lacuna Gallery","branch":0,"fraction":.645,
		"era":2,"recipe":"fluxed_nickel","colour":"amber",
		"call":"Morrow relay. Lost the nickel run when the lid blew. I parked the dish beyond the Moon bridge. The glass sample stayed in the crucible.",
		"clue":"Enter Lacuna Gallery. Take the Moon bridge side passage. Look for an orange dish past the survey post.",
		"evidence":"The silica liner melted first. Its glassy crust held the oxides while heavier nickel collected underneath."
	},
	"sable_probe":{
		"id":"sable_000","title":"Sable Survey","cave":"Silver Lung","branch":1,"fraction":.47,
		"era":2,"recipe":"recovered_silica","colour":"water",
		"call":"Sable relay. The catch tray filled again. I washed the dust and the glass settled out. The blue spectrometer is in the far passage.",
		"clue":"Enter Silver Lung. Follow the passage opposite the survey post at the bellows. Find a blue spectrometer under the vault.",
		"evidence":"The settling test separated fine silica grains from the rest of the residue. A purifier can recover them with a water wash."
	}
}

static func add_to(survey)->void:
	for item in SITES:
		var rule:Dictionary=SITES[item]
		for cave in survey.caves:
			if cave.name!=rule.cave:continue
			var op:Dictionary=cave.passages[rule.branch]
			var q:=Cavern.axis_point(op,rule.fraction)
			var pos:=Vector3(q.x,survey.field.column(q.x,q.y)[0],q.y)
			survey._mark(rule.id,"expedition",item,pos,1,0,rule.cave+" · "+rule.title)
			survey.catalog[rule.id].area=cave.center
			survey.catalog[rule.id].entrance=cave.pos
			break

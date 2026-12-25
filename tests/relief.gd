extends SceneTree

const Region = preload("res://scripts/world/region.gd")

func _init() -> void:
	var region := Region.new()
	var failures := 0
	if not region.read():
		quit(1)
		return
	var sun := Vector3(.945,.146,.297).normalized()
	var eye := region.site("Landing Bench") + Vector3.UP * 4.0
	for label in region.SITES:
		var site := region.site(label)
		var normal := region.up(site.x,site.z)
		print("%s  %v  normal %v  sun %s" % [label, site,normal,region.sun_visible(site + Vector3.UP*2,sun)])
		if not site.is_finite() or normal.y < .977:
			failures += 1
	if not region.sun_visible(eye,Vector3(0,.128,-.992)) or not region.sun_visible(eye,sun):
		push_error("Opening sightlines blocked by terrain")
		failures+=1
	var shape := region.collision_patch(Vector2i(0,0),257)
	if absf(shape.map_data[128*257+128]) > .001 or shape.map_data.size()!=66049:
		failures+=1
	print("Relief checks completed with %s failures." % failures)
	quit(int(failures>0))

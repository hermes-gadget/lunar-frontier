extends SceneTree
## Fixed QA checkpoints, kept out of the game. Synthetic measurements exercise
## reachability and route editing. crossing.gd is the end-to-end driving test.

const Survey := preload("res://scripts/routes/survey.gd")
const Region := preload("res://scripts/world/region.gd")
const Geology := preload("res://scripts/world/geology.gd")
const Checkpoints := preload("res://tests/routes/checkpoints.gd")


var field := Region.new()
var geology := Geology.new()
var survey := Survey.new()
var errors := 0


func _init() -> void:
	call_deferred("_run")


func _test(label: String, checkpoints: Array) -> void:
	var points := Checkpoints.measure(field, survey, checkpoints)
	var started := Time.get_ticks_usec()
	var plan := survey.validate(points, [])
	var cost := (Time.get_ticks_usec() - started) / 1000.0
	if not plan.ok:
		print("%s fail   %.1f ms   %s  %v" % [label, cost, plan.message, plan.at])
		errors += 1
		return
	print("%s   %.1f ms   %.1f m   %.1f s   %.1f%% grade   %.1f%% bank   %d corrections" %
		[label, cost, plan.distance, plan.seconds, plan.max_grade * 100.0, plan.max_bank * 100.0, plan.corrections])


func _run() -> void:
	if not field.read():
		quit(1)
		return
	geology.prepare(field, 0)
	survey.setup(field, geology)
	for label: String in Checkpoints.ROADS:
		_test(label, Checkpoints.ROADS[label])
	geology.free()
	print("Regional freight route failures  ", errors)
	quit(int(errors > 0))

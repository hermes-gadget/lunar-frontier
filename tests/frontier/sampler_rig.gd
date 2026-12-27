extends SceneTree
## Projection and hand-off regression. Simulation-time steps, no random seeds.
const Hands := preload("res://scripts/crew/field_hands.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const DT := 1. / 60.
var hands := Hands.new()
var actor := Engineer.new()
var eye := Camera3D.new()
var failures := 0
var checks := 0


func check(ok: bool, what: String):
	checks += 1
	if not ok:
		if failures < 8: push_error(what)
		failures += 1


func _initialize():
	test.call_deferred()


func step(phase: float, deep := false, enabled := true, motion := 1., building := false) -> void:
	hands.harvesting(phase >= 0., phase, eye.global_position + Vector3(.1, -.52, -3.81), deep)
	hands.sample(DT, actor, building, enabled, motion)


func test():
	root.add_child(eye)
	root.add_child(actor)
	actor.make()
	eye.current = true
	eye.near = .045
	eye.global_position = Vector3(-5831, 70, 7022)
	for quality in [0, 3]:
		hands.setup(eye, quality)
		for fov in [52., 71., 92.]:
			eye.fov = fov
			for deep in [false, true]:
				hands.event(&"grab")
				var duration := 195 if deep else 42
				var peak := 0.
				var count := 0
				for i in duration:
					step(float(i) / duration, deep)
					var s := hands.sampler
					if not s:
						check(false, "Missing sampler")
						quit(1)
						return
					check(s.visible and hands.activity == &"Grab", "Maintain grip")
					peak = maxf(peak, s.extension)
					count = maxi(count, s._spray.multimesh.visible_instance_count)
					if s._line.visible:
						var back := s._line.to_global(Vector3.UP * .5)
						check(back.distance_to(s._bit.global_position) < .003, "Bit anchored to cable")
					for part in [s._bit, s._piston, s._gauge]:
						check(eye.to_local(part.global_position).z < -eye.near, "Instrument behind near plane")
						check(part.global_transform.is_finite(), "Finite projection")
				check(peak > 3. and peak < 3.81 and count >= 6, "World-space reach and ejecta")
				hands.event(&"grab")
				for i in 13: step(0., deep)
				check(hands.sampler.visible and hands.sampler.extension == 0., "Keep grip through cooldown")
				for i in 10: step(-1.)
				check(not hands.sampler.visible and hands.activity == &"Poise", "Stow after release")
	eye.fov = 71.
	for i in 15: step(.5, false, true, 0.)
	var hold := hands.transform
	for i in 15: step(.5, false, true, 0.)
	check(hold.is_equal_approx(hands.transform), "Reduced motion removes held shake")
	hands.room(true)
	step(.6)
	check(not hands.sampler.visible and hands.skeleton.get_node("WorkHands").visible, "No tool in daywear")
	hands.room(false)
	step(.4)
	step(.5, false, false)
	check(not hands.visible and not hands.sampler.visible, "Hidden hands extinguish the lamp")
	step(.5)
	eye.fov = 30.
	step(.5)
	check(not hands.sampler.visible, "Zoom")
	eye.fov = 71.
	step(.5)
	actor.velocity = Vector3(4., 0., 0.)
	for i in 9: step(.5)
	check(not hands.sampler.visible and hands.activity == &"Run", "Release on sprint")
	actor.velocity = Vector3.ZERO
	step(.5)
	step(.5, false, true, 1., true)
	check(not hands.sampler.visible and hands.activity == &"Lift", "Construction takes priority")
	hands.event(&"survey")
	step(.5)
	check(not hands.sampler.visible and hands.activity == &"Survey", "Scanner takes priority")
	print("Sampler rig   ", checks, " checks   ", failures, " failures")
	quit(1 if failures else 0)

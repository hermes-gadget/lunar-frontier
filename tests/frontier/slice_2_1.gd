extends "res://tests/frontier/interface.gd"
## M1 representative slice captures for the 2.1 interface work: landing HUD,
## Build, Craft, Pack, one machine faceplate and one dense late-game screen.
## Run with a disposable LF_PROFILE under /tmp and LF_FRAMES set, e.g.
##   LF_PROFILE=$(mktemp -d /tmp/lf-slice-XXXXXXXX) LF_FRAMES=/tmp/slice-low \
##     tools/lf --fixed-fps 60 --rendering-method gl_compatibility \
##     --resolution 1280x720 -s tests/frontier/slice_2_1.gd
## Headless runs still traverse the same screens without writing images.
const Scenario:=preload("res://scripts/profiling/scenarios.gd")

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	await wait(24)
	await capture("01-visor-landing")
	await tap(KEY_B)
	await wait(8)
	await capture("02-build")
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_C)
	await wait(8)
	await capture("03-craft")
	# Supplied pack (test fixture): the ready, making and batch states.
	w.pilot.cargo.ore=7
	await tap(KEY_ESCAPE)
	await tap(KEY_C)
	await wait(8)
	await capture("03b-craft-ready")
	await tap(KEY_ENTER)
	await wait(12)
	await capture("03c-craft-making")
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(6)
	await capture("03d-craft-batch")
	await tap(KEY_E)
	await wait(700)
	await capture("03c2-craft-midstroke")
	await wait(950)
	await capture("03e-craft-receipt")
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_I)
	await wait(8)
	await capture("04-pack")
	await tap(KEY_ESCAPE)
	await wait(4)
	close_leg(true,false)

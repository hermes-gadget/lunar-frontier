extends SceneTree
## Run the real one-shot radio queue at the same point as the field visor.
const Channel:=preload("res://scripts/audio/watch_channel.gd")
const Mix:=preload("res://scripts/audio/mix.gd")
const Observations:=preload("res://scripts/frontier/crew/observations.gd")
const Sun:=preload("res://scripts/frontier/industry/daylight.gd")
class Pilot extends Node:
	var channel:=Channel.new()
	var crew:={"staff":[]}
	var daylight:=Sun.new()
	var elapsed:=320.
	var fast:=0
	var freight:={"transit":{"by_mode":{},"fleet":{},"lines":{},"time":120.}}

	func tick(clear:=true)->void:
		Observations.sample(self,clear)
		channel.tick(.1,clear)
var checks:=0
var failures:=0
func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func _initialize():
	_run.call_deferred()

func _run():
	var mix:=Mix.new()
	var w:=Pilot.new()
	root.add_child(mix)
	root.add_child(w)
	var c=w.channel
	w.add_child(c)
	w.daylight._shade_at=w.elapsed+60.
	w.tick()
	check(c.current=="","No voice at an unstaffed site")
	w.crew.staff.append({"room":1})
	w.tick(false)
	check(c.current=="" and not c.pending,"No pending forecast under a map")
	w.fast=60
	w.tick()
	check(c.current=="" and not c.pending,"No stale forecast during a fast shift")
	w.fast=0
	w.daylight._shade_at=-1.
	c.offer("inez_shadow")
	c.silence=.01
	w.tick()
	check(c.current=="" and c.pending.is_empty(),"Retire stale alerts before opening an old queue")
	c.conversation(["inez_aboard","inez_seals"])
	w.daylight._shade_at=w.elapsed+25.
	w.tick()
	check(c.current=="inez_aboard" and c.stream.get_length()>2.1 and c.stream.get_length()<2.2,"Keep Inez’s greeting with its full first sentence")
	check(c.LINES[c.current]=="Hearth, this is Inez." and c.pending==["inez_seals"],"No ramp claim or deferred warning")
	w.daylight._shade_at=-1.
	for i in 110:w.tick()
	check(c.current=="" and c.played.has("inez_seals") and not c.played.has("inez_shadow"),"If shade arrived during a call, say nothing")
	w.daylight._shade_at=w.elapsed+60.
	w.tick()
	check(c.current=="inez_shadow","Announce a confirmed approaching loss of Sun")
	for i in 102:w.tick()
	check(c.current=="" and c.played.has("inez_shadow") and c.pending.is_empty(),"Speak the weather report once")
	var d:Dictionary=w.freight.transit
	d.lines[1]={"kind":"station"}
	d.fleet[7]={"line":1,"mode":"out","load":2,"departed":116.}
	d.by_mode.station=4
	w.tick()
	check(c.current=="","Cargo trains do not summon a driverless truck")
	d.lines[1].kind="terminal"
	d.time=144.
	w.tick()
	check(c.current=="","No retrospective departure call after a long panel visit")
	d.fleet[7].departed=143.
	d.fleet[7].load=0
	w.tick()
	check(c.current=="","Ignore an empty departure")
	d.fleet[7].load=8
	w.tick()
	check(c.current=="inez_dispatch","A loaded Tern leaving its exchange gets the dispatch call")
	c.clear_channel()
	d.by_mode.terminal=1
	w.tick()
	check(c.current=="","Do not cheer a later truck as the first")
	c.clear_channel()
	mix.stand_down()
	w.queue_free()
	mix.queue_free()
	# AudioServer drains the last playback on its own (real-time) clock.
	var release:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<release:await process_frame
	print("Field radio   ",checks," checks   ",failures," failures")
	quit(int(failures>0))

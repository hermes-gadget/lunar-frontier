extends RefCounted
## A recorded commissioning sequence. It has no authority over either
## location, and must never fly the same pallet through the accounts twice.
const Replay:=preload("res://scripts/frontier/orbit/deployment.gd")
const HUD:=preload("res://scripts/frontier/orbit/instruments.gd")
var film:Replay
var clock:=0.

func begin(o)->String:
	var w=o.w
	if not o.online() or o.away() or w.port.in_flight() or w.fast or film:return "Recording unavailable"
	w.book.close()
	w.controls.clear()
	w._held=""
	w.mining_t=0.
	w.audio.mute_field()
	clock=0.
	film=Replay.new()
	o.add_child(film)
	film.station_factory=o.room.showcase
	film.begin(w,o.home,w.quality)
	film.sample(0.)
	w.visor.queue_redraw()
	return ""

func finish(w)->void:
	if not film:return
	film.end()
	film.queue_free()
	film=null
	w.set_pointer(false)
	w.visor.queue_redraw()

func step(w,dt:float)->void:
	if not film:return
	var before:=clock
	clock+=dt
	if clock>=Replay.DURATION:
		finish(w)
		return
	for point:float in [2.67,5.72,9.046]:
		if before<point and clock>=point:w.audio.one("latch","Vehicles",-10.,.74 if point<6. else 1.1)
	film.sample(clock/Replay.DURATION)
	w.visor.queue_redraw()

func draw(h,w)->void:
	var y:float=h.span.y-85.
	var tag:="Cairn   /   "+film.shot
	if clock>7.83:tag+="   ·   %d%% seal"%roundi(clampf(film.pressure,0.,1.)*100.)
	HUD._plate(h,32.,y,540.,tag,HUD.LABEL)
	var u:=clampf(clock/Replay.DURATION,0.,1.)
	h.draw_rect(Rect2(32.,y+50.,540.*u,4.),HUD.NEEDLE)
	HUD._plate(h,h.span.x-381.,y,349.,"REPLAY        %s    Return"%w.controls.hint("use"),HUD.LABEL,22,.5)

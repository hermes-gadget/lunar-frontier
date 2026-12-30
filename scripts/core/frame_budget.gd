extends RefCounted
## Resolve the presentation budget separately from the saved 3D resolution.
## The HUD, projection, physics and user settings never change with the GPU.
const TARGETS := [0,30,45,60,75,90,120,144]
const MINIMUM := 50
const WINDOW := 30
var scale := 100
var ceiling := 100
var target := 0
var active := false
var gpu_ms := 0.
var cpu_ms := 0.
var _costs := PackedFloat32Array()
var _elapsed := 0.
var _hold := 0.
var _windows := 0
var _direction := 0
var _view := RID()
var _measuring := false


static func vrr_limit(hz:float, limit:int) -> int:
	# Godot's recommended cap below the top of an active VRR range.
	# An unavailable refresh rate must never turn into a 1 fps cap.
	if not is_finite(hz) or hz < 24. or hz > 1000.:return limit
	var margin := floori(hz-hz*hz/3600.)
	return mini(margin,limit) if limit>0 else margin


func reset(percent:int, fps:int) -> void:
	ceiling=percent
	scale=ceiling
	target=fps
	active=fps>0 and percent>MINIMUM and percent<=100
	_windows=0
	_direction=0
	_elapsed=0.
	_hold=1.5
	gpu_ms=0.
	cpu_ms=0.
	_costs.clear()


func configure(view:Window, percent:int, fps:int, profile:bool) -> void:
	reset(percent,fps)
	_view=view.get_viewport_rid()
	var measure := (profile or active) and DisplayServer.get_name()!="headless"
	# The standalone benchmark owns its own timer and never enables this
	# controller. Do not disable timers owned by a different consumer.
	if measure!=_measuring:
		RenderingServer.viewport_set_measure_render_time(_view,measure)
		_measuring=measure


func frame(view:Window, dt:float) -> void:
	if not _measuring:return
	gpu_ms=RenderingServer.viewport_get_measured_render_time_gpu(_view)
	cpu_ms=RenderingServer.viewport_get_measured_render_time_cpu(_view)
	if not active:return
	var before:=scale
	sample(dt,gpu_ms)
	if scale!=before:view.scaling_3d_scale=scale*.01


func sample(dt:float, milliseconds:float) -> void:
	if not active:return
	# Loading stalls, a paused window and a missing GPU timer cannot tell
	# us what resolution to draw. CPU-bound scenes keep their detail.
	if not is_finite(dt) or dt<=0. or dt>.5 or not is_finite(milliseconds) or milliseconds<=0.:
		_costs.clear()
		_elapsed=0.
		_direction=0
		_windows=0
		return
	if _hold>0.:
		_hold-=dt
		return
	_elapsed+=dt
	_costs.append(milliseconds)
	if _costs.size()<WINDOW or _elapsed<.4:return
	_costs.sort()
	var load_fraction:=_costs[floori(.75*(_costs.size()-1))]*target*.001
	_costs.clear()
	_elapsed=0.
	var step:=-1 if load_fraction>1.035 else (1 if load_fraction<.74 else 0)
	_windows=_windows+1 if step==_direction else 1
	_direction=step
	# Two slow windows to lower resolution, four fast ones to recover.
	# Never reallocate the viewport in response to a single slow frame.
	if step==0 or _windows<(2 if step<0 else 4):return
	_windows=0
	var increment:=10 if step<0 and load_fraction>1.42 else 5
	var next:=clampi(scale+step*increment,maxi(MINIMUM,ceiling-35),ceiling)
	if next!=scale:
		scale=next
		# Let histories and allocations settle before sampling again.
		_hold=1.5

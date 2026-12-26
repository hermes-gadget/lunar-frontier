extends RefCounted
## A single cancellable forecast. The instrument owns this handle and must
## retire it before the desk closes or a colony is replaced. The worker
## reads the same immutable terrain heights as the open desk.
const Calculation:=preload("res://scripts/sim/shift_study.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const TOTAL:=Calculation.BINS*Calculation.STEPS
var _worker:Thread
var _guard:=Mutex.new()
var _stop:=false
var _slices:=0
var _job:Calculation
var result:Calculation
var ratio:=0.
var network:=0


func begin(grid:Grid,bus:Dictionary,at:float,phase:int) -> void:
	cancel()
	network=bus.id
	ratio=0.
	_stop=false
	_slices=0
	_job=Calculation.new()
	_job.capture(grid,bus,at,phase)
	_worker=Thread.new()
	if _worker.start(_integrate,Thread.PRIORITY_LOW)!=OK:_worker=null


func _integrate() -> void:
	while not _job.done:
		_job.advance(6000)
		_guard.lock()
		var stop:=_stop
		_slices=_job.slices
		_guard.unlock()
		if stop:return


func poll() -> void:
	if result or not _job:return
	if _worker:
		if _worker.is_alive():
			_guard.lock()
			ratio=float(_slices)/TOTAL
			_guard.unlock()
			return
		_worker.wait_to_finish()
		_worker=null
	else:
		_job.advance()
		ratio=float(_job.slices)/TOTAL
	if _job.done:
		ratio=1.
		result=_job
		_job=null


func cancel() -> void:
	if _worker:
		_guard.lock()
		_stop=true
		_guard.unlock()
		_worker.wait_to_finish()
		_worker=null
	_job=null
	result=null
	network=0

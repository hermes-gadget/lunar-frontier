extends Node3D
## This stays on the actual socket. Passengers see the same installation
## from the approaching shuttle, the service camera and the EVA tether.
const Rig:=preload("res://scripts/frontier/orbit/odyssey.gd")
const Works:=preload("res://scripts/frontier/legacy/yard.gd")
const SECTIONS:=preload("res://scripts/frontier/orbit/voyage_parts.gd").SECTIONS
var _ship:Rig
var _yard:Works
var _quality:=0
var _remote:=false
var _last:=-1.

func mount(part:Node3D,q:int,remote:bool)->void:
	name="TransferBerth"
	_quality=q
	_remote=remote
	part.add_child(self)

func update(o,id:int,live:bool,dome=null)->void:
	var v=o.voyage
	if v.anchor!=id:
		if _ship:_ship.hide()
		return
	var changed:=false
	if v.departed:
		if _ship:
			_ship.free()
			_ship=null
		if not v.yard:return
		if not _yard:
			_yard=Works.new()
			add_child(_yard)
			_yard.make(_quality)
			changed=true
		_yard.configure(v.yard)
		_yard.sample(o.age(),live)
	else:
		if not _ship:
			_ship=Rig.new()
			add_child(_ship)
			_ship.make(_quality,_remote)
			changed=true
		_ship.show()
		var paid:int=v.sections+int(not v.job.is_empty())
		var progress:float=v.job.elapsed/SECTIONS[v.sections].seconds if v.job else 1.
		if changed or _last!=progress or _ship.assembled!=paid or _ship.shipped!=v.fills():
			_ship.sample(paid,v.fills(),o.age(),0.,-1.,progress)
			_last=progress
	if changed and dome:dome.isolate(self)

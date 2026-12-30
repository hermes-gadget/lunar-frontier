extends RefCounted
## Count only services a resident can reach from a single commissioned
## home. A second outpost may have its own kitchen and private workspaces.
const Aisles:=preload("res://scripts/frontier/crew/aisles.gd")
const NEEDS:=["bunk","mess","greenhouse","lab","clinic"]
const FITTED:={"crew_wing":["bunk","mess"],"workshop":["lab","greenhouse"]}
var home:=0
var rooms:={}
var by_home:={}
var blocked:={}
var blocked_at:={}
var _links:=Aisles.new()
var _last:=[]
var _revision:=-1
var _hab:RefCounted

func survey(hab:RefCounted,active:Array)->void:
	if _hab!=hab:
		_hab=hab
		_links.setup(hab)
		_revision=-1
	if _last==active and _revision==hab.revision:
		# A room can stay unavailable after a fault changes, for example
		# when the pump comes back before enough air has been supplied.
		if not blocked.is_empty():_diagnose(hab)
		return
	_last=active
	_revision=hab.revision
	home=0
	rooms={}
	by_home={}
	var best:=-1
	for id in active:
		if hab.pieces[id].kind!="hearth":continue
		var services:={}
		var ways:=_links.connected(id,hab.pieces[id].pos)
		for next in ways:
			if next not in active:continue
			for key in FITTED.get(hab.pieces[next].kind,[]):services[key]=next
			for item in hab.fixtures.get(next,[]):
				var key:String=hab.pieces[item].kind
				if key in NEEDS and not services.has(key) and _links.reachable(ways,next,item):
					services[key]=next
		by_home[id]=services
		# A complete early watch takes priority over an isolated clinic.
		var score:=int(services.has("bunk"))*8+int(services.has("mess"))*8
		score+=int(services.has("greenhouse"))*4+int(services.has("lab"))*2+int(services.has("clinic"))
		if score>best:
			home=id
			rooms=services
			best=score
	_diagnose(hab)

func _diagnose(hab:RefCounted)->void:
	blocked={}
	blocked_at={}
	for id in hab.pieces:
		var kind:String=hab.pieces[id].kind
		for key in FITTED.get(kind,[kind]):
			if key not in NEEDS or key in rooms:continue
			var report:Dictionary=hab.inspect(id)
			if key in blocked_at and home:
				# An unconnected spare bed at a remote site shouldn't
				# hide a repair in the selected crew's own circuit.
				if hab._source(blocked_at[key])==home and hab._source(id)!=home:continue
			var note:="Connect to Hearth"
			if report.commissioned:note=hab.fittings.blocked.get(id,"Check access from Hearth")
			elif report.volume>0.:
				if report.leak is Vector3:note="Seal the leak"
				elif not hab._source(id):note="Connect to Hearth"
				elif not report.powered:note="Restore habitat power"
				elif report.pressure<.92:note="Supply breathing air" if report.cartridges else "Filling room"
				else:note="Check life support"
			blocked[key]=note
			blocked_at[key]=id

func quarters_hint(id:int,key:String,site:String)->String:
	# The job follows one Hearth. A working galley across the pass can't
	# replace the one here, and a dry berth here only needs a repair.
	if id==home and blocked_at.has(key):
		var at:int=blocked_at[key]
		if at in _hab.pieces:
			var source:int=_hab._source(at)
			if source==id:return blocked[key]+" · "+site
			if source==0:return "Join the room to "+site+" · rear collar"
	var fitted:Dictionary=by_home.get(id,{})
	if not fitted.has("bunk") and not fitted.has("mess"):
		return "Attach C02 or furnish a room · "+site
	var part:="Berth" if key=="bunk" else "Galley table"
	return "Fit "+part+" in a room · "+site

func note()->String:
	if not home:return "Restore air and power at Hearth"
	for key in ["bunk","mess"]:
		if key in blocked:return blocked[key]+" · "+("Berth" if key=="bunk" else "Galley table")
	if not rooms.has("bunk") and not rooms.has("mess"):return "Connect Crew quarters C02 or furnish a Living module"
	if not rooms.has("bunk"):return "Add a Berth in a connected room"
	if not rooms.has("mess"):return "Add a Galley table in a connected room"
	return "Berth and galley online"

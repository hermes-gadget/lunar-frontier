extends SceneTree
## Read ordinary saves written by two exported processes. This script can
## only run after exit, with a private profile set by probe_linux.py.
var archive:=preload("res://scripts/storage/archive.gd").new()
var failed:=false
var folder:=""

func check(ok:bool,message:String)->bool:
	if not ok:
		failed=true
		push_error(message)
	return ok

func read(file:String)->Dictionary:
	var data:Dictionary=archive._decode(folder.path_join(file))
	if not check(not data.is_empty(),file+" could not be decoded. "+archive.error):return {}
	return data.state

func compare(a:Dictionary,b:Dictionary)->bool:
	return check(a.seed==b.seed and a.district==b.district and not b.sandbox and not b.unlimited,"Different campaign") \
		and check(b.seconds>a.seconds,"Clock failed to advance") \
		and check(a.actor.p.distance_to(b.actor.p)<1.,"Player position changed on restart") \
		and check(a.construction.sites.keys()==b.construction.sites.keys(),"Changed installation IDs") \
		and check(a.industry.links.keys()==b.industry.links.keys(),"Changed link IDs") \
		and check(a.career.crew==b.career.crew,"Changed crew")

func verify(mode:String)->void:
	var quick:Dictionary=archive.read("quick").get("state",{})
	var before:=read("before.lfc")
	if not check(not quick.is_empty(),"Missing quick save") or failed or not compare(before,quick):return
	if not check(before.career.era==quick.career.era and before.career.receipts==quick.career.receipts \
			and before.port.history==quick.port.history,"Restart changed career or flight history"):return
	if mode=="eva":
		var impact:Dictionary=archive.read("auto1").get("state",{})
		var landing:=read("landed.lfc")
		if not check(not impact.is_empty(),"Missing automatic landing save") or failed:return
		for s:Dictionary in [impact,landing,before,quick]:
			if not check(s.seed==quick.seed and s.descent==0. and s.district==0 and s.construction.sites.is_empty() \
					and s.industry.machines.is_empty() and not s.sandbox,"Bad landing or inherited infrastructure"):return
		var distance:float=landing.actor.p.distance_to(before.actor.p)
		check(distance>.25,"Player never left the touchdown position")
		print("Surface walk   %.2f m   Seed %d   No inherited machinery"%[distance,quick.seed])
	else:
		var supplied:=read("supplied.lfc")
		if failed or not compare(supplied,before):return
		if mode=="departure":
			var end:Dictionary=archive.read("auto1").get("state",{})
			if not check(not end.is_empty(),"Missing Mars handover autosave"):return
			check(supplied.career.era==8 and supplied.port.flights==2 and supplied.career.crew==3,"Invalid launch state")
			check(end.seconds-supplied.seconds>=105.,"Third flight was cut short")
			for data:Dictionary in [end,before,quick]:
				check(data.career.era==9 and data.port.flights==3 and data.career.crew==3,"No free play after handover")
				check(data.port.history.slice(0,2)==supplied.port.history and data.port.history.size()==3 \
					and data.port.history[-1].flight==3 and data.port.voyage.is_empty(),"Incorrect tanker receipts")
			print("Native Mars handover   %.1f s   %d logged flights"%[end.seconds-supplied.seconds,quick.port.flights])
		else:
			check(before.port.history==supplied.port.history and before.career.receipts==supplied.career.receipts,
				"Checkpoint history changed while inspecting cargo")
	print("Restart at ",before.actor.p,"   Time %.1f → %.1f   %d sites   %d links   %d crew"%[
		before.seconds,quick.seconds,quick.construction.sites.size(),quick.industry.links.size(),quick.career.crew])

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[1] in ["eva","settlement","departure"]:
		push_error("Expected an isolated probe directory and mode")
		quit(2)
		return
	folder=args[0]
	archive.frontier=true
	verify(args[1])
	quit(int(failed))

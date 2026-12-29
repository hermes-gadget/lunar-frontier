extends SceneTree
## Package three public campaign checkpoints as editable resource data.
## No slot metadata or paths are copied. This utility never loads user://.
const Archive:=preload("res://scripts/storage/archive.gd")
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const STAGES:=["ore_express","transfer_order","transfer_fuel"]

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=4:
		printerr("Pass three replay chapter directories (ore_express, transfer_order, transfer_fuel) and an empty output directory")
		quit(2)
		return
	for i in STAGES.size():
		var key:String=STAGES[i]
		var dest:String=args[3].path_join(key+".tres")
		if args[i].trim_suffix("/").get_file()!=key or FileAccess.file_exists(dest) or not export_chapter(key,args[i],dest):
			printerr("Could not write "+key+" — use a verified chapter and an empty directory")
			quit(1)
			return
	quit(0)

func export_chapter(key:String,folder:String,dest:String)->bool:
	var archive:=Archive.new()
	archive.frontier=true
	var save:Dictionary=archive._decode(folder.path_join("quick.lfc")).get("state",{})
	if save.is_empty() or save.seed!=115810 or save.sandbox or save.unlimited:return false
	if key=="ore_express":
		if not save.freight.train or not save.freight.transit.fleet.has(save.freight.train):return false
	elif save.port.flights!=2 or save.career.era!=8:return false
	if key=="transfer_fuel" and (not save.get("survival",{}).get("protected",false) or save.career.get("stable",0.)<300.):
		printerr("Flight 03 requires a proven Hearth and a full five-minute watch. Verify with frontier/benchmark_reference.")
		return false
	var fixture:=Resource.new()
	fixture.resource_name="South pole   /   "+key.capitalize()
	fixture.set_meta("state",save)
	if ResourceSaver.save(fixture,dest)!=OK:return false
	var check=ResourceLoader.load(dest,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not check or not Manifest.valid(check.get_meta("state",{})):return false
	print(key,"   %.1f s   %d sites   %d crew"%[save.seconds,save.construction.sites.size(),save.crew.size()])
	return true

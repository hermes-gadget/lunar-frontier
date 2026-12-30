extends SceneTree
## Run externally with --main-pack set to a freshly exported PCK.
## Resource remaps must resolve inside that pack without a source checkout.
var failures:=0
var by_type:={}


func problem(note:String) -> void:
	push_error(note)
	failures+=1


func notices(path:String) -> void:
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if not out:
		problem("Could not write engine notices")
		return
	out.store_line("Lunar Frontier uses Godot Engine "+Engine.get_version_info().string+"\n")
	out.store_line(Engine.get_license_text())
	out.store_line("\nComponents distributed with Godot Engine\n")
	for info:Dictionary in Engine.get_copyright_info():
		out.store_line(info.name)
		for component:Dictionary in info.parts:
			out.store_line("    "+", ".join(component.files))
			for paragraph:String in component.copyright:
				out.store_line("    "+paragraph)
			out.store_line("    "+component.license+"\n")
	var clauses:=Engine.get_license_info()
	var keys:=clauses.keys()
	keys.sort()
	for key:String in keys:
		out.store_line("\n"+key+"\n")
		out.store_line(clauses[key])
	out.close()


func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		problem("Expected a runtime asset inventory and output file for notices")
		quit(2)
		return
	if not FileAccess.file_exists("res://project.binary"):
		problem("Expected a packed project")
	for path in ["res://project.godot", "res://tools/package.py", "res://tests/residency/industry_maps.gd"]:
		if FileAccess.file_exists(path):
			problem("Source checkout visible during pack audit: "+path)
	for folder in DirAccess.get_directories_at("res://"):
		if folder not in ["assets","scenes","scripts","shaders",".godot"]:
			problem("Unwanted top-level directory "+folder)
	var list:=FileAccess.get_file_as_string(args[0]).split("\n",false)
	if list.is_empty():problem("No runtime inventory")
	for path:String in list:
		var ext:=path.get_extension()
		by_type[ext]=by_type.get(ext,0)+1
		if ext in ["json","lfh"]:
			if not FileAccess.file_exists(path):
				problem("Missing raw data "+path)
			elif ext=="json" and JSON.parse_string(FileAccess.get_file_as_string(path))==null:
				problem("Unreadable specification "+path)
			elif ext=="lfh" and FileAccess.open(path,FileAccess.READ).get_length()==0:
				problem("Empty height data "+path)
		elif not ResourceLoader.exists(path):
			problem("Missing resource "+path)
	for item:String in ["res://scenes/main.tscn","res://scripts/session/expedition.gd","res://scripts/storage/archive.gd",
		"res://scripts/frontier/expedition.gd","res://scripts/profiling/traverse.gd",
		"res://scripts/frontier/sim/manifest.gd","res://scripts/profiling/expansion.gd"]:
		var resource:=ResourceLoader.load(item)
		if not resource or (resource is Script and not resource.can_instantiate()):
			problem("Cannot load game entry point "+item)
	if failures==0:
		# Exercise the same loads and archive validator as a packaged run.
		var scenarios=ResourceLoader.load("res://scripts/profiling/expansion.gd")
		for key:String in scenarios.CASES:
			var stage=scenarios.new()
			var expedition:Dictionary=stage.state(key,false)
			if expedition.is_empty() or expedition.get("unlimited")!=(key=="construction"):
				problem("Missing or damaged South Pole reference colony for "+key)
			stage.release()
	notices(args[1])
	print("Pack audit. Resources ",list.size(),"  failures ",failures,"   ",by_type)
	quit(int(failures>0))

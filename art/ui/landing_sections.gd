extends SceneTree
## The five east-west profiles share the simulation's polar relief and drift.
## Bake after a terrain or landing change with tools/lf --headless -s
## art/ui/landing_sections.gd. Add -- --check to verify without writing.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const SURVEY:="res://assets/frontier_geo/survey.json"
const OUTPUT:="res://assets/frontier_geo/landing_sections.json"
const HALF:=2000
const INTERVAL:=20

func _initialize()->void:
	var districts:Array=JSON.parse_string(FileAccess.get_file_as_string(SURVEY)).districts
	var bed:=Bed.new()
	bed.load_survey()
	var sections:=[]
	for district in districts:
		var east:=int(district[0])
		var north:=-int(district[1])
		var heights:=[]
		for dx in range(-HALF,HALF+1,INTERVAL):
			heights.append(roundi(bed.base(east+dx,-north)))
		sections.append({"east_m":east,"north_m":north,"height_m":heights})
	var text:=JSON.stringify({"step_m":INTERVAL,"sections":sections})+"\n"
	if "--check" in OS.get_cmdline_user_args():
		if not FileAccess.file_exists(OUTPUT) or FileAccess.get_file_as_string(OUTPUT)!=text:
			push_error("Landing profiles need a fresh bake")
			quit(1)
			return
	else:
		var stream:=FileAccess.open(OUTPUT,FileAccess.WRITE)
		if not stream:
			push_error("Cannot write "+OUTPUT)
			quit(1)
			return
		stream.store_string(text)
		stream.close()
	print("Checked %d landing profiles, %d samples each"%[sections.size(),sections[0].height_m.size()])
	quit()

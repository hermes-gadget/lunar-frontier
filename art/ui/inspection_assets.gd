extends SceneTree
## Encode two original in-game inspection frames as menu textures.
## Keep the complete image. Expedition setup chooses its viewport at draw time.
func _init()->void:
	var inputs:=OS.get_cmdline_user_args()
	if inputs.size()!=2:
		push_error("Expected paths to the original home and exchange captures.")
		quit(1)
		return
	for i in 2:
		var texture:=Image.load_from_file(inputs[i])
		if not texture or texture.get_width()<1280:
			push_error("Expected a full-size inspection frame.")
			quit(1)
			return
		var name:String=["interior","freight"][i]
		var target:="res://assets/identity/inspection_"+name+".webp"
		if texture.save_webp(target,true,.91)!=OK:
			push_error("Could not save "+target)
			quit(1)
			return
		print(inputs[i],"   →   ",target)
	quit()

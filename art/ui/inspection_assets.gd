extends SceneTree
## Encode pairs of original in-game frames as menu textures.
## Keep the complete image. Expedition setup chooses its viewport at draw time.
func _init()->void:
	var inputs:=OS.get_cmdline_user_args()
	var cover:=inputs.size()>0 and inputs[0]=="--title"
	if cover:inputs.remove_at(0)
	if inputs.size()!=2:
		push_error("Pass home and exchange captures, or --title plus arrival and flight captures.")
		quit(1)
		return
	for i in 2:
		var texture:=Image.load_from_file(inputs[i])
		if not texture or texture.get_width()<(2560 if cover else 1280):
			push_error("Expected a full-size inspection frame.")
			quit(1)
			return
		var name:String=(["title-hearth","title-harrier"] if cover else ["inspection_interior","inspection_freight"])[i]
		var target:="res://assets/identity/"+name+".webp"
		if texture.save_webp(target,true,.95 if cover else .91)!=OK:
			push_error("Could not save "+target)
			quit(1)
			return
		print(inputs[i],"   →   ",target)
	quit()

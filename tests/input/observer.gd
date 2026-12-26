extends "res://tools/observer.gd"
## Check the same batches used for the independent first-time playthrough.
var pointer:Array[InputEventMouse]=[]


func send(event:InputEvent) -> void:
	if event is InputEventMouse:pointer.append(event)


func run() -> void:
	await dispatch("at:420,310 +shift lmb -shift +lmb m:120,25 -lmb lmb silent")
	var good:=pointer.size()==8 and controls.is_empty()
	if good:
		good=pointer[1].shift_pressed and pointer[2].shift_pressed and not pointer[3].shift_pressed
		good=good and pointer[1].button_mask==MOUSE_BUTTON_MASK_LEFT and not pointer[2].button_mask
		good=good and pointer[4].button_mask==MOUSE_BUTTON_MASK_LEFT and not pointer[5].button_mask
		good=good and pointer[4].position==Vector2(540,335) and pointer[5].global_position==pointer[4].position
		good=good and not pointer[6].shift_pressed and not pointer[7].button_mask
	print("Observer pointer events ",pointer.size(),"  Shift and drag ",good)
	quit(0 if good else 1)

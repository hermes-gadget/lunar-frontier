extends RefCounted
## A table mountain several hundred metres east of the eye. The local
## triangle scene stays exactly the same. Exercise the same linear RH
## RenderingServer texture bridge used by the editable terrain.
var _eye:Vector3
var _ground:ImageTexture
var _limb:ImageTexture
var _drift:ImageTexture


func _init(eye:Vector3)->void:
	_eye=eye
	var small:=Image.create(2,2,false,Image.FORMAT_RH)
	small.fill(Color.BLACK)
	_drift=ImageTexture.create_from_image(small)
	var image:=Image.create(256,2,false,Image.FORMAT_RH)
	var start:=ceili((.5+(eye.x+350.)/16004.)*256.)
	image.fill_rect(Rect2i(start,0,4,2),Color(eye.y+18.,0.,0.))
	_ground=ImageTexture.create_from_image(image)
	image.fill_rect(Rect2i(start,0,4,2),Color(eye.y,0.,0.))
	_limb=ImageTexture.create_from_image(image)


func measure(solar:RefCounted,sun:Vector3,count:int,limb:=false)->bool:
	var surface:=_limb if limb else _ground
	var massif:=RenderingServer.texture_get_rd_texture(surface.get_rid())
	var drift:=RenderingServer.texture_get_rd_texture(_drift.get_rid())
	return solar.horizon.survey(massif,drift,_eye,sun,count)

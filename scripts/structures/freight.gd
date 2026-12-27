class_name SurfaceFreight
extends RefCounted
## Packages share texture sets by handling class and a removable ID plate on
## each side. Identification colours are per product, never per instance.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const FONT:=preload("res://assets/identity/transit.ttf")
static var _bands:Dictionary={}


static func item(cargo: String, distant:=false) -> Node3D:
	var packed:=load(Catalog.crate(cargo,distant)) as PackedScene
	var box:=packed.instantiate() as Node3D
	box.set_meta(&"product",cargo)
	if not distant: mark(box,cargo)
	return box


static func mark(box:Node3D, cargo:String,info:Dictionary={}) -> void:
	if info.is_empty():info=Catalog.CARGO[cargo]
	if not info.has("code"): return
	var band:=box.find_child("ColorBand",true,false) as MeshInstance3D
	if band==null: return
	if not _bands.has(cargo):
		var original:=band.get_active_material(0) as StandardMaterial3D
		var material:=original.duplicate() as StandardMaterial3D
		var tint:Color=info.tone
		var hue:=fposmod(tint.h+(float(posmod(hash(cargo),127))/127.-.5)*.18,1.)
		material.albedo_color=Color.from_hsv(hue,clampf(tint.s+.44,.48,.97),.89)
		_bands[cargo]=material
	band.set_surface_override_material(0,_bands[cargo])
	for sign_x:float in [-1.,1.]:
		var socket:=box.find_child("CargoLabelLeft" if sign_x<0 else "CargoLabelRight",true,false)
		if not socket: continue
		var text:=Label3D.new()
		text.name="ProductStencil"
		text.font=FONT
		text.font_size=100
		text.outline_size=0
		text.uppercase=true
		text.pixel_size=.00105
		text.text=info.code
		text.rotation.y=sign_x*PI*.5
		text.double_sided=false
		text.shaded=true
		text.modulate=Color("fafbf4")
		text.visibility_range_end=22.
		text.visibility_range_end_margin=2.
		text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		socket.add_child(text)

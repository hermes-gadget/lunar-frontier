extends "res://scripts/ui/drawing.gd"
## Thin independent strip above the progress view. This never receives input.
var stage:=""
var current:=""
var label:=""
var fraction:=0.
var mode:=""


func _draw() -> void:
	if stage.is_empty():return
	layout()
	var pos:=Vector2(margin,margin)
	if mode=="construction":pos=Vector2(center.x-229.,margin)
	if mode=="ignition":pos=Vector2(center.x-229.,89.)
	draw_rect(Rect2(pos,Vector2(458.,46.)),DARK)
	copy(pos+Vector2(12.,23.),stage,18,COPPER,SMALL)
	clipped(pos+Vector2(84.,23.),label,20,236.,PAPER,strong)
	copy(pos+Vector2(445.,23.),current,17,OKAY,SMALL,1.)
	line(pos+Vector2(0.,46.),pos+Vector2(458.,46.),BORDER,2.)
	line(pos+Vector2(0.,46.),pos+Vector2(maxf(1.,458.*fraction),46.),OKAY,3.)

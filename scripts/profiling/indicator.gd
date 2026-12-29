extends "res://scripts/ui/drawing.gd"
## Thin independent strip above the progress view. This never receives input.
var stage:=""
var current:=""
var label:=""
var fraction:=0.
var mode:=""
var visor:Control


## The normal visor and the benchmark share a logical canvas. Respect the
## measured order or guidance card, including wrapped lines and UI scaling.
func anchor(blockers:Array[Rect2]) -> Vector2:
	if mode=="construction":return Vector2(center.x-229.,margin)
	if mode=="ignition":return Vector2(center.x-229.,89.)
	var pos:=Vector2(margin,margin)
	for card:Rect2 in blockers:
		if card.position.y<=margin and card.position.x<=margin and card.end.x>margin:
			pos.y=maxf(pos.y,card.end.y+12.)
	return pos


func polar_anchor(blockers:Array[Rect2],visor_scale:=1.)->Vector2:
	if mode=="crossing":return Vector2(span.x*.5-229.,span.y-65.)
	if mode=="ignition":return Vector2(span.x-495.,123.)
	var panel:=Rect2(35.,172.,458.,48.)
	for card:Rect2 in blockers:
		# The field visor enlarges type on short displays. Convert from
		# its own drawing units before reserving room for the test strip.
		var bounds:=Rect2(card.position*visor_scale,card.size*visor_scale)
		if card.position.x<100. and bounds.end.x>panel.position.x and bounds.position.y<span.y*.5:
			panel.position.y=maxf(panel.position.y,bounds.end.y+12.)
	return panel.position


func _draw() -> void:
	if stage.is_empty() or not is_instance_valid(visor):return
	interface_scale=visor.interface_scale
	var pos:Vector2
	if visor is SurveyVisor:
		layout()
		pos=anchor(visor.keep_clear)
	else:
		layout(Vector2(1450,920))
		# Reserve the compass, passenger board and flight caption. This
		# instrument takes no focus and never replaces the in-game visor.
		pos=polar_anchor(visor._windows,visor.units/units)
	draw_rect(Rect2(pos,Vector2(458.,46.)),DARK)
	copy(pos+Vector2(12.,23.),stage,18,COPPER,SMALL)
	clipped(pos+Vector2(84.,23.),label,20,349.-measure(current,17,SMALL),PAPER,strong)
	copy(pos+Vector2(445.,23.),current,17,OKAY,SMALL,1.)
	line(pos+Vector2(0.,46.),pos+Vector2(458.,46.),BORDER,2.)
	line(pos+Vector2(0.,46.),pos+Vector2(maxf(1.,458.*fraction),46.),OKAY,3.)

extends RefCounted
## The surface record holds geometry and contact type only. Cargo roads
## use the actual route log. These cosmetic marks cannot certify a route.
const STRIDE:=10
const PAGE:=128
const SHEETS:=[0,7,14,26,46]


static func valid(raw:Variant) -> bool:
	if not raw is PackedFloat32Array:return false
	if raw.size()%STRIDE or raw.size()>SHEETS[4]*PAGE*STRIDE:return false
	for i in range(0,raw.size(),STRIDE):
		var right:=Vector2(raw[i],raw[i+1])
		var rear:=Vector2(raw[i+2],raw[i+3])
		var position:=Vector2(raw[i+4],raw[i+5])
		if not right.is_finite() or not rear.is_finite() or not position.is_finite():return false
		if absf(position.x)>3100. or absf(position.y)>3100.:return false
		if absf(right.dot(rear))>.0001 or right.cross(rear)<.03:return false
		if right.length()>.74 or rear.length()>1.7:return false
		var kind:float=raw[i+6]
		if kind!=0. and kind!=1. and kind!=2.:return false
		if not is_finite(raw[i+7]) or absf(raw[i+7])>1.:return false
		if not is_finite(raw[i+8]) or raw[i+8]<.05 or raw[i+8]>2.1:return false
		if not is_finite(raw[i+9]) or raw[i+9]<0. or raw[i+9]>1.:return false
	return true

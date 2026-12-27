extends SceneTree
## Bake the north-up 16 km landing sheet from the same unaltered relief as
## the simulation. Run tools/lf --headless -s art/ui/landing_chart.gd after
## changing massif.lfh. The front end overlays district coordinates live.
const EXTENT:=4001
const SIDE:=1000
const RELIEF:="res://assets/frontier_geo/massif.lfh"
const OUTPUT:="res://assets/identity/landing_chart.webp"
const SHADOW:=Color("162229")
const DARK:=Color("30444c")
const ROCK:=Color("77878a")
const HIGH:=Color("e1dfd1")

func _init()->void:
	var data:=FileAccess.get_file_as_bytes(RELIEF).decompress(2*EXTENT*EXTENT,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=2*EXTENT*EXTENT:
		push_error("Invalid survey dimensions")
		quit(1)
		return
	var source:=Image.create_from_data(EXTENT,EXTENT,false,Image.FORMAT_RH,data)
	source.convert(Image.FORMAT_RF)
	var heights:=source.get_data().to_float32_array()
	var chart:=Image.create_empty(SIDE,SIDE,false,Image.FORMAT_RGB8)
	var light:=Vector3(-.72,.325,-.72).normalized()
	var steps:=PackedInt32Array([4,9,15,25,39,59,93,153,243])
	var lower:=INF
	var upper:=-INF
	for row in SIDE:
		for col in SIDE:
			var x:=col*4+2
			var z:=row*4+2
			var i:=z*EXTENT+x
			var y:=heights[i]
			lower=minf(lower,y)
			upper=maxf(upper,y)
			var dx:=heights[i-2]-heights[i+2]
			var dz:=heights[i-2*EXTENT]-heights[i+2*EXTENT]
			var norm:=Vector3(dx,16.,dz).normalized()
			var sun:=norm.dot(light)
			var horizon:=-1.
			var reach:=mini(x,z)
			for step in steps:
				if step>reach:break
				var slope:=(heights[i-step*(EXTENT+1)]-y)/(5.657*step)
				horizon=maxf(horizon,slope)
			var elevation:=clampf(.44+y/830.,0.,1.)
			var shadow:=smoothstep(.22,.42,horizon)
			var sky:=lerpf(.22,.43,elevation)
			var ink:=SHADOW.lerp(DARK,sky+sun*.22)
			var direct:=DARK.lerp(ROCK,clampf(sun*1.91+.54*elevation-.12,0.,1.))
			direct=direct.lerp(HIGH,smoothstep(.38,.82,sun)*.95)
			ink=direct.lerp(ink,shadow)
			var delta:=absf(fposmod(y+40.,80.)-40.)
			var width:=clampf(Vector2(dx,dz).length()*.49,.73,4.1)
			var edge:=1.-smoothstep(0.,width,delta)
			ink=ink.lerp(HIGH,edge*.18)
			chart.set_pixel(col,row,ink)
	print("Relief range  ",lower," to ",upper," m")
	var result:=chart.save_webp(OUTPUT,true,.94)
	if result!=OK:push_error("Cannot write landing sheet")
	quit(result)

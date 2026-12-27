extends SceneTree
## Art proof at both ledger widths. Run with LF_PROFILE, LF_FRAMES and
## --resolution 1280x720 --disable-render-loop -s tests/frontier/harrier_plate.gd.
const Plate:=preload("res://scripts/frontier/ui/harrier_plate.gd")
const Port:=preload("res://scripts/frontier/port/spaceport.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const CASES:=[{},{"tanker":1},{"tanker":1,"hydrogen_liquid":9,"oxygen_liquid":20},Port.PARTS,
		{"tanker":1,"hydrogen_liquid":1,"oxygen_liquid":0},{"tanker":1,"oxygen_liquid":3,"hydrogen_liquid":2},
		{"tanker":1,"hydrogen_liquid":23,"oxygen_liquid":8},Port.PARTS]
const SHAPES:=[Vector2(730,245),Vector2(600,190)]
var checks:=0
var failed:=0

class Proof extends FlightCanvas:
	func bounds(i:int)->Rect2:
		var side:=i/4
		return Rect2(Vector2(495+920*side,138+(i%4)*266)-SHAPES[side]*.5,SHAPES[side])

	func _draw()->void:
		layout(Vector2(1920,1080))
		draw_rect(Rect2(Vector2.ZERO,span),D.PAPER)
		for i in CASES.size():
			var r:=bounds(i)
			var stock:Dictionary=CASES[i]
			for line in 2:
				var key:="oxygen_liquid" if line else "hydrogen_liquid"
				var tag:="O" if line else "H"
				var n:=str(stock.get(key,0)) if stock.has("tanker") else "-"
				copy(Vector2(r.position.x-93.,r.get_center().y-19.+line*38.),tag+"   "+n,24,D.INK,D.TITLE)
			Plate.draw(self,r,stock,Port.PARTS)

func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE")
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	call_deferred("exercise")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func lamp_check(board:Proof,image:Image,i:int)->void:
	var rect:=board.bounds(i)
	var k:=minf(rect.size.x/720.,rect.size.y/240.)
	var offset:=rect.get_center()-Plate.SIZE*k*.5
	var ratio:=Vector2(image.get_size())/board.span
	for j in 2:
		var start:=Vector2(323.9,91.) if j==0 else Vector2(266.9,149.)
		var key:="hydrogen_liquid" if not j else "oxygen_liquid"
		var count:=0
		for b in 8:
			var pos:=(offset+(start+Vector2.RIGHT*18.5*b)*k)*ratio
			var c:=image.get_pixelv(Vector2i(pos))
			if maxf(c.g,c.b)>.68:count+=1
		check(count==int(CASES[i].get(key,0))/3,"Eight physical bands for "+key+" in case "+str(i))
		var pocket:=Vector2(316,58) if not j else Vector2(259,182)
		var liquid:=0
		for n in 24:
			var sample:=pocket+Vector2.RIGHT*(n+.5)*146./24.
			var pos:=(offset+sample*k)*ratio
			var c:=image.get_pixelv(Vector2i(pos))
			if (c.b-c.g>.12 if not j else c.g-c.r>.22):liquid+=1
		var actual:=int(CASES[i].get(key,0))
		check(absi(liquid-actual)<=1 and (actual==0)==(liquid==0),"Continuous fill for "+key+" in case "+str(i))

func exercise()->void:
	check(Plate.PRINT.get_size()==Vector2(2160,912),"Registration of the two liquid strips")
	check(Plate._fraction({},Port.PARTS,"tanker")==0.,"Empty manifest")
	check(Plate._fraction({"tanker":1},{},"tanker")==0.,"No requirement")
	for key in ["oxygen_liquid","hydrogen_liquid"]:
		var prior:=-1.
		for n in 25:
			var amount:=Plate._fraction({key:n},Port.PARTS,key)
			check(amount>prior and is_equal_approx(amount,n/24.),"Every unit contributes to "+key)
			prior=amount
		check(Plate._fraction({key:29},Port.PARTS,key)==1.,"Clamp overfill")
		check(Plate._fraction({key:-1},Port.PARTS,key)==0.,"Clamp negative amount")
	if DisplayServer.get_name()!="headless":
		var board:=Proof.new()
		board.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		root.disable_3d=true
		root.add_child(board)
		RenderingServer.render_loop_enabled=true
		for i in 2:await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		for i in range(1,CASES.size()):lamp_check(board,image,i)
		var folder:=OS.get_environment("LF_FRAMES")
		if not folder.is_empty():
			DirAccess.make_dir_recursive_absolute(folder)
			check(image.save_png(folder.path_join("harrier-plate.png"))==OK,"Save the proof")
	print("Harrier plate   ",checks," checks   ",failed," failures")
	quit(int(failed>0))

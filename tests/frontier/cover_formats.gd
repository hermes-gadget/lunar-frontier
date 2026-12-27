extends "res://tests/frontier/first_light.gd"
## Run once on an empty profile and once with an ordinary Gateway save.
func exercise()->void:
	if not images:quit(2);return
	await cold()
	var m=shell.menu
	var late:bool="--harrier" in OS.get_cmdline_user_args()
	if not verify(m.art!=null and m.art.resource_path==(m.HARRIER if late else m.HEARTH),"Cover follows the latest colony"):
		finish()
		return
	verify(m.art.get_size()==Vector2(2560,1440),"Full-resolution title")
	m.reduction=true
	for size in [Vector2i(1024,768),Vector2i(1280,800),Vector2i(1680,720),Vector2i(1920,540)]:
		root.size=size
		await wait(6)
		await capture("cover-"+str(size.x))
		verify(root.size==size,"Render at "+str(size))
		var bounds:=Rect2(Vector2.ZERO,m.span)
		for motion in [0.,1.]:
			var r:Rect2=m.framing(motion)
			var top:=Vector2(.76,.097) if late else Vector2(.86,.35)
			var bottom:=Vector2(.72,.85) if late else Vector2(.74,.927)
			verify(bounds.has_point(r.position+r.size*top),"Top of tower or Earth in frame")
			verify(bounds.has_point(r.position+r.size*bottom),"Tyres in contact")
			verify(bounds.has_point(r.position+r.size*Vector2(.944,.69)),"Rover tail in frame")
		for a in m.areas:
			verify(bounds.encloses(a.rect),a.id+" stays on screen")
	finish()

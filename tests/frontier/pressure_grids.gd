extends "res://tests/frontier/hab_pressure.gd"
## Use the same 8 m shell with 4, 2 and 1 m alignments. Split it after
## pressurisation, change partition widths, then open the rooms again.
func shell(id:int,at:Vector3)->void:
	h.place({"kind":"pressure_floor","pos":at,"id":id})
	h.place({"kind":"pressure_roof","pos":at+4.*Vector3.UP,"id":id+1})
	for i in 4:
		h.place({"kind":"pressure_wall","pos":at+h.turn(Vector3.FORWARD*4.,i),"id":id+2+i,"yaw":i})

func divider(id:int,at:Vector3,offset:float)->void:
	h.place({"kind":"pressure_wall","pos":at+Vector3.RIGHT*offset,"yaw":1,"id":id})
	h.tick(0.)

func split_room()->void:
	var at:=Vector3(-32.,12.75,-64.)
	shell(1,at)
	h.tick(0.)
	check(h.hull.visits==4 and h.hull.cells.size()==64,"Coarse traversal with fine overlap ledger")
	var first:int=h.hull.locate(at)
	h.zones[first].air=128.
	h.zones[first].temperature=23.
	for cut in [0,2,-1,3]:
		divider(9,at,cut)
		var count:=4 if cut==0 else 16 if cut==2 else 64
		check(h.hull.visits==count,"Aligned block count "+str(count))
		var left:int=h.hull.locate(at-Vector3.RIGHT*3.8)
		var right:int=h.hull.locate(at+Vector3.RIGHT*3.8)
		check(left!=right and left<0 and right<0 and h.hull.shared.has(9),"Both sides of wall "+str(cut))
		check(h.hull.leaks.is_empty() and h.hull.volumes[left]==(4+cut)*32.,"Correct split volume")
		for zone in [left,right]:
			var record:Dictionary=h.zones[zone]
			check(record.air==record.volume*.5 and is_equal_approx(record.temperature,23.),"Preserve gas at changed resolution")
		var saved:=h.save()
		h=Hab.new()
		h.restore(saved)
		check(h.hull.locate(at+Vector3.RIGHT*3.8)==right and h.zones[right].air==saved.zones[right].air,"Restore the same zone and charge")
		h.remove(9)
		h.tick(0.)
		check(h.zones[first].air==128. and h.vented==0. and h.hull.visits==4,"Recombine without loss")
	h.remove(2)
	h.tick(0.)
	check(h.hull.cells.is_empty() and h.vented==128.,"Removing the canopy vents once")

func independent_halls()->void:
	h=Hab.new()
	var west:=Vector3(-7774.25,-21.5,147.75)
	var east:=Vector3(7631.75,9.25,-52.)
	shell(10,west)
	shell(50,east)
	divider(65,east,1.)
	check(h.hull.visits==68 and h.hull.cells.size()==128,"Off-grid eastern site cannot slow western site")
	check(h.hull.volumes=={-1:256.,-2:160.,-3:96.},"Stable IDs across distant local grids")
	for room in [west,east]:
		for x in range(-4,4):
			for z in range(-4,4):
				var floor_point:Vector3=room+Vector3(x,0.,z)
				var target:=-1 if room==west else -2 if x<1 else -3
				check(h.hull.locate(floor_point)==target,"Lower edge included")
				check(h.hull.locate(floor_point+Vector3(.96,3.95,.96))==target,"Interior corner included")
				check(h.hull.locate(floor_point+Vector3.UP*4.)==0,"Upper edge excluded")
				check(h.hull.locate(floor_point-Vector3.UP*.01)==0,"Floor below excluded")
	h.remove(12)
	h.tick(0.)
	check(h.hull.leaks.size()==1 and h.hull.leaks.has(-1),"One open wall only affects the western hall")
	check(absf(h.hull.leaks[-1].z-(west.z-4.))<.0001,"Marker is on the open face")

func _initialize()->void:
	split_room()
	independent_halls()
	print("Adaptive pressure   ",n," checks   ",failures," failures")
	quit(1 if failures else 0)

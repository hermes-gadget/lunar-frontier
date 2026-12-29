extends "res://tests/frontier/interface.gd"
## Read the production draw's target rectangles and follow them through real input.
const Folio:=preload("res://scripts/frontier/ui/folio.gd")

func label(word:String)->Dictionary:
	for line in w.book.cap_texts:
		if line.s==word:return line
	return {}

func pager()->String:
	var line:=label("Next page")
	if line.is_empty():line=label("First page")
	if line.is_empty():return ""
	return w.book.hit(Vector2(line.x+line.w*.5,line.y)).get("id","")

func resize_book(resolution:Vector2i,zoom:float)->void:
	root.size=resolution
	w.book.interface_scale=zoom
	w.book.queue_redraw()
	await wait(4)
	# With expand, a 4:3 view fits the width and opens up vertically.
	var stretch:=minf(resolution.x/1920.,resolution.y/1080.)
	var actual:=root.get_final_transform()
	verify(is_equal_approx(actual.x.length(),stretch) and is_equal_approx(actual.y.length(),stretch),"Window stretch matches %s at %.3f · got %.3f × %.3f"%[str(resolution),stretch,actual.x.length(),actual.y.length()])

func check_groups(compact:bool)->void:
	var b=w.book
	var seen:={}
	var scale:=Folio.pixel_scale(b)
	var page_turns:=0
	b.change_tab(-b.tab)
	await wait(3)
	for _page in b.tabs.size():
		var next:=pager()
		var ids:=PackedInt32Array()
		var last:=Rect2()
		for area in b.areas:
			var id:String=area.id
			if id in ["prev_tab","next_tab"] or id.begins_with("bar/turn/"):
				var size:Vector2=area.rect.size*scale
				var step:=id in ["prev_tab","next_tab"]
				var minimum:=30. if step else 24.
				verify(minf(size.x,size.y)>=minimum-.01,"At least %.0f px on both axes for %s at %s and %.0f%%"%[minimum,id,str(root.size),b.interface_scale*100.])
				if step:
					var target:Rect2=area.rect
					verify(b.hit(target.position+Vector2.ONE).get("id")==id and b.hit(target.end-Vector2.ONE).get("id")==id,"Group control receives both corners "+id)
			if not id.begins_with("tab/") or id==next:continue
			var i:=id.substr(4).to_int()
			var box:Rect2=area.rect
			var height:=box.size.y*scale
			verify(height>=34.99 and (not compact or height<=40.01),"Group target is %.1f px at %s and %.0f%%"%[height,str(root.size),b.interface_scale*100.])
			verify(b.tab_area.encloses(box) and b.hit(box.end-Vector2.ONE).get("id")==id,"Contained and clickable group target "+id)
			verify(not last.has_area() or (box.position.y-last.end.y)*scale>=1.99,"Group targets have a physical gap")
			last=box
			ids.append(i)
			var name:String="Unlocked" if b.tabs[i]=="Available" else b.tabs[i]
			verify(not label(name).is_empty(),"Group name fits for "+name)
			seen[i]=true
		if not compact:
			verify(next=="" and ids.size()==b.tabs.size(),"All groups fit on the large view")
			break
		if not verify(not ids.is_empty() and next.begins_with("tab/"),"Compact rail has a labelled page target"):return
		var expect:="%d–%d of %d"%[ids[0]+1,ids[-1]+1,b.tabs.size()]
		var range_label:=label(expect)
		verify((find_box("next_tab").position.x-find_box("prev_tab").end.x)*scale>=1.99,"Group controls have a physical gap")
		if verify(not range_label.is_empty(),"Range matches the visible groups   "+expect):
			verify(range_label.px*scale>=11.99,"Range remains legible   "+expect)
			verify(range_label.x+range_label.w<=find_box("prev_tab").position.x-2.,"Range clears the previous group button")
		var page_box:=find_box(next)
		verify(page_box.position.y>=last.end.y and page_box.size.y*scale>=34.99,"Page control clears the group list")
		if not await click(next):return
		page_turns+=1
		verify(b.tab==next.substr(4).to_int(),"Page click selects its actual category")
		if b.tab==0:break
	verify(seen.size()==b.tabs.size() and (not compact or page_turns>1 and b.tab==0),"The mouse can reach all groups at this size")
	verify(b.areas.filter(func(area):return area.id.begins_with("slot/")).size()==10,"All hotbar slots remain visible")

func navigation()->void:
	var b=w.book
	var first_next:=pager().substr(4).to_int()
	if not verify(first_next>1,"The compact opening rail has a later page"):return
	if not await click("tab/"+str(first_next-1)):return
	await tap(KEY_E)
	verify(b.tab==first_next and not label(b.tabs[first_next]).is_empty(),"E reveals the next group across a page boundary")
	await tap(KEY_Q)
	verify(b.tab==first_next-1,"Q returns across the boundary")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(b.tab==first_next,"RB advances across the boundary")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(b.tab==first_next-1,"LB returns across the boundary")
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	wheel.position=root.get_final_transform()*(b.tab_area.get_center()*b.units)
	wheel.global_position=wheel.position
	event(wheel)
	await wait(3)
	verify(b.tab==first_next,"Wheel over the rail advances across the boundary")
	if not await click("tab/"+str(first_next+1)):return
	verify(b.tab==first_next+1,"The later page has direct group targets")
	await type_query("hearth")
	verify(b.current().get("id")=="hearth" and not label("Matches").is_empty(),"Searching still spans all groups")
	if not await click("clear_search"):return
	verify(b.query.is_empty() and b.tab==first_next+1,"Clearing search preserves the later group")

func hearth_preview()->void:
	var b=w.book
	b.change_tab(-b.tab)
	await wait(4)
	var cash:Dictionary=w.pilot.cargo.duplicate()
	var sites:Dictionary=w.works.sites.duplicate(true)
	verify(b.current().id=="hearth" and b.current().verb=="Preview","Hearth retains its preview verb")
	var texts:Array=b.cap_texts.filter(func(line):return "Preview" in line.s)
	verify(texts.size()==1 and not label("Preview site (free)").is_empty(),"One visible free preview label")
	var missing:int=w.net.total(b.current().details.missing)
	verify(not label("Unlocked").is_empty() and label("Available").is_empty(),"The unlocked group has its user-facing name")
	verify(missing>0 and not label("%d parts short"%missing).is_empty(),"Unlocked Hearth still displays the shortage")
	if not await click("design_plan"):return
	verify(b.page=="plan" and b.context.get("design")=="hearth","Plan parts still opens the Hearth bill")
	verify(w.pilot.cargo==cash and w.works.sites==sites and w.ops.forge.is_empty(),"Plan parts spends and places nothing")
	await tap(KEY_ESCAPE)
	if not await click("apply"):return
	verify(not b.visible and w.work.tool=="place" and w.work.kind=="hearth","Clicking free preview opens the site projection")
	await tap(KEY_ESCAPE)
	await tap(KEY_B)
	await pad(JOY_BUTTON_A)
	verify(not b.visible and w.work.tool=="place" and w.work.kind=="hearth","A opens the same site projection")
	verify(w.pilot.cargo==cash and w.works.sites==sites and w.ops.forge.is_empty(),"Preview spends and places nothing")
	await tap(KEY_ESCAPE)

func exercise()->void:
	await cold()
	if not await fresh():finish();return
	w=shell.world
	w.survival.select_project("hearth")
	root.content_scale_size=Vector2i(1920,1080)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await tap(KEY_B)
	w.book.capturing=true
	for resolution in [Vector2i(960,540),Vector2i(1024,768),Vector2i(1280,720),Vector2i(2560,1440)]:
		for zoom in [1.,1.25]:
			await resize_book(resolution,zoom)
			await check_groups(resolution.x<1920)
	await resize_book(Vector2i(960,540),1.25)
	await navigation()
	await hearth_preview()
	finish()

extends "res://tests/frontier/settler.gd"
## Controlled survey. Record the geological charts at all sites before
## testing the atlas controls with one known gallery.
const Cavern=preload("res://scripts/frontier/geo/cavern.gd")

func routes()->void:
	for c in w.geo.caves:
		var m:=Cavern.chart(c)
		var spine:PackedVector3Array=m.main
		verify(m.branches.size()==c.passages.size() and spine.size()==49,"Curve count "+c.name)
		var entry:Vector3=c.pos
		var exit_at:Vector3=c.exit
		entry.y=c.center.y
		exit_at.y=c.center.y
		verify(spine[0].distance_to(entry)<.01 and spine[-1].distance_to(exit_at)<.01,"Portals "+c.name)
		for curve in m.branches:
			for end in [curve[0],curve[-1]]:
				var distance:=INF
				for i in range(1,spine.size()):
					var p:=Geometry3D.get_closest_point_to_segment(end,spine[i-1],spine[i])
					distance=minf(distance,p.distance_to(end))
				verify(distance<.22,"Connected branch "+c.name)
		var marker:=Cavern.station(c,w.geo.bed)
		verify(not w.geo.solid(marker+Vector3.UP*1.4) and w.geo.solid(marker-Vector3.UP*.1),"Marker in air on rock "+c.name)

func field_map()->bool:
	var site:Dictionary=w.geo.caves[3]
	w.pilot.visited[site.name]=true
	await tap(KEY_M)
	if not verify(w.map.visible,"Atlas open"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.map.layer==1 and w.map.rows.size()>=3,"Cave routes accessible"):return false
	if not verify(w.map.rows[0].name==site.name and w.map.rows[1].name==site.formation,"First route identified"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("pos")==site.pos and w.map.level==site.center.y,"Entry and floor slice"):return false
	await capture("01-entry")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	if not verify(w.pilot.pin.get("pos")==Cavern.station(site,w.geo.bed),"Survey instrument pinned"):return false
	await capture("02-post")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("pos")==site.exit,"Second way out pinned by controller"):return false
	await capture("03-exit")
	await tap(KEY_PAGEUP)
	if not verify(w.map.level==site.center.y+5.,"Inspect higher slice"):return false
	await tap(KEY_M)
	if not await reload():return false
	return verify(w.pilot.visited.has(site.name) and w.pilot.pin.get("pos")==site.exit,"Survey and pin survive restore")

func exercise():
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		routes()
		if not await field_map() and not failures:verify(false,"Atlas navigation")
	finish()

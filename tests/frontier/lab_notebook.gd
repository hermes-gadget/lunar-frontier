extends "res://tests/frontier/operations_ui.gd"
## Navigate the laboratory with the ordinary inspector open, including the
## longest recipes, collapsed window and a search with no matching process.
const Art:=preload("res://scripts/frontier/ui/studies.gd")

func _audit()->bool:
	var b=w.book
	b.open("research")
	await wait(5)
	await _sample("10-tech")
	if not await click("tab/1"):return false
	if not verify(b.tab==1 and b.rows.size()>=45,"All alternate processes reachable"):return false
	var products:={}
	var ids:=[]
	for e in b.rows:
		var recipe:Dictionary=w.net.recipes[e.id.get_slice("/",1)]
		var product:String=recipe.outputs.keys()[0]
		verify(Art.KEYS.has(product),"Specimen for "+e.name)
		verify(e.details.standard in w.net.recipes,"Standard comparison for "+e.name)
		products[product]=true
		ids.append(e.id)
	print("CATALOGUE ",ids.size()," methods / ",products.size()," products")
	if not await click("row/"+ids[1]):return false
	verify(b.current().id==ids[1],"Click selects the second process")
	await pad(JOY_BUTTON_DPAD_UP)
	if not verify(b.current().id==ids[0],"Controller returns to first process"):return false
	w.book.interface_scale=1.5
	await _sample("11-first")
	var byproduct:=false
	var complex:=false
	for id in ids:
		if not verify(b.current().id==id,"Arrow reaches "+id):return false
		var recipe:Dictionary=w.net.recipes[id.get_slice("/",1)]
		if recipe.inputs.size()>=3 and not complex:
			complex=true
			await _sample("12-three")
		if recipe.outputs.size()>1 and not byproduct:
			byproduct=true
			await _sample("13-two")
		if "--all" in OS.get_cmdline_user_args():await _sample("recipe-"+id.substr(7))
		if id!=ids.back():await tap(KEY_DOWN)
	await _sample("14-end")
	if not verify(complex and byproduct,"Multi-input and multi-output pages"):return false
	await type_query("zzqq")
	await _sample("15-empty")
	if not verify(not b.rows and b.visible,"An empty search remains editable"):return false
	if not await click("clear_search"):return false
	await wait(5)
	if not verify(b.rows.size()==ids.size(),"Clear query restores the catalogue"):return false
	for i in [2,3,4,0]:
		if not await click("tab/"+str(i)):return false
		if not verify(b.tab==i,"Switch to "+b.tabs[i]):return false
		await _sample("2"+str(i)+"-section")
	for i in b.rows.size()-1:
		await pad(JOY_BUTTON_DPAD_DOWN)
	await _sample("25-flight")
	await pad(JOY_BUTTON_B)
	return true

func exercise():
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		quit(2)
		return
	await cold()
	if not verify(not shell.menu.latest.is_empty(),"Use a disposable campaign checkpoint"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	if not await _audit() and not failures:verify(false,"Audit completed")
	finish()

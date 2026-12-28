extends "res://tests/frontier/interface.gd"
## Rehearse the compact detail/index and leaf return controls in all
## programme eras. Actions must stay on the same task across a refresh.
const Compact:=preload("res://scripts/frontier/ui/orders_compact.gd")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	b.interface_scale=1.25
	await wait(30)
	for era in range(10):
		w.career.era=era
		w.career.refresh(w)
		await tap(KEY_TAB)
		if not await pick("orders"):break
		if not verify(b.page=="orders" and b._compact_orders() and not b.current().is_empty(),"Compact Programme "+str(era)):break
		var key:String=b.current().id
		var target:=Compact.confirm_target(b,b.current())
		verify(target!="" or b.current().verb=="","An actionable objective identifies the Enter target")
		await tap(KEY_LEFT)
		verify(b.context.get("oc_leaf")=="index" and b.current().id==key,"Same objective on index")
		await tap(KEY_ENTER)
		verify(b.context.get("oc_leaf")=="detail" and b.current().id==key,"Return to objective")
		if target!="":
			await tap(KEY_RIGHT)
			verify(b.detail_focus==0 and Compact.confirm_target(b,b.current())==target,"First action matches default")
			await wait(34)
			verify(b.current().id==key and Compact.confirm_target(b,b.current())==target,"Refresh keeps action and objective")
			await tap(KEY_ESCAPE)
			verify(b.detail_focus==-1,"Back out of action row")
		await tap(KEY_ESCAPE)
		verify(b.page=="orders" and b.context.get("oc_leaf")=="index" and b.current().id==key,"Back to same index entry")
		await tap(KEY_ESCAPE)
		verify(b.visible and b.page=="desk" and b.current().id=="orders","Back to job sheet")
		b.close()
		if failures:break
	finish()

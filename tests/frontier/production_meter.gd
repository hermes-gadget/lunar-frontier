extends "res://tests/frontier/field_console.gd"
## Isolated machine bench. Exercise actual menu focus, staged rules and
## guard rails at a commissioned local press without advancing a campaign.

func instrument()->void:
	var b=w.book
	var m:Dictionary=w.net.machines[press]
	if not verify(w.net.configure(press,"press")=="","Mount frame die"):return
	# Feed two real batches and let the supply fail. This gives the chart
	# three measured states and tests a ledger refresh across a grid tick.
	var panel:int=w.next_id
	w.next_id+=2
	if not verify(w.net.add(panel,"solar",m.pos+Vector3.BACK*12.,0.),"Bench array"):return
	if not verify(w.net.wire(panel+1,"power",panel,press)=="","Wire bench"):return
	m.stock={}
	w.net.step(9.)
	m.stock={"ore":4}
	w.net.step(37.)
	w.net.remove(panel)
	m.stock.ore=4
	w.net.step(8.)
	b.open("station",{"id":press})
	await wait(3)
	if b.compact_instrument():
		if not await click("face/pager/tools"):return
	if not await click("face/tool/meter"):return
	if not verify(b.page=="industry_panel" and b.current().id=="orders","Physical meter opens live panel"):return
	var sample:Dictionary=b.current().details.sample
	if not verify(sample.units==2 and sample.shed>=8. and sample.working==16. and sample.starved>=30.,"Show finished output, input delay and genuine power loss"):return
	if not verify(sample.seconds==sample.working+sample.starved+sample.blocked+sample.idle+sample.shed+sample.held+sample.hot,"Every displayed half-second belongs to one state"):return
	w.net.step(.5)
	if not verify(sample.seconds<w.net.meter_reading(press).seconds and b.current().details.sample==sample and b.current().details.hint.contains("Power cut"),"One sample remains coherent until the whole panel refreshes"):return
	await capture("meter-live")
	if not await _select("jacket"):return
	await tap(KEY_ENTER)
	if not verify(m.get("jacket",{}).get("enabled",false),"Enable water jacket from meter"):return
	if not await _select("sieve"):return
	await pad(JOY_BUTTON_A)
	if not verify(m.get("sieve",false),"Engage recovery tray"):return
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1 and b.current().id=="add","Reach local rule controller"):return
	await pad(JOY_BUTTON_A)
	if not await _select("new/press"):return
	await tap(KEY_ENTER)
	if not verify(b.context.has("edit_rule") and not m.has("program"),"Staged changes leave drive alone"):return
	if not await _select("high"):return
	await pad(JOY_BUTTON_A)
	if not verify(b.context.edit_rule.high==3,"Edit upper mark"):return
	await capture("meter-sensor")
	if not await _select("save"):return
	await tap(KEY_ENTER)
	if not verify(m.get("program",[]).size()==1 and m.program[0].high==3 and b.page=="industry_panel" and b.tab==1,"Commit and return to rule list"):return
	if not await _select("edit/press"):return
	await pad(JOY_BUTTON_A)
	if not await _select("low"):return
	await pad(JOY_BUTTON_A)
	await tap(KEY_ESCAPE)
	if not verify(m.program[0].low==0 and b.tab==1,"Cancel restores previous marks"):return
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _select("target"):return
	await tap(KEY_ENTER)
	if not await _select("trial"):return
	await pad(JOY_BUTTON_A)
	if not verify(m.get("trial",{}).get("target")==1,"Start a goal on the local meter"):return
	await capture("meter-trial")
	await tap(KEY_ENTER)
	if not verify(not m.has("trial"),"Cancel trial without recording a result"):return
	w.net.step(81.)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==3 and b.current().details.chart.minutes>=2,"Full minutes appear on History"):return
	await capture("meter-history")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==4 and b.current().id=="relay/add","Signal deck reachable"):return
	await tap(KEY_ENTER)
	if not await _select("relay/above"):return
	await pad(JOY_BUTTON_A)
	await tap(KEY_ESCAPE)
	if not verify(not m.has("interlock") and b.tab==4,"Back discards relay test"):return
	if not await _select("relay/add"):return
	await tap(KEY_ENTER)
	if not await _select("relay/save"):return
	await tap(KEY_ENTER)
	if not verify(m.get("interlock",{}).get("active",false) and b.tab==4,"Save a real relay condition"):return
	await capture("meter-contacts")
	if not await _select("relay/bypass"):return
	await pad(JOY_BUTTON_A)
	if not verify(not m.interlock.active,"Local override"):return
	if not await _select("relay/edit/0"):return
	await tap(KEY_ENTER)
	if not await _select("relay/remove"):return
	await tap(KEY_ENTER)
	if not verify(not m.has("interlock"),"Clear final contact"):return
	await tap(KEY_ESCAPE)
	if not verify(b.page=="station","Back to physical machine"):return
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _select("instrument"):return
	await tap(KEY_ENTER)
	verify(b.page=="industry_panel","Reach the identical meter through Service")
	b.close()
	b.open("station",{"id":press})
	for step in 10:await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(b.page=="industry_panel","Controller can focus the last face tool")
	b.close()


func exercise():
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		if await _commission():await instrument()
	finish()

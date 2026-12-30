extends SceneTree
## Compare the menu rows without running a shift or loading a save.
const Shifts:=preload("res://scripts/frontier/ui/shift_clock.gd")
const Ledger:=preload("res://scripts/frontier/ui/ledger.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")

class Trial extends Node:
	var net:=Network.new()
	var daylight:=Shifts.Sun.new()
	var actor:={"comfortable":true}
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	var freight:={"riding":false}
	var return_walk:=Shifts.ReturnWalk.new()
	var career:={}
	var elapsed:=0.
	var unlimited:=false
	var _solar_alert:=false
	var works=self
	func shift_warnings()->String:return ""
	func target_items(_list:Dictionary)->Dictionary:return {}

var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)

func _initialize()->void:
	var w:=Trial.new()
	var b:=Ledger.new()
	b.w=w
	b.strong.base_font=b.typeface
	b.strong.variation_embolden=.52
	# At 960 × 540 with large type and a scroll rail, Folio leaves 141
	# logical pixels for a warning at its minimum 19 px label size.
	for label in ["Solar +35:59","Low air +35:59","Return +35:59"]:
		check(b.measure(label,19,b.strong)<=141.,"Fit compact readout "+label)
	w.net.clock=Shifts.Grid.EVENT_AT-420.
	Shifts.populate(b)
	check(b.rows[0].readout=="" and b.rows[1].readout=="Solar +05:00","Include an alert exactly at the requested endpoint")
	check(b.rows[1].details.seconds==300 and b.rows[1].aux=="Grid watch" and b.rows[1].tint==b.WARN,"Preserve duration and watch control")
	check(Shifts.air_readout(w)=="Inside   ·   Breathable","No tank warning in breathable rooms")
	w.actor.comfortable=false
	w.career.life=true
	w.pilot.reserve=360.
	var air:=Shifts.air_readout(w)
	check("8m 00s" in air and "1× after a shift" in air,"Explain continuing suit draw alongside the real reserve")
	check("back to 1×" in b.rows[1].description and not "pauses" in b.rows[1].description,"Ending acceleration is not a pause")
	check(Shifts.next_alert(w)=={"seconds":120.,"reason":"Low air"},"Use upgraded oxygen rate")
	w.return_walk.safe=true
	w.return_walk.seconds=360
	check(Shifts.next_alert(w)=={"seconds":60.,"reason":"Low return margin"},"Earlier walk-home warning wins")
	w.return_walk.urgent=true
	check(Shifts.next_alert(w).reason=="Low air","An urgent walk does not trigger again")
	w.unlimited=true
	check(Shifts.air_readout(w)=="EVA   ·   Unlimited air","Do not suggest air use in unlimited sandbox")
	check(Shifts.next_alert(w).reason=="Solar alert","Unlimited oxygen does not drain")
	w.unlimited=false
	w.pilot.reserve=270.
	b.selected=0
	b.visible=true
	b.message=""
	Shifts.invoke(b,"1",true)
	check(b.visible and "Refill your suit" in b.message,"A newly low reserve blocks Grid watch even when its row was safe")
	b.rows.clear()
	Shifts.populate(b)
	check(b.rows[0].readout=="Low air now" and b.rows[0].details.alert.seconds==0.,"Low reserve stops immediately")
	check(b.rows[0].verb=="Check air" and b.rows[0].aux=="","Do not advertise a shift that must fail immediately")
	b.message=""
	Shifts.invoke(b,"1",false)
	check(b.visible and b.selected==0 and "breathable room" in b.message,"Leave the shift clock open when air is low")
	w.actor.comfortable=true
	check(Shifts.air_ready(b),"Cabin air permits a shift")
	w.actor.comfortable=false
	w.unlimited=true
	check(Shifts.air_ready(b),"Unlimited air permits a shift")
	check(Shifts.next_alert(w).reason=="Solar alert","Low oxygen does not halt an unlimited shift")
	w.unlimited=false
	w.pilot.tank=2
	w.pilot.reserve=540.
	check(not Shifts.air_ready(b),"Apply the same cutoff to the installed tank")
	w.pilot.reserve=600.
	check(Shifts.air_ready(b),"A short but useful shift remains available above cutoff")
	check(Shifts.next_alert(w).seconds==80.,"Threshold follows installed capacity")
	w.actor.comfortable=true
	w.net.clock=Shifts.Grid.EVENT_AT-90.
	check(Shifts.next_alert(w).seconds==0.,"A pending solar alert is due now")
	w._solar_alert=true
	check(Shifts.next_alert(w).seconds==Shifts.Grid.CYCLE-30.,"Resuming after the alert skips that warning")
	w.net.clock=Shifts.Grid.EVENT_AT+30.
	b.rows.clear()
	Shifts.populate(b)
	check(b.rows[3].readout=="" and b.rows[4].readout=="Solar +33:30","One hour reaches the next alert during an active event")
	b.free()
	w.free()
	print("Shift alerts   %d failures"%failures)
	quit(int(failures>0))

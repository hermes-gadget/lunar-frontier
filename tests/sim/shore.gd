extends "res://tests/sim/grid.gd"
const Inverter:=preload("res://scripts/sim/shore.gd")


func _init() -> void:
	if not world.read():
		quit(1)
		return
	net.field=world
	var rig:=add("digger",world.site("Cold Cut"))
	var bank:=add("battery",rig.position+Vector3.RIGHT*9.)
	var high:=world.site("Sun Saddle")
	var sun:=add("solar",high,Grid.face_sun(0.))
	var other:=add("press",high+Vector3.BACK*9.)
	leads[3].closed=false
	net.rebuild(units,leads)
	var reel:=net.service
	var a:=net.bus_for(rig.id)
	var b:=net.bus_for(sun.id)
	net.dispatch(0.,0.)
	expect(not rig.powered,"No shadow source")
	expect(other.powered,"Sunny work cell")
	expect(reel.accessible(Vector3.ZERO,Vector3.RIGHT*12.) and not reel.accessible(Vector3.ZERO,Vector3.RIGHT*12.02),"Reel length")
	reel.attach(rig.id,Inverter.SOURCE)
	var capacity:=reel.charge
	net.dispatch(0.,0.)
	expect(rig.powered and is_equal_approx(capacity,reel.charge),"Preview without energy")
	for i in 800:
		var from:=reel.charge
		var stored:float=bank.energy
		net.dispatch(float(i)*.25,.25)
		expect(rig.powered and a.absent==0. and b.rover==0.,"Single island")
		var kwh:=reel.flow*.25/3600.
		expect(absf(from-reel.charge-kwh/Inverter.INVERTER_YIELD)<.00000001,"Pay inverter loss")
		expect(absf((bank.energy-stored)/Grid.CELLS.battery.efficiency+rig.draw*.25/3600.-kwh*(1.-a.loss))<.00000001,"Physical store credit")
		expect(reel.flow<=Inverter.OUTPUT and reel.flow>=0.,"Regulator")
	var forecast:=net.forecast(a,200.,12,30.)
	expect(not forecast[3].shed and forecast[3].power>1.4,"Forecast on a tether")
	reel.unplug()
	var before:=reel.charge
	var previous:float=bank.energy
	net.dispatch(200.,1.)
	expect(rig.powered and reel.flow==0. and reel.charge==before and bank.energy<previous,"Bank handover")
	reel.attach(rig.id,Inverter.SINK)
	net.dispatch(200.,1.)
	expect(reel.charge==before and reel.flow==0.,"No credit for stored external power")
	reel.charge=20.
	reel.attach(other.id,Inverter.SINK)
	net.dispatch(0.,0.)
	for n in 180:
		var previous_charge:=reel.charge
		net.dispatch(float(n)*.25,.25)
		var expected:float=b.generation-other.draw
		expect(reel.flow<0. and absf(reel.flow+expected)<.00001 and other.powered,"Only surplus")
		expect(absf(reel.charge-previous_charge-expected*Inverter.CHARGING_YIELD*.25/3600.)<.0000001,"Charge loss")
	reel.charge=Inverter.CAPACITY-.00003
	net.dispatch(40.,1.)
	expect(is_equal_approx(reel.charge,Inverter.CAPACITY) and b.waste>0.,"Clamp vehicle input")
	reel.charge=Inverter.PROTECTED+.000067
	reel.attach(bank.id,Inverter.SOURCE)
	net.dispatch(40.,1.)
	expect(is_equal_approx(reel.charge,Inverter.PROTECTED),"Reserve protected")
	net.dispatch(42.,1.)
	expect(reel.flow==0.,"No export below reserve")
	units.erase(bank.id)
	leads.erase(bank.id)
	leads.erase(sun.id)
	net.rebuild(units,leads)
	expect(reel.station==0 and reel.mode==Inverter.OPEN,"No phantom socket")
	print("Parked inverter and charger. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))

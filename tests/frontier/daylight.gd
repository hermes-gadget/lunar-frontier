extends SceneTree
## This ridge interrupted a real pilot's first motor line. Keep the terrain
## and panel coordinates explicit so that the test runs without their save.
const Region:=preload("res://scripts/frontier/geo/region.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Sun:=preload("res://scripts/frontier/industry/daylight.gd")

class Trial extends Node:
	var net:=Network.new()
	var geo:=Region.new()
	var daylight:=Sun.new()
	var actor:=Node3D.new()
	var elapsed:=0.
	var messages:=[]
	var halts:=[]
	func solar_position(offset:float)->Vector3:return daylight.direction(elapsed+offset)
	func sunlight(p:Vector3,offset:=0.)->float:return daylight.light(self,p,offset)
	func report(message:String,detail:String)->void:messages.append(message+" · "+detail)
	func _halt(message:String)->void:halts.append(message)
	func visit(t:float)->void:
		elapsed=t
		net.clock=t-.5
		net.sun_direction=solar_position(0.)
		net.step(.5,sunlight)
		daylight.watch(self)

var checks:=0
var failures:=0
func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)

func _initialize()->void:
	var w:=Trial.new()
	w.geo.configure(307387)
	w.add_child(w.geo)
	w.add_child(w.actor)
	w.actor.position=Vector3(162.67,.12,53.18)
	var panels:=[Vector3(166.5,-.117,77.),Vector3(154.,.400,51.5),Vector3(164.,-.244,29.5),Vector3(157.5,-.058,36.5)]
	w.net.solar_position=w.solar_position
	w.net.add(1,"depot",Vector3(171.5,-.454,42.),0.)
	for i in panels.size():
		check(w.net.add(i+2,"solar",panels[i],0.),"Place photovoltaic array")
		check(w.net.wire(i+9,"power",1,i+2)=="","Shared bus")
	w.visit(600.)
	var clear:=w.daylight.forecast(w,1)
	check(clear.lit==4 and clear.shade>180. and clear.stable>clear.shade,"Starts illuminated with an approaching shadow")
	check(not w.daylight.hint and w.halts.is_empty(),"No premature halt")
	var previous:=0.
	for t in range(608,1489,8):
		w.visit(t)
		if w.halts and previous==0.:previous=float(t)
	check(w.halts.size()==1 and previous>0.,"One interruption before shadow")
	check(absf(clear.shade+600.-previous-184.)<9.,"Forecast corresponds to the approaching shadow")
	check(w.daylight.nearby(w)==3,"Correct local panel")
	check(w.daylight.hint.begins_with("RIDGE SHADOW"),"Visor distinguishes terrain occlusion")
	w.visit(1489.5)
	var f:=w.daylight.forecast(w,1)
	print("Ridge forecast  ",f)
	check(f.lit==0 and f.first>0. and f.first<f.stable-300.,"Brief return before reliable power")
	check(w.net.forecast(1,180.,w.sunlight).projected==0.,"Outlook includes terrain")
	check(w.net.forecast(1,f.stable,w.sunlight).projected>0.,"Future solar phase includes rotation and visibility")
	var returns:float=w.elapsed+f.first
	var sunrise:float=w.elapsed+f.stable
	w.visit(returns)
	check(w.daylight.forecast(w,1).lit>0,"First sliver of sunlight arrives when predicted")
	for i in Sun.CLEAR_SLOTS:
		w.visit(sunrise+i*Sun.SLOT)
		check(w.daylight.forecast(w,1).lit>=2,"Sustained light lasts at least six slots")
	check(w.net.machines[1].powered,"Load restarts")
	w.visit(1489.5+Sun.PERIOD)
	var repeat:=w.daylight.forecast(w,1)
	check(f.first==repeat.first and f.stable==repeat.stable and f.lit==repeat.lit,"Repeating forecast keeps absolute timestamps correct")
	w.net.machines[3].enabled=false
	check(w.daylight.forecast(w,1).panels==3,"Disabled panels leave the forecast")
	w.free()
	print("Ridge illumination  %d checks  %d failures"%[checks,failures])
	quit(int(failures>0))

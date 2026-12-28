extends "res://tests/frontier/relocation.gd"
const Rails:=preload("res://scripts/frontier/sim/alignment.gd")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	at(42,15)
	var id:=_build([piece("press",Vector3(0.,0.,.29))])
	if not id:finish();return
	var raw:=foundation+Vector3(12.,0.,.12)
	var p:Dictionary=works.snap("depot",raw,0,false,0)
	var guides:=Rails.align(w,p,raw)
	verify(guides.size()==1 and is_equal_approx(p.pos.z,works.sites[id].pos.z),"Fitting axis follows fractional machine")
	verify(guides[0][1].is_equal_approx(w.net.port(id,"belt",true)),"Guide ends on actual output")
	var beyond:=raw+Vector3.BACK
	verify(Rails.align(w,p,beyond).is_empty(),"Outside capture distance")
	verify(Rails.align(w,p,raw,id).is_empty(),"Never attract a moving machine to itself")
	verify(Rails.align(w,piece("digger"),raw).is_empty(),"Never override seam placement")
	var bay:=piece("terminal",Vector3.RIGHT*12.)
	var side:=piece("press",Vector3(12.,0.,-8.))
	var other:=piece("press",Vector3(12.,0.,8.))
	var one:=Rails.access(works,bay,[side],0,true)
	verify(one.has("warning") and not one.has("error"),"Only warn on a usable approach")
	var both:=Rails.access(works,bay,[side,other],0,true)
	verify(both.has("error") and both.blocking.size()==2,"Highlight both obstructions")
	verify(works.check(bay,[side,other]).contains("approach"),"Site validation refuses a trapped bay")
	verify(works.check(other,[side,bay]).contains("approach"),"Cannot obstruct last usable route later")
	var overlap:=Rails.access(works,piece("press"),[],0,true)
	verify(overlap.blocking==[works.box(works.sites[id])],"Show the collision volume of the installed piece")
	finish()

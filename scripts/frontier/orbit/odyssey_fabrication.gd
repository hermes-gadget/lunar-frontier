extends "res://scripts/frontier/orbit/ride_forms.gd"
## Yard members, water shielding and closed-cycle plant. Each moving piece
## is machined about its real hinge. Nothing in this drawing owns a clock.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const ALONG:=Basis(X,PI*.5)
const ARM:=15.36
const SHOE:=1.832
const WING:=3.57
const BANK:=Vector3(5.574,4.77,-22.45)


func _draw(key:String)->void:
	var s:=-1. if key.ends_with("Port") else 1.
	match key.trim_suffix("Port").trim_suffix("Starboard"):
		"Socket":_socket()
		"Arm":_arm(s)
		"Claw":_claw(s)
		"Ready":_ready(s)
		"Hardpoints":_hardpoints()
		"Shield":_shield(s)
		"Regenerator":_regenerator(s)
		"Greenhouse":_greenhouse()
		"Yokes":_yokes()
		"Leaf":_leaf()


func _socket()->void:
	# Continue the shipyard's two overhead rails. Heavy chain reduction
	# housings sit aft of the pivot, clear of a sliding engine bell.
	for s:float in SIDES:
		var p:=Vector3(s*4.469,3.61,-5.3)
		put("panel","dark",p+Z*.71,Vector3(1.09,.93,1.846))
		rod(p-X*.735,p+X*.735,1.128,"alloy")
		for side:float in SIDES:
			var axis:=X*side
			rod(p+axis*.74,p+axis*.93,.926,"amber")
			rod(p+axis*.932,p+axis*.98,.714,"rubber")
			rod(p+axis*.981,p+axis*1.06,.43,"copper")
			bolt(p+axis*1.059,axis,.286,"shell")
			if not detailed:continue
			for j in 8:
				var rim:=axis*.98+Basis(X,j*TAU/8.)*Y*.305
				bolt(p+rim,axis,.066)
		put("panel","shell",p+Y*.556+Z*.93,Vector3(1.062,.43,1.243))
		put("box","amber",p+Y*.777+Z*.73,Vector3(.71,.023,.156))


func _arm(s:float)->void:
	var end:=-Z*ARM
	var front:=X*s
	put("panel","dark",end,Vector3(1.321,.84,.64))
	put("panel","alloy",end-front*.536,Vector3(1.49,.563,.51))
	for signum:float in SIDES:
		var p:=front*(signum*.354)
		put("box","dark",p-Z*ARM*.5,Vector3(.219,.566,ARM))
		put("box","shell",p+Y*.294-Z*ARM*.5,Vector3(.232,.069,ARM))
		rod(p-Y*.28,p-Y*.28+end,.072,"copper")
	# Split the open web with a succession of tapered kingposts. The top
	# rail also protects the two cables running beneath the service walk.
	var base:=Vector3(0.,.155,-.575)
	var arch:=[base]
	for i in 6:
		var t:=(i+1)/6.
		var p:=base-Z*(ARM-1.)*t
		var q:=p+Y*(.42+1.12*sin(t*PI))
		_strut(arch[-1],q,.178,.278,X,"alloy")
		rod(q,p,.16,"dark")
		rod(q,p+Z*1.84,.121,"alloy")
		put("panel","amber",p-Y*.068,Vector3(1.022,.69,.307))
		put("panel","shell",q,Vector3(.456,.34,.289))
		arch.append(q)
	for j in 3:
		put("box","amber",Vector3(.481*s,.05,-ARM+.887+j*.378),Vector3(.075,.45,.221))
	if not detailed:return
	finer(.092)
	for i in 8:
		var cap:=Vector3(s*.48,.02,-.89-i*1.972)
		put("box","alloy",cap,Vector3(.12,.557,.754))
		for signum:float in SIDES:
			bolt(cap+front*.065+Z*(signum*.224),front,.117,"rubber")


func _claw(s:float)->void:
	# Local zero is the heel at the end of the boom. These splines run
	# through the bearing even when both shoes are completely withdrawn.
	var outward:=X*s
	var joint:=-outward*SHOE
	put("box","rubber",joint+outward*1.12,Vector3(2.24,.379,.428))
	for signum:float in SIDES:
		var rail:=joint+Y*.141*signum
		rod(rail,rail+outward*2.32,.177,"alloy")
	put("panel","amber",joint-Y*.196,Vector3(.713,1.025,.601))
	put("panel","dark",joint-Y*.622,Vector3(.561,.388,.741))
	for signum:float in SIDES:
		var side:=joint+signum*Z*.293
		rod(side-Y*.817,side+Y*.029,.196,"copper")
		put("panel","shell",side-Y*.736,Vector3(.494,.32,.295))
	for i in 6:
		put("box","copper",joint+Y*.244+outward*(.49+i*.229),Vector3(.089,.049,.257))
	bolt(joint+Z*.31,Z,.295,"dark")
	bolt(joint+Z*.408,Z,.208,"shell")


func _ready(s:float)->void:
	var joint:=-X*s*SHOE
	for signum:float in SIDES:
		put("box","shell",joint+Z*signum*.308+Y*.173,Vector3(.462,.079,.063))
		put("box","shell",joint+X*signum*.356,Vector3(.079,.238,.314))


func _hardpoints()->void:
	for s:float in SIDES:
		# 3.61 m above berth centre, 15.36 m past the rail ends.
		var p:=Vector3(2.637*s,2.372,29.14)
		put("panel","dark",p,Vector3(1.204,.543,1.667))
		put("panel","amber",p+Y*.286,Vector3(.859,.229,.91))
		rod(p+Y*.343-Z*.568,p+Y*.343+Z*.568,.241,"alloy")
		for signum:float in SIDES:
			var foot:=p+Z*signum*.616
			rod(foot,Vector3(0.,1.12,foot.z-2.24),.159,"alloy")
			bolt(foot+Y*.26,Y,.194,"shell")
			bolt(foot+X*s*.601,X*s,.141,"copper")


func _shield(s:float)->void:
	# The service gap at twelve o'clock clears the spine's long-range
	# antenna. The two outer belts break over the existing nameplate.
	var centre:=-Z*8.87
	var last:=Vector3.ZERO
	for i in 4:
		var angle:float=[39.,72.,108.,143.][i]
		var frame:=Basis(Z,-s*deg_to_rad(angle))
		var r:=frame.y
		var tangent:=frame.x*s
		var p:=centre+r*5.748
		put("panel","dark",p,Vector3(2.763,2.086,3.68),frame)
		for signum:float in SIDES:
			var axle:=p+Z*signum*1.714
			rod(axle-r*.69,axle-r*2.47,.226,"alloy")
			if i:rod(last+Z*signum*1.714,axle,.229,"copper")
			var bundle:=p+Z*signum*.884+r*1.124
			put("panel","shell",bundle,Vector3(3.425,.936,1.674),frame)
			put("panel","alloy",bundle+r*.462,Vector3(2.769,.089,1.34),frame)
			put("panel","shell",bundle+r*.491,Vector3(2.55,.103,1.207),frame)
			put("box","amber",bundle+r*.548,Vector3(.376,.022,1.104),frame)
			var lug:=p+Z*signum*1.854+r*.113
			put("panel","amber",lug,Vector3(2.768,.676,.278),frame)
			put("panel","alloy",lug+Z*signum*.12,Vector3(1.817,.339,.127),frame)
			if detailed:
				for k:float in SIDES:
					bolt(lug+Z*signum*.183+tangent*k*.693,Z*signum,.164,"dark")
		for signum:float in SIDES:
			var line:=p+tangent*signum*1.475+r*1.617
			pipe([line-Z*1.796-r*.651,line-Z*1.796,line+Z*1.796,
				line+Z*1.796-r*.651],.118,"copper",.262)
			put("box","dark",line-r*.17,Vector3(.242,.126,.286),frame)
			if detailed:
				for k in 4:
					var tab:=line+Z*(k-1.5)*.783
					rod(tab-Z*.063,tab+Z*.063,.202,"alloy")
		# Flattened coolant return against the truss, fastening each
		# cartridge to a rail or a corner post.
		var corner:=Vector3(s*2.637,signf(r.y)*2.372,centre.z)
		rod(corner,p-r*.637,.292,"dark")
		last=p


func _regenerator(s:float)->void:
	# Replaceable desiccant cores and a smaller external oxygen buffer.
	# The twin cabins underneath are the original staggered pressure shells.
	var tank:=Vector3(BANK.x*s,BANK.y,BANK.z)
	var out:=X*s
	_skin(tank,[[0.,-4.22],[.389,-4.22,"alloy"],[.389,-3.946],[.86,-3.721,"copper"],
		[1.115,-3.231],[1.122,-3.061,"dark"],[1.122,3.061,"shell"],[1.122,3.231,"dark"],
		[.896,3.713,"copper"],[.478,3.916],[.475,4.186,"alloy"],[0.,4.186]],20,ALONG)
	for j in 3:
		var p:=tank+Z*(j-1.)*2.66
		put("panel","alloy",p-Y*.963,Vector3(2.475,.526,.327))
		put("panel","dark",p-Y*1.278,Vector3(1.621,.724,.597))
		_skin(p,[[1.07,-.214],[1.166,-.208,"rubber"],[1.202,-.17,"alloy"],
			[1.202,.17,"amber" if j==1 else "shell"],[1.182,.224,"alloy"],
			[1.07,.225,"rubber"]],20,ALONG)
		if detailed:
			for k in 7:
				var head:=Vector3.UP.rotated(Z,(k-3.)*.449)
				bolt(p+head*1.195,head,.135,"dark")
	var buffer:=tank+out*1.519-Y*.578
	_skin(buffer,[[0.,-2.874],[.366,-2.767,"copper"],[.526,-2.461],[.526,2.461,"alloy"],
		[.366,2.767,"copper"],[0.,2.874]],16,ALONG)
	for signum:float in SIDES:
		var start:=tank+Z*signum*4.11
		var end:=buffer+Z*signum*2.635
		pipe([start,start+Z*signum*.441,start+Z*signum*.441+out*1.519-Y*.578,
			end],.155,"dark",.392)
		pipe([end+out*.29,end+out*.74,end+out*.74-Y*1.035,end-Y*1.516-out*.269],
			.114,"copper",.277)
		var mount:=buffer+Z*signum*1.786
		ring(mount,Z,.529,.106,"amber",16)
		put("panel","alloy",mount-out*.397,Vector3(.793,.818,.247))
	# Two louvered service panels flank a common bright installation line.
	for j in 2:
		var centre:=tank+Y*1.113+Z*(j-.5)*2.649
		put("panel","shell",centre,Vector3(1.153,.38,2.051))
		put("panel","dark",centre+Y*.204,Vector3(.824,.104,1.732))
		for k in 9:
			var top:=centre+Y*.279+Z*(k-4.)*.169
			put("box","alloy",top,Vector3(.762,.118,.041),Basis(X,.426))


func _greenhouse()->void:
	for s:float in SIDES:
		var tank:=Vector3(BANK.x*s,BANK.y,BANK.z)
		for i in 2:
			var edge:=tank+X*.491*s+Y*1.3+Z*(i-.5)*2.649
			put("box","glow",edge,Vector3(.066,.041,1.562))
			put("box","glow",tank+X*s*1.126+Z*(i-.5)*2.649,Vector3(.077,.257,1.494))


func _yokes()->void:
	for s:float in SIDES:
		var p:=Vector3(s*4.76,4.09,.74)
		for k in 3:
			var eye:=p+Z*(k-1.)*5.9
			var foot:=Vector3(s*2.637,2.372,eye.z)
			put("panel","dark",foot,Vector3(.721,.631,.717))
			_strut(foot,eye,.384,.317,Z,"shell")
			rod(foot-Z*1.417,eye,.151,"alloy")
			rod(eye-Z*.477,eye+Z*.477,.63,"dark")
			rod(eye-Z*.282,eye+Z*.282,.667,"amber")
			pipe([foot-Z*.336,foot+Y*.428-Z*.43,eye+Y*.023-Z*.43],
				.106,"copper")
		rod(p-Z*6.912,p+Z*6.912,.248,"alloy")


func _leaf()->void:
	# Hinge pins alternate knuckles. The wafer surface is shared by all
	# six leaves and remains a single, separately finished optical layer.
	var half:=(WING-.18)*.5
	put("box","cold",Vector3.ZERO,Vector3(WING-.21,.076,13.59))
	for s:float in SIDES:
		var side:=X*s*half
		put("box","dark",side,Vector3(.144,.158,13.855))
		put("box","alloy",side+Y*.074,Vector3(.118,.042,13.875))
		rod(side-Y*.067-Z*6.865,side-Y*.067+Z*6.865,.084,"copper")
		for j in 6:
			var pin:=side+X*s*.09+Z*((j-2.5)*2.426+s*.425)
			rod(pin-Z*.391,pin+Z*.391,.192,"alloy")
			rod(pin-Z*.124,pin+Z*.124,.236,"amber")
		var tip:=Z*s*6.864
		put("box","shell",tip,Vector3(WING-.127,.178,.21))
		put("box","amber",tip+Y*.094,Vector3(.725,.017,.167))
		for k in 6:
			put("box","alloy",Z*s*(k+.5)*1.119-Y*.051,Vector3(WING-.247,.063,.056))
		_strut(tip-X*1.568-Y*.111,tip*.5+X*1.565-Y*.111,.076,.083,Y,"dark")
		_strut(tip*.5+X*1.565-Y*.111,-X*1.568-Y*.111,.076,.083,Y,"dark")
	put("box","shell",Vector3.ZERO,Vector3(WING-.118,.173,.184))

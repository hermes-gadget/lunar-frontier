extends "res://tests/frontier/interface.gd"
## M1 late-game slice captures from a recorded 2.0 campaign checkpoint (a
## real save, copied to the disposable profile as quick.lfc before the run):
##   mkdir -p "$LF_PROFILE/godot/app_userdata/Lunar Frontier 3/colonies"
##   cp dist/Lunar-Frontier-Flight-Log/checkpoints/123.lfc "$LF_PROFILE/.../colonies/quick.lfc"
## Captures: 05-machine (physical machine faceplate), 06-power (grid forecast),
## 07-orders (dense programme screen).
## Run with LF_FRAMES set and a disposable LF_PROFILE under /tmp.

func exercise():
	await cold()
	await shell._load("quick")
	if not await settle():
		finish()
		return
	w=shell.world
	await wait(24)
	w.book.open("grid")
	await wait(12)
	await capture("06-power")
	w.book.close()
	await wait(4)
	w.book.open("orders",{"id":0})
	await wait(12)
	await capture("07-orders")
	w.book.close()
	await wait(4)
	var machine:int=0
	for uid in w.net.machines:
		if not w.works.sites.has(uid):continue
		var kind:String=w.works.sites[uid].kind
		if kind in ["press","smelter","crusher","sinter","kiln","assembler","miner"]:
			machine=int(uid)
			break
	if machine==0 and not w.net.machines.is_empty():machine=int(w.net.machines.keys()[0])
	if machine>0:
		w.book.open("station",{"id":machine})
		await wait(12)
		await capture("05-machine")
		w.book.close()
		await wait(4)
	close_leg(true,false)

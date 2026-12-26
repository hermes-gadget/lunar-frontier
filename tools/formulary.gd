extends SceneTree
## Produce the readable process index from the same tables as the machines.
const Book := preload("res://scripts/sim/process_book.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const HEADINGS := {"digger":"Surface miner","press":"Sintering press","smelter":"Vacuum furnace",
	"purifier":"Ice purifier","electrolyser":"Electrolyser","assembler":"Assembly lathe","cold":"Cryoplant"}


func list(items: Dictionary) -> String:
	var words:=PackedStringArray()
	for key: String in items: words.append(Catalog.freight(key,items[key]))
	return ", ".join(words)


func _init() -> void:
	var file:=FileAccess.open("res://docs/RECIPES.md", FileAccess.WRITE)
	var rules:=Book.compile()
	file.store_line("# Field book · production index\n")
	file.store_line("The %d processes below make %d different products. Each row represents one batch at rated power and ordinary tool speed. Upgrades change the cycle time. These figures describe a fictional industrial economy.\n" % [rules.size(),Catalog.CARGO.size()])
	file.store_line("Run `tools/lf --headless -s tools/formulary.gd` after changing the process definitions. The index includes later stages under development.\n")
	for k: String in HEADINGS:
		file.store_line("## "+HEADINGS[k]+"\n")
		file.store_line("| Phase | Inputs | Output | Seconds |")
		file.store_line("|---:|---|---|---:|")
		for id in Book.for_station(k):
			var r: Dictionary=rules[id]
			var feed:=list(r.input)
			if k=="digger": feed=Catalog.SEAMS[id]
			var note: String=" · "+r.name if r.name!="" else ""
			file.store_line("| %d | %s | %s%s | %d |" % [r.phase,feed,list(r.output),note,r.time])
		file.store_line("")
	file.close()
	quit()

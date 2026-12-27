extends "res://scripts/main.gd"
## Compatibility fixture for recorded tests of the five-order campaign.
## This scene is excluded from native packages and keeps its own slot format.
## New gameplay replays target scenes/main.tscn directly in tests/frontier.
class FirstEditionMenu extends Front:
	func open_sheet(which:String)->void:
		if which=="district":
			command.emit("start","campaign" if _scheme==0 else ("unlimited" if _unlimited else "sandbox"))
		else:super.open_sheet(which)

func _init()->void:
	menu.free()
	menu=FirstEditionMenu.new()

func _fixed_region()->bool:return true

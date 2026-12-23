extends "res://content/descente/chapitre.gd"
## Mountain Hole: the same engine, another massif, its own record. Opened from
## the main menu, at any time: it owes nothing to the campaign of Nacre.
const KEY := "mountain_hole"

func _init() -> void:
	super()
	name = "MountainHole"
	campaign_key = KEY
	start_place = "M01"
	banner = "MOUNTAIN HOLE"
	leave_text = "Retour au menu"
	stay_text = "Rester un moment au bord"

func can_climb_back() -> bool:
	return false

func _ways_out() -> void:
	super()
	if not checkpoint.is_empty() and not checkpoint.visited.is_empty():
		ui.button("Recommencer depuis le camp", "restart")

func _restart() -> void:
	_menu_mode("choice")
	ui.panel("Repartir de zéro ?", banner, 560)
	ui.paragraph("Les personnes remontées et les pièces trouvées dans la montagne seront oubliées. La partie de Nacre n’est pas touchée.")
	ui.button("Garder ma progression", "keep", true)
	ui.button("Recommencer", "wipe")

func _action(chosen: String) -> void:
	match chosen:
		"restart": _restart()
		"keep": _pause()
		"wipe":
			var fresh: Dictionary = record.initial(start_place)
			state.clear()
			state.merge(fresh)
			player.health = 100.0
			state.place = ""
			_resume = false
			checkpoint = {}
			_go(start_place)
		_: super(chosen)

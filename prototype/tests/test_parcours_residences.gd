extends "res://tests/test_parcours_galerie.gd"
## The same controls from the refuge of the 20 down to the relay of the 17.
## The way back up with Jeanne, Marc and Inès is in test_parcours_retour.gd.
const Homes = preload("res://tests/visual_residential_preview.gd")

func _begin() -> void:
	spoken = 8
	var fixture := Homes.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	_restore(saved)

func _mission() -> void:
	await _play([
		_next, _stairs.bind(20), _act.bind("residential", "care"), _read.bind("residential_visits_19"), _rope.bind(19),
		_act.bind("residential", "service_access"), _read.bind("residential_crack_18"), _stairs.bind(18),
		_act.bind("residential", "power"), _act.bind("residential", "reference"), _read.bind("residential_recordings_17"), _relay])

## The plate is copied by hand, then E is held in front of the console.
func _relay() -> void:
	await _use(_named("residential_action_relay"))
	_check(game.relay_panel.visible, "Le relais n’ouvre pas sa vérification.")
	if not failures.is_empty(): return
	game.relay_panel.destination_input.grab_focus()
	await _write("AUBE-20")
	await _type(KEY_ENTER)
	await _write("NACRE-204")
	await _picture_of("relais_17")
	await _type(KEY_ENTER)
	_check(not game.relay_panel.visible, "Le routage exact est refusé.")
	if failures.is_empty(): await _hold_on("residential", "relay", _named("residential_action_relay"))

func _write(words: String) -> void:
	for letter in words:
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = OS.find_keycode_from_string(letter)
			event.unicode = letter.unicode_at(0)
			event.pressed = down
			Input.parse_input_event(event)
		await _ticks(1)

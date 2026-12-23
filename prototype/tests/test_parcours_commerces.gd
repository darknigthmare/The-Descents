extends "res://tests/test_parcours_galerie.gd"
## The same controls from the exhibition of the 23 to the refuge of the 20:
## Mina, Théo and Sofia walked down, the closed barricade of their way cut.

func _begin() -> void:
	spoken = 12
	var fixture := Fixture.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	_restore(saved)

func _mission() -> void:
	await _play([
		_next, _stairs.bind(23), _act.bind("commerce", "shutter"), _read.bind("commerce_deliveries_22"), _calm,
		_call_on.bind("commerce_person_mina"), _escort.bind(["commerce:mina"], 21),
		_act.bind("commerce", "isolation"), _act.bind("commerce", "blanket"), _read.bind("commerce_maintenance_21"),
		_call_on.bind("commerce_person_theo"), _escort.bind(["commerce:theo", "commerce:mina"]),
		_call_on.bind("commerce_person_sofia"), _escort.bind(["commerce:sofia"]),
		_act.bind("commerce", "relay"), _debrief.bind("commerce_finish_20")])

extends "res://tests/test_parcours_residences.gd"
## Inès, Marc and Jeanne walked up from the 17 to the refuge of the 20, the
## closed barricades of their way cut, then the report at the relay.

func _begin() -> void:
	spoken = 4
	var fixture := Homes.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	saved.floor = 17
	saved.completed = false
	saved.seen_floors.append_array([19, 18, 17])
	saved.clues.append_array(["residential_visits_19", "residential_crack_18", "residential_recordings_17"])
	saved.residential = {"phase": "active", "actions": ["care", "service_access", "power", "reference", "relay"], "contacted": [],
		"people": {"jeanne": "waiting", "marc": "waiting", "ines": "waiting"}}
	_restore(saved)

func _mission() -> void:
	await _play([
		_call_on.bind("residential_person_ines"), _escort.bind(["residential:ines"], 18),
		_call_on.bind("residential_person_marc"), _escort.bind(["residential:ines", "residential:marc"], 19),
		_call_on.bind("residential_person_jeanne"), _escort.bind(["residential:ines", "residential:marc", "residential:jeanne"]),
		_stairs.bind(20), _stairs.bind(19), _stairs.bind(18), _debrief.bind("residential_finish_17")])

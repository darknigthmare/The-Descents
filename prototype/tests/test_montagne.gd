extends "res://tests/test_descente_partie.gd"
## Mountain Hole played through its own chapter: three endings, its separate
## record, and the rules of the bridge, the face, the gusts, the colony.
const Mountain = preload("res://content/descente/montagne.gd")

func _open(key: String) -> Node3D:
	var made := Mountain.new()
	made.embedded = true
	made.campaign_key = key
	root.add_child(made)
	return made

func _run() -> void:
	var key := "qa_montagne_%d" % Time.get_ticks_usec()
	chapter = _open(key)
	await process_frame
	_check(chapter.mode == "brief" and chapter.state.place == "M01", "La montagne ne s’ouvre pas sur son camp.")
	_check(not chapter.can_climb_back(), "La montagne propose le refuge de Nacre.")
	chapter._action("enter")
	var order: Array = Places.campaign("M01").keys()
	_check(order == ["M01", "M02", "M03", "M04", "M05", "M06"], "Lieux de la montagne : %s" % [order])
	for id: String in order:
		await _play(id, "Casser")
	_check(ended and chapter.state.ending == "cordee", "Fin attendue : la cordée au complet. Obtenue : " + chapter.state.ending)
	_check(Places.people(chapter.state.facts).size() == 7, "Personnes : %s" % [Places.people(chapter.state.facts)])
	_check(Places.proofs(chapter.state.facts) == Places.proofs_total("M01") and Places.proofs_total("M01") == 6, "Pièces de la montagne.")
	_check(Places.proofs_total() == 28 and Places.facts_in("A14").all(func(f: String) -> bool: return not f.begins_with("M0")), "La montagne a changé le compte de Nacre.")
	var kept: Array = chapter.state.facts.duplicate()
	await _close()
	chapter = _open(key)
	await process_frame
	_check(chapter.state.facts == kept and chapter.state.place == "M06", "La reprise ne retrouve pas la montagne.")
	# Starting again wipes this record only, and only once confirmed.
	chapter._action("restart")
	_check(chapter.state.facts == kept, "Recommencer efface sans confirmation.")
	chapter._action("wipe")
	await process_frame
	_check(chapter.state.place == "M01" and chapter.state.facts.is_empty() and chapter.state.visited.is_empty() and chapter.mode == "brief", "Recommencer ne revient pas au camp.")
	_check(Record.load_checkpoint(Record.path_for(key)).get("facts", [0]).is_empty(), "Le pointage effacé revient.")
	await _close()
	for ending: Array in [["silence", ["M06.arret"]], ["scelles", ["M06.tourne"]]]:
		_check(Places.ending(ending[1]) == ending[0] and Places.epilogue(ending[0], ending[1], {}).size() == 4, "Fin %s." % ending[0])
	await _bridge(key)
	await _face(key)
	await _colony(key)
	DirAccess.remove_absolute(Record.path_for(key))
	for i in 6:
		OS.delay_msec(50)
		await process_frame
	print("PASS montagne: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _at(key: String, place: String, facts: Array) -> Node3D:
	var state := Record.initial("M01")
	state.merge({"place": place, "visited": ["M01", place], "facts": facts}, true)
	_check(Record.save_checkpoint(Record.path_for(key), state) == OK, "Pointage de départ refusé.")
	chapter = _open(key)
	await process_frame
	chapter._action("enter")
	await _settle()
	return chapter.mission

func _bridge(key: String) -> void:
	var mission := await _at(key, "M02", ["M01.cordee"])
	var player: CharacterBody3D = chapter.player
	var middle: Vector3 = mission.carte.world(mission.carte.cells["-"][4])
	_check(chapter._status.text.contains("SANS RELAIS"), "La roche ne coupe pas la radio.")
	# Running builds the swing up to a fall; walking never does.
	await _stand(middle)
	for pace: Array in [[1.0, false], [1.6, true]]:
		player.sway = 0.0
		player.health = 100.0
		for entry in mission._hazards: entry.clock = 0.0
		for i in 150:
			player.noise = pace[0]
			mission._sway(DT)
		_check((player.health < 100.0) == pace[1], "Passerelle au rythme %s : état %s." % [pace[0], player.health])
	# A gust strikes whoever stands, and passes over whoever is low.
	for low: bool in [false, true]:
		player.health = 100.0
		player.crouched = low
		player.noise = 0.0
		var gust: Dictionary = mission._hazards[0]
		gust.merge({"clock": 0.0, "phase": 1, "struck": false}, true)
		var warned: String = mission.danger()
		_check(warned.contains("rafale"), "Rafale sans annonce.")
		chapter._gust.volume_db = -60.0
		for i in 60: chapter._blow(DT)
		_check(chapter._gust.playing and chapter._gust.volume_db > -45.0, "La rafale annoncée ne s’entend pas monter.")
		for i in 400:
			mission._dangers(DT)
			if gust.phase == 0: break
		_check((player.health < 100.0) != low, "Rafale, accroupi %s : état %s." % [low, player.health])
	player.crouched = false
	_check(chapter._air.playing, "Aucun vent sur la passerelle.")
	chapter._menu_mode("pause")
	_check(chapter._air.stream_paused and chapter._gust.stream_paused, "Le vent souffle encore pendant la pause.")
	_check(mission.carte.path(mission.carte.anchors["S"], mission.carte.anchors["N"]).size() > 0, "La passerelle ne relie pas les deux bords.")
	await _close()

func _face(key: String) -> void:
	var mission := await _at(key, "M02", ["M01.cordee"])
	var player: CharacterBody3D = chapter.player
	await _stand(mission.carte.anchors["G"])
	mission.interact()
	_check(mission.is_traversing(), "La paroi ne se prend pas.")
	var slips := 0
	var stops := 0
	var before: int = -1
	for i in 6000:
		if mission.rope.is_empty(): break
		var health: float = player.health
		mission.climb(-DT * mission.CLIMB)
		if player.health < health:
			slips += 1
			# Once bitten: this one is tested before it is trusted.
			for j in 4000:
				mission.climb(-DT * mission.CLIMB)
				if mission.rope.get("grip", -1) == 1: break
			mission.force_hold = true
			for j in 70: mission._hold(DT)
			mission.force_hold = false
			_check(mission._proved.has("E1"), "Éprouver la prise ne la valide pas.")
		var grip: int = mission.rope.get("grip", -1)
		if grip >= 0 and grip != before: stops += 1
		before = grip
	_check(slips == 1 and stops >= 3, "Prises : %d chutes, %d arrêts." % [slips, stops])
	_check(mission.rope.is_empty() and player.global_position.distance_to(mission.carte.anchors["E"]) < 0.6, "La paroi ne mène pas en haut.")
	# Letting go of a hold in the other direction is always allowed.
	mission._proved.clear()
	await _stand(mission.carte.anchors["E"])
	mission.interact()
	for i in 400:
		mission.climb(DT * mission.CLIMB)
		if mission.rope.get("grip", -1) == 0: break
	mission.climb(-0.1)
	_check(mission.rope.get("grip", -1) == -1 and mission.rope.at < 0.30 * mission.rope.length, "La prise retient celui qui renonce.")
	await _close()

func _colony(key: String) -> void:
	var mission := await _at(key, "M04", ["M01.cordee"])
	var player: CharacterBody3D = chapter.player
	var bats: Node3D = mission.presences[0]
	await _stand(mission.carte.anchors["C"] + Vector3(2.4, 0, 0))
	player.lamp.visible = false
	player.noise = 1.0
	for i in 300: bats.tick(DT, player)
	_check(bats.flying == 0.0 and bats.stir == 0.0, "La colonie part sans raison.")
	player.lamp.visible = true
	player.camera.look_at(bats.global_position)
	var told := [0]
	mission.notice.connect(func(text: String) -> void: told[0] += int(text.contains("bruisse")))
	var hush: float = bats._heard[0].volume_db
	for i in 60: bats.tick(DT, player)
	_check(bats._heard[0].volume_db > hush, "La colonie prévient sans bruit.")
	_check(told[0] == 1 and bats.flying == 0.0, "La colonie ne prévient pas avant de partir.")
	for i in 90: bats.tick(DT, player)
	_check(bats._heard[1].volume_db > -10.0, "L’envol ne s’entend pas.")
	_check(bats.flying > 0.0 and not player.lamp.visible and player.health < 100.0, "La lampe ne réveille pas la colonie.")
	for i in 600: bats.tick(DT, player)
	_check(bats.flying <= 0.0 and bats.stir == 0.0, "La colonie ne se repose pas.")
	await _close()

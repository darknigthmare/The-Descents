extends "res://tests/test_parcours_residences.gd"
## The 16 and the refuge of the 15 with the keyboard, from the report of the 17:
## lockers, camera 04, Rémi walked to safety, then the nurse and the way chosen.
const Residential = preload("res://scripts/residential_director.gd")
var chapter: Node3D

func _begin() -> void:
	spoken = 0
	var fixture := Homes.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	saved.floor = 17
	saved.seen_floors.append_array([19, 18, 17])
	saved.clues.append_array(Residential.CLUES.keys())
	saved.residential = {"phase": "complete", "actions": Residential.ACTIONS.keys(), "contacted": ["jeanne", "marc", "ines"],
		"people": {"jeanne": "received", "marc": "received", "ines": "received"}}
	_restore(saved)

func _mission() -> void:
	await _play([_sports, _lockers, _film, _client, _refuge])

func _sports() -> void:
	await _confirm(game.hud.end_panel.footer.get_node_or_null("DescendreAu16"), "Descente au 16")
	await _enter("Le 16")

func _enter(what: String) -> void:
	await _ticks(10)
	var overlay := root.get_node_or_null("ChapitreSportsA16")
	_check(overlay != null and is_instance_valid(overlay.chapter), what + " ne s’ouvre pas.")
	if not failures.is_empty(): return
	chapter = overlay.chapter
	player = chapter.player
	world = chapter.architecture
	query.exclude = [player.get_rid()]
	await _type(KEY_ENTER)
	_check(chapter.mode == "play", what + " reste sur son écran d’entrée.")
	await _ticks(20)

## Same plan of the ground as in the tower; these floors stand at height zero.
func _walk(to: Vector3, radius := 0.4) -> void:
	for attempt in 3:
		grid = _survey(24)
		var way := _trace(_flood(grid, 24, _nearest(grid, _flat(player.position)), false, true), to, radius)
		if way.is_empty(): break
		for point in way:
			for i in 60:
				if _flat(player.position).distance_to(point) < 0.3: break
				_stride(point)
				await _ticks(1)
		_key(KEY_W, false)
		await _ticks(4)
		if _flat(player.position).distance_to(way[-1]) < 0.5:
			_check(true, "")
			return
	_check(false, "%s : hors d’atteinte depuis %s." % [to, player.position])

func _stride(point: Vector2) -> void:
	var turn := wrapf(atan2(player.position.x - point.x, player.position.z - point.y) - player.rotation.y, -PI, PI)
	player.look(Vector2(-clampf(turn, -0.12, 0.12) / player.LOOK_SPEED, 0))
	_key(KEY_W, absf(turn) < 0.35)

func _press_e(expected: String) -> void:
	_check(expected in chapter.mission.prompt(), "« %s » attendu, « %s » proposé à %s." % [expected, chapter.mission.prompt(), player.position])
	if failures.is_empty(): await _type(KEY_E)

func _lockers() -> void:
	await _walk(chapter.mission.PASSAGE + Vector3(0, 0, 1.5))
	await _press_e("Écarter")
	await _ticks(240)
	_check(chapter.mission.snapshot().passage, "Les casiers ne s’écartent pas.")

func _film() -> void:
	await _walk(chapter.mission.CAMERA_STATION, 1.2)
	await _press_e("enregistrement")
	_check(chapter.mode == "recording", "La caméra 04 n’ouvre rien.")
	await _type(KEY_ESCAPE)

func _client() -> void:
	await _walk(chapter.mission.COACH, 1.4)
	await _press_e("monitrice")
	await _walk(chapter.mission.client_position(), 1.6)
	await _press_e("client")
	var trail: Array[Vector3] = [chapter.mission.client_position()]
	for i in 6000:
		var at: Vector3 = chapter.mission.client_position()
		if _flat(at).distance_to(_flat(chapter.mission.WALK_ROUTE.back())) < 0.2: break
		if at.distance_to(trail[-1]) > 0.3: trail.append(at)
		while trail.size() > 1 and _flat(player.position).distance_to(_flat(trail[0])) < 0.5: trail.pop_front()
		if player.position.distance_to(at) < 2.0: _key(KEY_W, false)
		else: _stride(_flat(trail[0]))
		await _ticks(1)
	_key(KEY_W, false)
	await _walk(chapter.mission.REFUGE, 1.2)
	await _ticks(10)
	_check(chapter.mission.snapshot().phase == "received", "Rémi s’arrête à %s." % chapter.mission.client_position())
	await _press_e("bilan du 16")
	_check(chapter.mode == "report", "Le bilan du 16 ne s’ouvre pas.")
	await _picture_of("bilan_16")
	if failures.is_empty(): await _type(KEY_ENTER)
	await _enter("Le refuge du 15")

func _refuge() -> void:
	for stop: Array in [["nurse", "Remettre", "briefed"], ["register", "registre", "read"], ["stores", "reposer", "rested"], ["service", "détour", "route"]]:
		await _walk(chapter.mission.POINTS[stop[0]][0], chapter.mission.POINTS[stop[0]][1] * 0.7)
		await _press_e(stop[1])
		_check(str(chapter.mission.snapshot()[stop[2]]) not in ["", "false"], "Refuge du 15 : « %s » reste sans effet." % stop[0])
		if not failures.is_empty(): return
	await _press_e("bilan")
	_check(chapter.mode == "report", "Le bilan du refuge ne s’ouvre pas.")
	await _picture_of("bilan_15")

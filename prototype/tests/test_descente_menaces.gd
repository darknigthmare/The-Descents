extends SceneTree
## Each threat against a motionless, a careful and a careless player: it must
## notice, announce before it strikes, stop at walls, tire, and have a way out.
const Rooms = preload("res://content/descente/architecture.gd")
const Course = preload("res://content/descente/parcours.gd")
const Player = preload("res://content/descente/joueur.gd")
const Menace = preload("res://content/descente/menace.gd")
const Record = preload("res://content/descente/pointage.gd")
const Places = preload("res://content/descente/catalogue.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures: Array[String] = []
var rooms: Node3D
var course: Node3D
var player: CharacterBody3D

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL ", message)

func _open(id: String, facts: Array = []) -> void:
	_shut()
	var state := Record.initial()
	state.place = id
	state.facts = facts.duplicate()
	rooms = Rooms.new(id, Places.get_place(id), [])
	root.add_child(rooms)
	player = Player.new()
	root.add_child(player)
	course = Course.new()
	course.setup(id, state, rooms, 1)
	root.add_child(course)
	course.start(player)
	player.radio = false
	for i in 3: await physics_frame

func _shut() -> void:
	for node: Node in [course, player, rooms]:
		if is_instance_valid(node): node.free()

func _foe(kind: String) -> Menace:
	for foe: Menace in course.foes:
		if foe.kind == kind: return foe
	return null

## Stand `distance` metres in front of it, in plain sight, on a walkable square.
func _face(foe: Menace, distance: float) -> bool:
	for step in 24:
		var turn := TAU * step / 24.0
		var at: Vector3 = foe.position + Vector3(sin(turn), 0, cos(turn)) * distance
		if rooms.carte.walkable(rooms.carte.mark_at(at)) and foe.clear_to(at) and foe.clear_to(at + Vector3(0.3, 0, 0.3)):
			player.global_position = at + Vector3.UP * 0.07
			foe.face(at - foe.position, 1.0)
			return true
	return false

func _steps(seconds: float, until := Callable()) -> float:
	var frames := int(seconds / DT)
	for i in frames:
		course.tick(DT)
		if until.is_valid() and until.call(): return i * DT
	return seconds

func _run() -> void:
	for kind: String in Menace.SHEET:
		if kind == "E01": continue
		var sheet: Dictionary = Menace.SHEET[kind]
		_check(sheet.windup >= 1.0 and sheet.recover >= 3.0, kind + " : annonce ou récupération trop courte.")
		_check(sheet.damage < 30.0, kind + " : un seul coup coûte trop.")
	for entry: Array in [["A11", "E03"], ["S03", "E04"], ["A09", "E05"], ["S05", "E06"], ["A09", "E07"], ["B04", "E08"], ["A09", "E13"], ["I02", "E14"], ["I03", "E15"], ["I04", "E16"]]:
		await _strike(entry[0], entry[1])
	await _answers()
	await _dangers()
	for id: String in Places.places():
		if Places.get_place(id).get("refuge", false):
			_check(not Places.get_place(id).has("foes"), id + " attaqué.")
	_shut()
	for i in 6: # The mixer lets go of the last sounds.
		OS.delay_msec(40)
		await process_frame
	print("PASS descente menaces: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

## Someone who stands there with everything on gets hit, but never without notice.
func _strike(place: String, kind: String) -> void:
	await _open(place)
	var foe := _foe(kind)
	for other: Menace in course.foes:
		if other != foe: other.settle(true)
	_steps(0.1)
	_check(foe.state == Menace.State.ROUND, kind + " attaque dès l’entrée.")
	foe.grace = 0.0
	var near := 3.0 if kind != "E15" else 6.0
	_check(_face(foe, near), kind + " : pas de place devant.")
	player.lamp.visible = kind == "E07"
	player.camera.rotation.x = 1.4
	player.radio = true
	player.noise = 1.6
	var full: float = player.health
	var warned := _steps(25.0, func() -> bool: return foe.state == Menace.State.WINDUP)
	_check(warned < 25.0, "%s n’arrive jamais au contact (%s)." % [kind, Menace.State.keys()[foe.state]])
	_check(player.health == full, kind + " frappe sans annonce.")
	_check(not course.danger().is_empty(), kind + " : annonce muette.")
	var struck := _steps(6.0, func() -> bool: return player.health < full)
	_check(struck >= 0.95 and struck < 6.0, "%s : coup après %.2f s." % [kind, struck])
	_check(foe.state == Menace.State.RECOVER, kind + " ne récupère pas.")
	# Backing out of reach during the announcement is always enough.
	foe.reset(); foe.grace = 0.0
	_face(foe, near)
	player.health = 100.0
	_steps(25.0, func() -> bool: return foe.state == Menace.State.WINDUP)
	player.global_position = rooms.carte.anchors["S"] + Vector3.UP * 0.07
	player.noise = 0.0
	_steps(4.0)
	_check(player.health == 100.0, kind + " touche à distance.")
	# Out of sight, it gives up and goes home.
	player.radio = false
	var calmed := _steps(70.0, func() -> bool: return foe.state in [Menace.State.ROUND, Menace.State.DONE])
	_check(calmed < 70.0, "%s ne renonce pas (%s)." % [kind, Menace.State.keys()[foe.state]])

func _answers() -> void:
	# E03: stopping the machine gives its steps away and slows it down.
	await _open("A11")
	var foe := _foe("E03")
	_check(is_equal_approx(foe._hunt_speed({"machine": true}), 1.25) and is_equal_approx(foe._hunt_speed({"machine": false}), 0.35), "E03 ne ralentit pas dans le silence.")
	# E04: two crossed lights.
	await _open("S03", ["S03.lampe_1"])
	foe = _foe("E04")
	foe.grace = 0.0
	foe.position = course.beams[0] + Vector3(-2.4, 0, 1.2)
	_check(_face(foe, 4.0), "E04 : pas de place.")
	player.lamp.visible = true
	player.camera.look_at(foe.position + Vector3.UP * 1.2)
	_steps(4.0, func() -> bool:
		player.camera.look_at(foe.position + Vector3.UP * 1.2)
		return foe.state == Menace.State.STUNNED)
	_check(foe.state == Menace.State.STUNNED, "E04 ne recule pas devant deux lumières.")
	# E05: the decoy settles it; a silent player in the dark is ignored.
	await _open("A09")
	foe = _foe("E05")
	_check(not foe._notices({"at": foe.position + Vector3(0, 0, 40), "radio": true, "lure": Vector3.INF}, 40.0), "E05 entend de trop loin.")
	course.learn("leurre_pose")
	_check(foe.state == Menace.State.DONE, "E05 ne se fixe pas sur le leurre.")
	# E06: motionless means absent, gratings halve the vibration.
	await _open("S05")
	foe = _foe("E06")
	var p := {"at": Vector3.ZERO, "lure": Vector3.INF, "noise": 0.0, "high": false}
	_check(not foe._notices(p, 1.5), "E06 sent quelqu’un d’immobile.")
	p.noise = 1.0
	_check(foe._notices(p, 7.0) and not foe._notices(p, 9.0), "E06 : portée de marche.")
	p.high = true
	_check(not foe._notices(p, 5.0), "E06 : les grilles ne protègent pas.")
	# E08: the circuit cannot be changed under his nose, then keeps him away.
	await _open("B04")
	foe = _foe("E08")
	player.global_position = rooms.carte.anchors["Y"] + Vector3.UP * 0.07
	await physics_frame
	foe.position = rooms.carte.anchors["Y"] + Vector3(1.2, 0, 0)
	course._do("Y")
	_check(not course.has_fact("circuit"), "E08 laisse toucher au circuit devant lui.")
	foe.position = foe.home
	course._do("Y")
	_check(course.has_fact("circuit") and foe.state == Menace.State.DONE, "E08 garde sa ronde.")
	# E13: a push gives room, the door isolates him.
	await _open("B06")
	foe = _foe("E13")
	foe._enter(Menace.State.HUNT)
	_face(foe, 1.5)
	_check(foe.can_push(player.global_position), "E13 ne se repousse pas.")
	course.interact()
	_check(foe.state == Menace.State.STUNNED, "E13 : la poussée ne fait rien.")
	course.learn("isole")
	_check(foe.state == Menace.State.DONE, "E13 : la porte ne l’isole pas.")
	# E14: the winch only bites when his chain is there, for six seconds.
	await _open("I02")
	foe = _foe("E14")
	foe.position = rooms.carte.anchors["T"] + Vector3(0, 0, -9)
	course._do("T")
	_check(foe.state != Menace.State.STUNNED, "E14 bloqué à distance.")
	foe.position = rooms.carte.anchors["T"] + Vector3(1, 0, 0)
	course._do("T")
	_check(foe.state == Menace.State.STUNNED and is_equal_approx(foe._stun, 6.0), "E14 : le treuil ne mord pas.")
	# E15: starved for ten seconds, then for good.
	await _open("I03")
	foe = _foe("E15")
	course._do("C")
	_check(foe.state == Menace.State.STUNNED and is_equal_approx(foe._stun, 10.0), "E15 : la dérivation ne l’éteint pas.")
	course.learn("liaison")
	_check(foe.state == Menace.State.DONE, "E15 parle encore.")
	# E16: three supports, in any order for the first two.
	await _open("I04")
	foe = _foe("E16")
	course._do("G")
	_check(foe.state == Menace.State.STUNNED or foe.grace >= 12.0, "E16 : aucun répit après un appui.")
	course._do("F")
	_check(foe.state != Menace.State.DONE and course.open_to(course.place.points.H), "E16 tombe trop tôt.")
	course._do("H")
	_check(foe.state == Menace.State.DONE, "E16 tient sans appui.")

func _dangers() -> void:
	for id: String in Places.places():
		if not Places.get_place(id).has("hazards"): continue
		await _open(id)
		for foe: Menace in course.foes: foe.settle(true)
		var danger: Dictionary = course.place.hazards[0]
		player.global_position = rooms.carte.world(rooms.carte.cells[danger.cells][0]) + Vector3.UP * 0.07
		var told := _steps(danger.get("calm", 8.0) + 1.0, func() -> bool: return course._hazards[0].phase == 1)
		_check(player.health == 100.0 and not course.danger().is_empty(), id + " : danger non annoncé.")
		var hit := _steps(8.0, func() -> bool: return player.health < 100.0)
		_check(hit >= 1.0 and hit < 8.0, "%s : danger après %.1f s." % [id, hit])
		if danger.has("stop"):
			course.learn(danger.stop)
			player.health = 100.0
			_steps(20.0)
			_check(player.health == 100.0, id + " : le danger continue une fois arrêté.")
		told += 0.0

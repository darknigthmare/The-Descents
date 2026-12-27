extends SceneTree
## The presences that never strike: each must show its rule, and the rule must work.
const Record = preload("res://content/descente/pointage.gd")
const DT := 1.0 / 60.0
var Places: Object
var view: SubViewport
var rooms: Node3D
var player: CharacterBody3D
var course: Node3D
var said: Array[String] = []
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	Places = load("res://content/descente/catalogue.gd")
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("FAIL " + label)

func _open(id: String, facts: Array = []) -> void:
	_shut()
	view = SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	rooms = load("res://content/descente/architecture.gd").new(id, Places.get_place(id), facts)
	view.add_child(rooms)
	player = load("res://content/descente/joueur.gd").new()
	view.add_child(player)
	player.set_physics_process(false)
	var record: Dictionary = Record.initial()
	record.place = id
	record.facts = facts
	course = load("res://content/descente/parcours.gd").new()
	course.setup(id, record, rooms, 1)
	view.add_child(course)
	said.clear()
	course.notice.connect(func(text: String) -> void: said.append(text))
	course.start(player)
	for i in 3: await physics_frame

func _shut() -> void:
	if is_instance_valid(view):
		view.free()

func _steps(seconds: float, until := Callable()) -> float:
	for i in int(seconds / DT):
		course.tick(DT)
		if until.is_valid() and until.call(): return i * DT
	return seconds

func _here(kind: String) -> Node3D:
	for presence in course.presences:
		if presence.kind == kind: return presence
	return null

func _run() -> void:
	await _answerer("S06", "V", "reponse", "reponse_vite")
	await _answerer("P666", "C", "appel", "appel_suivi")
	for id: String in ["A14", "B02", "P666"]:
		await _room(id)
	await _choir()
	_shut()
	for i in 6: await process_frame
	print("PASS descente presences: %d checks" % checks if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _answerer(id: String, mark: String, right: String, wrong: String) -> void:
	await _open(id)
	var other := _here("E02")
	_check(rooms.carte.walkable(rooms.carte.mark_at(other.global_position)), id + " : E02 debout dans un mur.")
	player.global_position = rooms.carte.anchors[mark] + Vector3.UP * 0.07
	player.lamp.visible = false
	player.radio = true
	_steps(6.0)
	_check(other.showing and other.calls == 1 and said.any(func(t: String) -> bool: return t.begins_with(other.data.call)), id + " : E02 n’appelle pas.")
	player.radio = false
	_steps(1.0)
	_check(other.unmasked, id + " : la radio coupée ne démasque pas la voix.")
	_steps(30.0)
	_check(other.calls == 1, id + " : E02 insiste trop.")
	_check(other._echo.size() > 6 and other._echo.any(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("absent") == 1.0), id + " : E02 a un regard.")
	_check(other._figure.get_node("Body/Head").rotation.y > 1.5 or other.calling <= 0.0, id + " : E02 appelle sans se tourner.")
	# Lit, it is not there. It never hurts and never moves.
	var place: Vector3 = other.global_position
	player.global_position = place + (rooms.carte.anchors[mark] - place).limit_length(7.0)
	player.camera.look_at(place + Vector3.UP * 1.2)
	player.lamp.visible = true
	_steps(1.5)
	_check(not other.showing, id + " : la lampe ne chasse pas l’image.")
	_check(player.health == 100.0 and other.global_position == place, id + " : E02 agit.")
	# The right question ends it, the wrong one brings it close once.
	course.learn(right)
	_steps(20.0)
	_check(not other.showing, id + " : E02 reste après la bonne question.")
	await _open(id)
	other = _here("E02")
	player.global_position = rooms.carte.anchors[mark] + Vector3.UP * 0.07
	player.lamp.visible = false
	player.radio = true
	_steps(6.0)
	course.learn(wrong)
	_steps(0.2)
	_check(other.showing and other.global_position.distance_to(player.global_position) < 2.5, id + " : E02 ne s’approche pas de qui l’a cru.")
	_steps(8.0)
	_check(not other.showing, id + " : E02 ne repart pas.")

func _room(id: String) -> void:
	await _open(id)
	var ears := _here("E09")
	_check(ears._ears.size() >= 8, id + " : pas assez de combinés.")
	# Far from the walls that move, back turned to them.
	var walls: Vector3 = rooms.carte.world(rooms.carte.cells["["][0])
	player.global_position = rooms.carte.anchors["S"] + Vector3.UP * 0.07
	player.look_at(player.global_position * 2.0 - Vector3(walls.x, player.global_position.y, walls.z))
	await physics_frame
	player.radio = false
	player.noise = 0.0
	_steps(20.0)
	_check(course.shifts == 0 and ears.attention == 0.0, id + " : elle bouge pour qui se tait.")
	player.radio = true
	_steps(4.0)
	_check(course.shifts >= 1 and ears.attention > 0.9, id + " : elle n’entend pas la radio.")
	var near: Node3D = ears._ears[0]
	for ear: Node3D in ears._ears:
		if ear.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position): near = ear
	var to: Vector3 = player.global_position - near.global_position
	_check(absf(angle_difference(near.rotation.y, atan2(-to.x, -to.z))) < 0.3, id + " : les combinés ne se tournent pas.")
	for fact: String in course.place.listen.anchors: course.learn(fact)
	_steps(3.0)
	_check(ears.attention == 0.0, id + " : elle écoute encore après les repères.")

func _choir() -> void:
	await _open("I04", ["I04.appui_1", "I04.appui_2", "I04.appui_3"])
	var choir := _here("E10")
	_steps(0.5)
	_check(choir.links == 3, "E10 : trois liaisons attendues.")
	player.global_position = rooms.carte.anchors["X"] + Vector3.UP * 0.07
	await physics_frame
	_steps(12.0, func() -> bool: return course.wave() > 0.0)
	_check(course.wave() > 0.0 and course.wave() < 1.0, "E10 : la vague n’est pas annoncée.")
	_check(choir._voices.size() == 3 and choir._voices.all(func(m: MeshInstance3D) -> bool: return m.get_blend_shape_value(0) > 0.05), "E10 : les visages ne chantent pas.")
	course.force_hold = true
	_steps(2.0)
	_check(course.held == 0.0 and "tension" in course.prompt(), "E10 : on isole pendant la vague.")
	_steps(12.0, func() -> bool: return course.has_fact("energie"))
	_check(course.has_fact("energie"), "E10 : l’accalmie ne suffit pas pour isoler.")
	_steps(1.0)
	_check(choir.links == 2, "E10 : la liaison coupée nourrit encore.")
	course.force_hold = false
	course.learn("motif")
	course.learn("isole")
	_steps(4.0)
	_check(choir.links == 0 and choir._flesh.all(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier < 0.02) and choir._voices.all(func(m: MeshInstance3D) -> bool: return m.get_blend_shape_value(0) < 0.02), "E10 : il chante encore.")

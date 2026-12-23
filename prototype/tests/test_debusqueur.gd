extends SceneTree
## E12 in the built A18: covers, announced exit, a run that ends, one search,
## light as a way out, shoves, calm rules and saved outcomes.
const Mission = preload("res://scripts/main.gd")
const Store = preload("res://scripts/save_store.gd")
const Flusher = preload("res://scripts/debusqueur.gd")
const Fixture = preload("res://tests/visual_residential_preview.gd")
const SAVE := "user://qa_debusqueur.json"
const PREFS := SAVE + ".cfg"
const DECK := -35.94
const STEP := 1.0 / 60.0
var mission: Node3D
var man: CharacterBody3D
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL ", message)

func _run() -> void:
	_clean()
	var fixture := Fixture.new()
	var base: Dictionary = fixture._checkpoint()
	fixture.free()
	base.residential = {"phase": "active", "actions": [], "people": {"jeanne": "waiting", "marc": "waiting", "ines": "waiting"}, "contacted": []}
	base.completed = false
	base.floor = 18
	base.seen_floors.append_array([19, 18])
	_check(Store.save_data(base, SAVE) == OK, "The prepared checkpoint is refused.")
	mission = Mission.new()
	mission.save_path = SAVE
	mission.preferences_path = PREFS
	root.add_child(mission)
	_load()
	await physics_frame
	await physics_frame
	_check(is_instance_valid(man), "Nobody waits at the 18.")
	if is_instance_valid(man):
		await _ambush()
		await _calm()
		await _light()
		await _shoves()
		await _door()
	mission.free()
	for i in 3:
		OS.delay_msec(60)
		await process_frame
	_clean()
	print("%s debusqueur: %d checks" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)

func _load() -> void:
	mission._continue_game()
	mission.set_process(false)
	mission.set_physics_process(false)
	mission.player.set_physics_process(false)
	mission.radio.reset()
	man = mission.flusher

func _reset(cover := 0) -> void:
	man._enter(Flusher.State.WATCH)
	man._cover = cover
	man._path.clear()
	man._found = 0
	man._rounds = 0
	man._last_seen = Vector3.INF
	man.passage.set_closed(false, true)
	man._grace = 0.0
	man.stamina = 80
	man.global_position = Flusher.COVERS[cover]
	man._face(Flusher.MOUTHS[cover] - Flusher.COVERS[cover], 1.0)
	mission.health = 100.0

func _at(x: float, z: float, moving := 0.0, lamp := false) -> void:
	var player: CharacterBody3D = mission.player
	player.global_position = Vector3(x, DECK, z)
	player.velocity = Vector3(moving, 0, 0)
	player.lamp_enabled = lamp
	player.camera.look_at(man.global_position + Vector3.UP * 1.3)
	mission._find_nearest()

func _wait(seconds: float) -> void:
	# Real time would add nothing: the room is static and he moves himself.
	await physics_frame
	for i in roundi(seconds / STEP):
		mission._process_flusher(STEP)

func _until(state: int, limit: float) -> float:
	var spent := 0.0
	await physics_frame
	await physics_frame
	while man.state != state and spent < limit:
		mission._process_flusher(STEP)
		spent += STEP
	return spent

func _ambush() -> void:
	for cover in Flusher.COVERS.size():
		_check(Flusher._inside(Flusher.COVERS[cover]), "Cover %d is outside his ground." % cover)
	# Out of the passage nobody is attacked, from the A15 door to the west rooms.
	_reset()
	_at(-54, 15, 3.7)
	await _wait(1.0)
	_check(man.state == Flusher.State.WATCH, "He notices someone eighteen metres away.")
	_at(-36, 15)
	await _wait(0.2)
	_check(man.state == Flusher.State.WARN, "He lets someone walk past his corner.")
	_check(not mission.radio.current.is_empty(), "His exit is silent.")
	await _wait(0.8)
	_check(mission.health == 100.0 and man.state == Flusher.State.WARN, "He runs before the 1.2 s announcement.")
	_at(-36, 14.6)
	var closing := await _until(Flusher.State.WINDUP, 4.0)
	_check(closing < 4.0 and mission.health == 100.0, "He never reaches someone who waits.")
	await _wait(0.65)
	_check(mission.health == 100.0, "The blow is not announced.")
	await _wait(0.3)
	_check(mission.health == 86.0 and man.state == Flusher.State.RECOVER, "The blow does not cost fourteen (%s)." % mission.health)
	await _wait(3.6)
	_check(mission.health == 86.0 and man.state == Flusher.State.RECOVER, "He does not stop for breath.")
	# Gone: he searches eight seconds, goes back to cover and waits there.
	_at(4, 0)
	await _until(Flusher.State.RETURN, 10.0)
	_check(man.state == Flusher.State.RETURN, "He searches for ever.")
	await _until(Flusher.State.WATCH, 14.0)
	_check(man.state == Flusher.State.WATCH and man.distance_to(Flusher.COVERS[man._cover]) < 0.3, "He does not reach his cover again (%s)." % man.global_position)
	# The run is limited: fleeing down the passage outlasts him.
	_reset()
	_at(-41, 15)
	man._enter(Flusher.State.APPROACH)
	man.global_position = Flusher.MOUTHS[0]
	var x := -41.0
	for i in 300:
		x -= 3.7 * STEP
		_at(maxf(x, -58.0), 15, 3.7)
		mission._process_flusher(STEP)
	_check(mission.health == 100.0 and Flusher._inside(man.global_position), "Running away does not get rid of him (%s)." % man.global_position)

func _calm() -> void:
	_reset()
	mission.residential.active_action = "service_access"
	_at(-36, 15)
	await _wait(2.0)
	_check(man.state == Flusher.State.WATCH, "He interrupts work in progress.")
	mission.residential.cancel()

func _light() -> void:
	_reset()
	mission.supplies_used.erase(Flusher.EXPOSED)
	man._grace = 1e6
	for turn in 3:
		var mouth: Vector3 = Flusher.MOUTHS[man._cover]
		for i in 90:
			_at(mouth.x, mouth.z, 0.0, true)
			mission._process_flusher(STEP)
			if man.state != Flusher.State.WATCH: break
		_check(man.state == (Flusher.State.SETTLED if turn == 2 else Flusher.State.RETURN), "Light %d does not dislodge him (%s, %s, lit %.2f)." % [turn, Flusher.State.keys()[man.state], man.global_position, man._lit])
		_at(4, 0)
		await _until(Flusher.State.WATCH, 14.0)
	_check(Flusher.EXPOSED in mission.supplies_used and Flusher.EXPOSED in Store.load_data(SAVE).supplies_used, "Being found is not saved.")
	_load()
	await physics_frame
	_check(man.state == Flusher.State.SETTLED, "Reloading forgets it.")
	_at(-36, 15, 3.7)
	await _wait(3.0)
	_check(mission.health == 100.0 and man.state == Flusher.State.SETTLED, "He attacks after giving up.")

func _shoves() -> void:
	mission.supplies_used.erase(Flusher.EXPOSED)
	man.target.set_meta("used", false)
	_reset()
	var count := 0
	for i in 2400:
		_at(-35.62, man.global_position.z - 1.6)
		if man.can_push(mission.player.global_position):
			mission._interact_node(man.target)
			count += 1
		mission._process_flusher(STEP)
		if man.state == Flusher.State.SETTLED: break
	_check(count == 3 and Flusher.BEATEN in mission.supplies_used, "Three shoves do not end it (%d, %s)." % [count, mission.supplies_used])

## Shut in his face the door stops him for six seconds, or for good if you leave.
func _door() -> void:
	mission.supplies_used.erase(Flusher.BEATEN)
	man.target.set_meta("used", false)
	var door: Node3D = man.passage
	_reset()
	_at(-33.4, 15)
	man._last_seen = mission.player.global_position
	man.global_position = Vector3(-37.4, Flusher.LEVEL, 15)
	man._grace = 1e6
	await physics_frame
	mission.player.camera.look_at(door.global_position + Vector3.UP)
	mission._find_nearest()
	_check(mission.nearest == door.target, "The door is not offered.")
	man._enter(Flusher.State.APPROACH)
	mission._interact_node(door.target)
	_check(door.closed, "The door does not close.")
	var spent := 0.0
	await physics_frame
	await physics_frame
	while door.closed and spent < 14.0:
		mission._process_flusher(STEP)
		spent += STEP
	_check(spent > 6.0 and spent < 11.0, "The door holds %.1f s." % spent)
	_check(mission.health == 100.0, "He strikes through the door.")
	# Closed again, and nobody behind it: he gives up and goes home.
	_reset()
	man.global_position = Vector3(-37.4, Flusher.LEVEL, 15)
	man._last_seen = Vector3(-33.4, Flusher.LEVEL, 15)
	man._enter(Flusher.State.HOLD)
	door.set_closed(true, true)
	_at(4, 0)
	await _until(Flusher.State.WATCH, 24.0)
	_check(man.state == Flusher.State.WATCH and door.closed, "He forces it for nobody (%s)." % Flusher.State.keys()[man.state])
	# On the wrong side of it, he opens it to reach his cover.
	man._cover = 2
	man._withdraw()
	await _until(Flusher.State.WATCH, 20.0)
	_check(man.state == Flusher.State.WATCH and man.distance_to(Flusher.COVERS[2]) < 0.4, "The closed door traps him (%s)." % man.global_position)
	# Nobody is shut in the doorway.
	door.set_closed(false, true)
	_at(-35, 15)
	mission._use_passage(door.target)
	_check(not door.closed, "It closes on the rescuer.")

func _clean() -> void:
	for path in [SAVE, PREFS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

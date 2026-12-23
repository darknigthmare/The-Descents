extends SceneTree
## The first complete threat, played in the built store room: what he notices,
## how long he warns, how a blow lands, and the four ways past him.
const Mission = preload("res://scripts/main.gd")
const Store = preload("res://scripts/save_store.gd")
const Retranche = preload("res://scripts/retranche.gd")
const Fixture = preload("res://tests/visual_commerce_preview.gd")
const SAVE := "user://qa_retranche.json"
const PREFS := SAVE + ".cfg"
const DECK := -17.94
const STEP := 1.0 / 60.0
var mission: Node3D
var keeper: CharacterBody3D
var checks := 0
var failures: Array[String] = []
var says := {}

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _run() -> void:
	_clean()
	var fixture := Fixture.new()
	var base: Dictionary = fixture._checkpoint()
	fixture.free()
	base.commerce = {"phase": "active", "actions": [], "people": {"mina": "waiting", "theo": "waiting", "sofia": "waiting"}, "contacted": []}
	base.completed = false
	base.floor = 21
	base.seen_floors.append_array([22, 21])
	_check(Store.save_data(base, SAVE) == OK, "The prepared checkpoint is refused.")
	mission = Mission.new()
	mission.save_path = SAVE
	mission.preferences_path = PREFS
	root.add_child(mission)
	_load()
	await physics_frame
	await physics_frame
	await _perception()
	await _blow()
	await _limits()
	await _outcomes()
	await _barricade()
	_portrait()
	mission.free()
	for i in 3:
		OS.delay_msec(60)
		await process_frame
	_clean()
	for failure in failures:
		printerr("FAIL ", failure)
	print("%s retranche: %d checks; sight, hearing, side aisle, warning, announced blow, leash, refusals, two saved outcomes." % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)

func _load() -> void:
	mission._continue_game()
	mission.set_process(false)
	mission.set_physics_process(false)
	mission.player.set_physics_process(false)
	mission.radio.reset()
	keeper = mission.storekeeper

## Fresh actor at his post, with the observation time already spent.
func _reset() -> void:
	keeper.state = Retranche.State.WATCH
	keeper.clock = 0.0
	keeper.stamina = Retranche.STAMINA
	keeper._grace = 0.0
	# Only its own test looks at the barricade.
	keeper._disturbed = true
	keeper.passage.set_closed(false, true)
	keeper.global_position = Retranche.POST
	keeper._face(Vector3.LEFT, 1.0)
	mission.health = 100.0

func _at(x: float, z: float, moving := 0.0, lamp := false) -> void:
	var player: CharacterBody3D = mission.player
	player.global_position = Vector3(x, DECK, z)
	player.velocity = Vector3(moving, 0, 0)
	player.lamp_enabled = lamp
	player.camera.look_at(keeper.global_position + Vector3.UP * 1.3)
	mission._find_nearest()

func _wait(seconds: float, held := 0) -> void:
	for i in roundi(seconds / STEP):
		await physics_frame
		mission._process_storekeeper(STEP, held)

func _perception() -> void:
	# A reload always leaves time to look first.
	_at(-52, 0)
	await _wait(4.0)
	_check(keeper.state == Retranche.State.WATCH, "He reacts during the first five seconds after a reload.")
	await _wait(1.6)
	_check(keeper.state == Retranche.State.WARN, "He never notices someone standing in front of him.")
	_reset()
	_at(-56.5, 0)
	await _wait(1.0)
	_check(keeper.state == Retranche.State.WATCH, "He sees further than nine metres.")
	_reset()
	_at(-39, 0)
	await _wait(1.0)
	_check(keeper.state == Retranche.State.WATCH, "He sees someone standing still behind his back.")
	_at(-39.5, 0, 3.7)
	await _wait(0.2)
	_check(keeper.state == Retranche.State.WARN, "He does not hear steps six metres away.")
	# The side aisle, walked from the torn wall to the gallery door.
	_reset()
	var x := -57.4
	while x < -24.0:
		_at(x, 8.0, 3.7)
		x += 3.7 * STEP
		await _wait(STEP)
	_check(keeper.state == Retranche.State.WATCH, "The side aisle no longer gets past him unnoticed.")

func _blow() -> void:
	_reset()
	_at(-51, 0)
	await _wait(0.1)
	var before: float = mission.health
	await _wait(1.8)
	_check(keeper.state == Retranche.State.WARN and keeper.global_position.distance_to(Retranche.POST) < 0.1, "He attacks before the end of his warning.")
	await _wait(1.0)
	_check(keeper.state == Retranche.State.HOLD, "At five metres he comes forward without cause.")
	_at(-48.5, 0)
	var closing := 0.0
	while keeper.state != Retranche.State.WINDUP and closing < 4.0:
		await _wait(STEP)
		closing += STEP
	_check(keeper.state == Retranche.State.WINDUP and mission.health == before, "Coming close does not bring him, or he hits on contact.")
	await _wait(1.2)
	_check(mission.health == before, "The blow lands before 1.4 s of announcement.")
	await _wait(0.4)
	_check(mission.health == before - 10.0 and keeper.state == Retranche.State.RECOVER, "The announced blow does not cost ten points.")
	await _wait(3.0)
	_check(mission.health == before - 10.0, "Blows are chained without recovery.")
	# Stepping back during the announcement avoids it entirely.
	_reset()
	_at(-48.5, 0)
	while keeper.state != Retranche.State.WINDUP and closing < 12.0:
		await _wait(STEP)
		closing += STEP
	_at(-51.5, 0)
	await _wait(1.6)
	_check(mission.health == 100.0, "Backing away from an announced blow still hurts.")

func _limits() -> void:
	_reset()
	_at(-48.5, 0)
	await _wait(2.4)
	_check(keeper.state in [Retranche.State.APPROACH, Retranche.State.WINDUP], "He does not defend his post.")
	_at(4, 0)
	await _wait(4.5)
	_check(keeper.state == Retranche.State.RETURN or keeper.state == Retranche.State.WATCH, "He keeps after someone who left.")
	_check(Retranche.RESERVE.grow(Retranche.LEASH).has_point(Vector2(keeper.global_position.x, keeper.global_position.z)), "He left his territory.")
	# A rescuer at work, or with someone to lead, is never set upon.
	_reset()
	mission.commerce.state["actions"] = ["isolation"]
	mission.commerce.active_action = "blanket"
	_at(-49, 0)
	await _wait(3.0)
	_check(keeper.state == Retranche.State.WATCH, "He interrupts work in progress.")
	mission.commerce.cancel()
	mission.commerce.state["actions"] = []
	var visuals: Node3D = mission.commerce_visuals
	var home: Vector3 = visuals.people["mina"].global_position
	visuals.statuses["mina"] = "following"
	visuals.people["mina"].global_position = Vector3(-50.5, DECK, 1)
	await _wait(2.0)
	_check(keeper.state == Retranche.State.WATCH, "He threatens a rescuer leading someone.")
	visuals.statuses["mina"] = "waiting"
	visuals.people["mina"].global_position = home

func _outcomes() -> void:
	# Talking needs distance and a lowered lamp.
	_reset()
	_at(-51, 0, 0, true)
	await _wait(2.4)
	_check("lampe" in keeper.prompt(mission.player.global_position, true, false), "The prompt does not explain the lamp.")
	await _wait(1.0, 1)
	_check(keeper.talk == 0.0, "He listens with a lamp in his eyes.")
	_reset()
	_at(-51, 0)
	await _wait(2.4)
	_at(-51, 0)
	_check(mission.nearest == keeper.target, "He is not the current target while he faces the rescuer.")
	await _wait(1.0, 1)
	await _wait(0.2)
	_check(keeper.talk == 0.0 and keeper.state == Retranche.State.HOLD, "A broken-off sentence counts.")
	await _wait(3.2, 1)
	_check(keeper.state == Retranche.State.SETTLED and Retranche.TALKED in mission.supplies_used, "Talking calmly does not settle him.")
	_at(-49, 0, 3.7, true)
	await _wait(9.0)
	_check(keeper.state == Retranche.State.SETTLED and absf(keeper.global_position.z) > 2.0 and mission.health == 100.0, "He still stands in the way after agreeing (%s)." % keeper.global_position)
	_load()
	await physics_frame
	_check(keeper.state == Retranche.State.SETTLED and absf(keeper.global_position.z) > 2.0, "Reloading forgets the agreement.")
	# Three shoves also end it, and nobody dies.
	mission.supplies_used.erase(Retranche.TALKED)
	keeper.target.set_meta("used", false)
	_reset()
	var shoves := 0
	for i in 2400:
		_at(keeper.global_position.x - 1.8, 0)
		if keeper.can_push(mission.player.global_position):
			mission._interact_node(keeper.target)
			shoves += 1
			_check(keeper.state == Retranche.State.STAGGER, "A shove does not stop him.")
		await _wait(STEP)
		if keeper.state == Retranche.State.SETTLED:
			break
	_check(shoves == 3 and Retranche.YIELDED in mission.supplies_used and mission.health == 100.0, "Three shoves do not end the confrontation (%d)." % shoves)
	_check(Retranche.YIELDED in Store.load_data(SAVE).get("supplies_used", []), "The outcome is not saved.")

## Disturbed once, he shuts the main aisle; the axe or an agreement opens it.
func _barricade() -> void:
	for id: String in [Retranche.YIELDED, Retranche.TALKED, Retranche.BARRED, Retranche.CLEARED]:
		mission.supplies_used.erase(id)
	keeper.target.set_meta("used", false)
	_reset()
	keeper._disturbed = false
	_at(-53, 0)
	await _wait(1.0)
	_check(keeper.state == Retranche.State.WARN, "He does not notice (barricade).")
	_at(-56.5, 5)
	await _wait(16.0)
	_check(keeper.passage.closed and Retranche.BARRED in mission.supplies_used, "Once disturbed he leaves the aisle open.")
	_check(Retranche.BARRED in Store.load_data(SAVE).supplies_used, "The barricade is not saved.")
	_load()
	await physics_frame
	_check(keeper.passage.closed, "Reloading removes the barricade.")
	keeper._grace = 0.0
	await _wait(3.0)
	_at(-52, 0)
	await _wait(1.5)
	_check(keeper.state == Retranche.State.WATCH, "He sees through his own barricade.")
	_check(mission.player.test_move(Transform3D(Basis.IDENTITY, Vector3(-50, DECK, 0)), Vector3(3, 0, 0)), "The barricade can be walked through.")
	_check(not mission.player.test_move(Transform3D(Basis.IDENTITY, Vector3(-50, DECK, 8.3)), Vector3(3, 0, 0)), "The side aisle is shut too.")
	_at(-49.7, 0)
	_check(mission.nearest == keeper.passage.target, "The barricade is not offered.")
	mission.equipment.select_tool("halligan")
	mission._interact_node(keeper.passage.target)
	_check(keeper._blows == 0 and "hache" in mission._passage_prompt(keeper.passage.target), "Any tool breaks it.")
	mission.equipment.select_tool("fire_axe")
	for i in 3:
		mission._interact_node(keeper.passage.target)
	_check(not keeper.passage.closed and Retranche.CLEARED in mission.supplies_used, "Three blows do not open it.")
	await _wait(8.0)
	_load()
	await physics_frame
	_check(not keeper.passage.closed, "Reloading rebuilds the barricade.")
	# An agreement clears it as well.
	mission.supplies_used.erase(Retranche.CLEARED)
	keeper.restore(mission.supplies_used)
	_check(keeper.passage.closed, "The ledger does not close it.")
	keeper.settle(Retranche.TALKED)
	_check(not keeper.passage.closed, "He agrees and leaves it shut.")

## The photo of the 22 is picked up once, kept, and halves the talk.
func _portrait() -> void:
	var photo: Node3D
	for object: Node3D in mission.world_data.interactables:
		if is_instance_valid(object) and object.get_meta("kind") == "portrait":
			photo = object
	_check(photo != null, "The photo is not at the 22.")
	mission.clues.erase("commerce_deliveries_22")
	_check(not mission._knows_storekeeper(), "He is known without a clue.")
	mission.player.global_position = photo.global_position + Vector3(0.9, 0.06, 0)
	mission._find_nearest()
	_check(mission.nearest == photo, "The photo cannot be reached.")
	mission._interact_node(photo)
	mission._interact_node(photo)
	_check(mission.supplies_used.count(Retranche.PORTRAIT) == 1 and not photo.visible and mission._knows_storekeeper(), "The photo is not kept.")

func _clean() -> void:
	for path in [SAVE, PREFS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

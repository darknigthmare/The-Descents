extends SceneTree
## The obstacles left by the wave, driven through the real controller: swinging
## round the slabs in the shaft, crawling, and cutting a barricade with the axe.
const Mission = preload("res://scripts/main.gd")
const Store = preload("res://scripts/save_store.gd")
const Routes = preload("res://scripts/route_catalog.gd")
const Ruins = preload("res://scripts/ruins.gd")
const SAVE := "user://qa_ruins.json"
const PREFS := "user://qa_ruins.cfg"
var mission: Node3D
var player: CharacterBody3D
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _run() -> void:
	_clean()
	mission = Mission.new()
	mission.save_path = SAVE
	mission.preferences_path = PREFS
	root.add_child(mission)
	mission._start_new(271104)
	mission._finish_arrival()
	_freeze()
	player.configure_continuation(true, true, true)
	await physics_frame
	await physics_frame
	for id: String in ["R31_30", "R29_28", "R27_26"]:
		await _shaft(id)
	await _crawl()
	await _axe()
	await _aftershock()
	_release()
	mission.free()
	# The audio thread drops the wind loop a mix later; let it before quitting.
	for _i in 3:
		OS.delay_msec(60)
		await process_frame
	_clean()
	if failures.is_empty():
		print("PASS ruin progress: %d checks; three choked shafts both ways, crawl clearance, casualty refusal, one-sided axe work, restored openings, an announced fall and spaced tremors." % checks)
	else:
		for failure in failures:
			printerr("FAIL ", failure)
		print("FAIL ruin progress: %d of %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)

func _freeze() -> void:
	player = mission.player
	mission.set_process(false)
	player.set_process(false)
	player.set_physics_process(false)
	player.active = true

func _release() -> void:
	for action in ["move_back", "move_forward", "move_left", "move_right", "crouch"]:
		Input.action_release(action)

func _hold(actions: Array, steps: int) -> void:
	for action: String in actions:
		Input.action_press(action)
	for i in steps:
		player._process_rope(0.05)
	_release()

func _shaft(id: String) -> void:
	var route := Routes.for_id(id)
	player._finish_dismount()
	player.position = route.top_entry
	player.velocity = Vector3.ZERO
	await physics_frame
	_check(player.engage_rope(route.upper, id), id + " refused the harness.")
	player._process_rope(0.85)
	for down: bool in [true, false]:
		var chokes: Array = Ruins.CHOKES[id].duplicate()
		if not down:
			chokes.reverse()
		var travel := "move_back" if down else "move_forward"
		for choke: Array in chokes:
			_hold([travel], 90)
			_check(player.rope_obstructed or absf(player.velocity.y) < 0.01 and player.position.y > route.rope_bottom.y + 0.3, "%s: the slab at %.1f m never stopped a straight line." % [id, choke[0]])
			var held := player.position.y
			# Swing clear, then keep the swing while passing the slab.
			var swing := "move_left" if choke[1] > 0 else "move_right"
			_hold([swing], 40)
			_hold([swing, travel], 45)
			_check(absf(player.position.y - held) > 0.8, "%s: swinging %s did not pass the slab at %.1f m (%.2f → %.2f, sway %.2f)." % [id, swing, choke[0], held, player.position.y, player.sway])
		_hold([travel], 140)
		_hold([], 60)
		var floor_number: int = route.lower if down else route.upper
		_check(player.can_exit_rope() and player.rope.exit_floor() == floor_number, "%s: no exit at A%d (y %.2f, sway %.2f)." % [id, floor_number, player.position.y, player.sway])
	_check(player.leave_rope(route.upper), id + " could not be left at the top.")
	player._process_rope(0.85)

func _walk(actions: Array, steps: int) -> void:
	for action: String in actions:
		Input.action_press(action)
	for i in steps:
		await physics_frame
		player._process_walk(1.0 / 60.0)

func _crawl() -> void:
	var way: Dictionary = {}
	for cut: Array in Ruins.CUTS[30]:
		var found := Ruins.passage(cut)
		if found.get("kind", "") == "crawl":
			way = found
	var start := Vector3(way.at.x + 2.2, 36.06, way.at.y)
	player.position = start
	player.rotation = Vector3(0, PI / 2, 0)
	player.velocity = Vector3.ZERO
	await _walk(["move_forward"], 120)
	_check(player.position.x > way.at.x + 1.0, "A standing rescuer walked through the crawl.")
	await _walk(["move_forward", "crouch"], 75)
	_check(player.is_low() and absf(player.position.x - way.at.x) < 1.2, "Crouching did not let the rescuer under the slabs (x %.2f)." % player.position.x)
	Input.action_release("crouch")
	await _walk(["move_forward"], 20)
	_check(player.is_low(), "The rescuer stood up through the slab.")
	await _walk(["move_forward"], 150)
	_check(not player.is_low() and player.position.x < way.at.x - 1.4, "The rescuer did not come out standing (x %.2f)." % player.position.x)
	_release()
	player.position = start
	player.carrying = true
	await _walk(["move_forward", "crouch"], 150)
	_check(player.position.x > way.at.x + 1.0 and not player.is_low(), "A casualty was dragged through the crawl.")
	player.carrying = false
	_release()

func _aim(id: String, side: Vector2) -> Node3D:
	var gate: Dictionary = mission.world.ruins.gates[id]
	player.position = gate.node.global_position + Vector3(side.x, 0, side.y) * 1.4 + Vector3.UP * 0.06
	player.velocity = Vector3.ZERO
	mission.last_floor = gate.floor
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.camera.look_at(gate.node.global_position + Vector3.UP * 1.1)
	for i in 2:
		await physics_frame
	mission._find_nearest()
	return gate.node

func _cut(node: Node3D, seconds: float) -> void:
	mission._begin_equipment(node)
	for i in roundi(seconds * 10.0):
		mission._process_equipment(0.1, 1)

func _axe() -> void:
	var stairs := await _aim("ruin_30_stairs", Vector2.UP)
	_check(mission.incident.phase == "intact", "The first barricade needs the later impact.")
	_check(mission.nearest == stairs, "The barricade is not offered while aimed at.")
	mission.equipment.select_tool("halligan")
	_cut(stairs, 4.0)
	_check("ruin_30_stairs" not in mission.supplies_used, "Another tool cut the barricade.")
	mission.equipment.select_tool("fire_axe")
	_cut(stairs, 1.0)
	mission._process_equipment(0.1, 0)
	_check(mission.equipment.active_id.is_empty() and mission.world.ruins.gates["ruin_30_stairs"].body.collision_layer == 1, "Letting go of E finished the work.")
	_cut(stairs, 3.4)
	_check("ruin_30_stairs" in mission.supplies_used and mission.world.ruins.gates["ruin_30_stairs"].body.collision_layer == 0, "The axe did not open the way.")
	var back := await _aim("ruin_28_return", Vector2.UP)
	_cut(back, 3.4)
	_check("ruin_28_return" not in mission.supplies_used, "A one-sided barricade was cut from its buried face.")
	back = await _aim("ruin_28_return", Vector2.DOWN)
	_cut(back, 3.4)
	_check("ruin_28_return" in mission.supplies_used, "The open face of a one-sided barricade cannot be cut.")
	_check("ruin_28_return" in Store.load_data(SAVE).get("supplies_used", []), "The opening was not saved.")
	mission._continue_game()
	_freeze()
	var gates: Dictionary = mission.world.ruins.gates
	_check(gates["ruin_28_return"].body.collision_layer == 0 and gates["ruin_26_return"].body.collision_layer == 1, "Reloading lost or invented an opening.")
	mission._start_new(271104)
	_check(mission.world.ruins.gates["ruin_28_return"].stack.visible, "A new intervention starts with a barricade already cut.")

## Through the crawl, warning, wait for the body, fall, both faces open, reload.
func _aftershock() -> void:
	mission._finish_arrival()
	_freeze()
	var shocks: Node3D = mission.aftershocks
	var ruins: Node3D = mission.world.ruins
	var fall: Dictionary = ruins.falls["fall_28"]
	var across := Vector3(fall.across.x, 0, fall.across.y)
	var gate: Vector3 = ruins.gates["ruin_28_return"].node.global_position
	var step := func(offset: float, seconds: float) -> void:
		for i in roundi(seconds * 20.0):
			shocks.advance(0.05, fall.at + across * offset + Vector3.UP * 0.06, 28, true)
	_check(not ruins.can_reach("ruin_28_return", gate + Vector3(0, 0, -1)), "The return is open from both faces before any aftershock.")
	step.call(-2.0, 0.1)
	step.call(-0.8, 0.5)
	step.call(-2.0, 4.0)
	_check(shocks.pending.is_empty() and not ruins.has_fallen("fall_28"), "Turning back inside a crawl brought it down.")
	step.call(-0.8, 0.1)
	step.call(0.8, 0.1)
	_check(shocks.pending.is_empty(), "The crawl was announced while the rescuer was still inside.")
	step.call(1.4, 0.1)
	_check(shocks.pending == "fall_28" and fall.body.collision_layer == 0, "Coming out did not start the warning.")
	step.call(1.4, 4.0)
	_check(not ruins.has_fallen("fall_28"), "The slabs came down on the rescuer.")
	mission.health = 4.0
	step.call(2.8, 0.1)
	_check(ruins.has_fallen("fall_28") and fall.body.collision_layer == 1 and fall.plug.visible, "The announced crawl never fell.")
	_check(mission.health == 1.0, "A stray block did not hurt, or killed (%.1f)." % mission.health)
	mission.health = 100.0
	_check(ruins.can_reach("ruin_28_return", gate + Vector3(0, 0, -1)), "The fall left the buried face of the return shut.")
	_check(mission._save_checkpoint(31), "The fallen crawl blocks saving.")
	mission._continue_game()
	_freeze()
	_check(mission.world.ruins.has_fallen("fall_28") and mission.world.ruins.falls["fall_28"].body.collision_layer == 1, "Reloading rebuilt the crawl.")
	mission._start_new(271104)
	_check(not mission.world.ruins.has_fallen("fall_28"), "A new intervention starts with a crawl already down.")
	# Tremors stay out of the refuges and out of dialogues.
	mission._finish_arrival()
	_freeze()
	var heard := []
	mission.aftershocks.trembled.connect(func() -> void: heard.append(1))
	for i in 400:
		mission.aftershocks.advance(0.5, Vector3(4, 6.1, 0), 25, false)
		mission.aftershocks.advance(0.5, Vector3(4, 24.1, 0), 28, true)
	_check(heard.is_empty(), "A tremor shook a refuge or a dialogue.")
	for i in 400:
		mission.aftershocks.advance(0.5, Vector3(4, 24.1, 0), 28, false)
	_check(heard.size() in [2, 3, 4], "Tremors are not spaced: %d in 200 s." % heard.size())

func _clean() -> void:
	for path in [SAVE, PREFS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

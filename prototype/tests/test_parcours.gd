extends "res://tests/test_ruin_routes.gd"
## The mission from the roof to the refuge of the 25, played with the controls:
## walking, looking, crouching, E, tools and the rope, in real time. Nothing is
## placed by hand. With "-- <folder>" and a display, keeps a picture per moment.
const Main = preload("res://scenes/main.tscn")
const Voix = preload("res://scripts/voix.gd")
const Equipment = preload("res://scripts/equipment_director.gd")
var game: Node3D
var player: CharacterBody3D
var grid := PackedByteArray()
var _grid_of := []
var _silent := {}
var _said := {}
var _shots := 0
## Spoken lines the run must have heard at least.
var spoken := 15

func _run() -> void:
	tall.radius = 0.34
	tall.height = 1.72
	low.radius = 0.34
	low.height = 1.10
	query.collision_mask = 1
	game = Main.instantiate()
	var path := "user://qa_parcours_%d.json" % Time.get_ticks_usec()
	game.save_path = path
	game.preferences_path = path + ".cfg"
	root.add_child(game)
	for i in 4: await process_frame
	if game.boot_playing: game._skip_cinematic()
	await _begin()
	await _settle_in()
	# Drawing every frame of the run would take an hour without a graphics card.
	RenderingServer.render_loop_enabled = report.is_empty()
	var from: float = game.elapsed
	await _mission()
	RenderingServer.render_loop_enabled = true
	_check(_silent.is_empty(), "Répliques sans voix : %s" % [_silent.keys()])
	_check(_said.size() >= spoken, "Seulement %d répliques entendues." % _said.size())
	var seconds: float = game.elapsed - from
	for action in ["move_forward", "move_back", "move_left", "move_right", "crouch", "sprint"]: Input.action_release(action)
	game.queue_free()
	for i in 6:
		OS.delay_msec(40)
		await process_frame
	for file in [path, path + ".cfg"]: DirAccess.remove_absolute(file)
	for failure in failures: printerr("FAIL ", failure)
	print("%s parcours: %d checks; %d min %02d s, %d répliques." % ["PASS" if failures.is_empty() else "FAIL", checks, int(seconds) / 60, int(seconds) % 60, _said.size()])
	quit(0 if failures.is_empty() else 1)

func _begin() -> void:
	game._start_new(271104)
	for i in 3: await process_frame
	if game.arrival_playing: game._skip_cinematic()

## Takes hold of the player and the tower, which each new chapter rebuilds.
func _settle_in() -> void:
	await _ticks(30)
	player = game.player
	world = game.world
	query.exclude = [player.get_rid()]
	_grid_of = []

func _mission() -> void:
	await _play([
		_rope.bind(31), _rescue.bind(30), _stairs.bind(30), _bravo, _work.bind("equipment_boards_29"), _rope.bind(29), _work.bind("equipment_fire_28"),
		_rescue.bind(28), _stairs.bind(28), _rope.bind(27), _rescue.bind(26), _stairs.bind(26), _work.bind("equipment_cabinet_25"), _hints, _report])

## Each step needs the one before it: the first failure ends the run.
func _play(steps: Array[Callable]) -> void:
	for step in steps:
		await step.call()
		if not failures.is_empty(): return

## The reminders have worn out by now; H brings them back for a while.
func _hints() -> void:
	var hud: CanvasLayer = game.hud
	_check(not hud.keys_label.visible and hud._ask.visible and not hud.reminds("rope"), "Les rappels de touches restent à l’écran après cinq minutes.")
	await _tap("show_help")
	await _ticks(10)
	_check(hud.keys_label.visible and hud.floor_map.visible and not hud._ask.visible, "H ne rappelle pas les touches.")
	await _ticks(620)
	_check(not hud.keys_label.visible and not hud.floor_map.visible, "Les rappels demandés ne s’effacent plus.")

func _report() -> void:
	await _use(_object("refuge", 25))
	await _ticks(60)
	_check(game.completed and game.rescued.size() == 3, "Le bilan du 25 ne s’ouvre pas : %s." % [game.rescued])
	await _picture_of("bilan")

# --- moving ------------------------------------------------------------------------

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
		if not is_instance_valid(game) or not game.radio.is_busy(): continue
		var words: String = game.radio.current.message
		_said[words] = true
		if Voix.of(words) == null and not str(game.radio.current.speaker).begins_with("NOTE"): _silent[words] = true

func _press(action: String, down := true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)

func _tap(action: String) -> void:
	_press(action)
	await _ticks(3)
	_press(action, false)
	await _ticks(2)

## Turns the head as a mouse would, no faster than a hand can. Returns what is left.
func _look(at: Vector3, level := false) -> float:
	var to: Vector3 = at - player.camera.global_position
	var yaw := wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	var pitch: float = (0.0 if level else atan2(to.y, Vector2(to.x, to.z).length())) - player.head.rotation.x
	player._apply_mouse_look(Vector2(clampf(yaw * 0.16, -0.07, 0.07), clampf(pitch * 0.12, -0.05, 0.05)) / -player.sensitivity)
	return absf(yaw) + absf(pitch)

## A walkable way to within `radius` of a place, or nothing.
func _way(to: Vector3, radius: float) -> PackedVector2Array:
	var number: int = player.nearest_floor()
	var state := [number, world.ruins.revision, game.incident.phase, game.supplies_used.size(), game.rescued.size(), game.commerce.state.actions.size(), game.residential.state.actions.size()]
	if state != _grid_of:
		grid = _survey(number)
		_grid_of = state
	return _trace(_flood(grid, number, _nearest(grid, Vector2(player.position.x, player.position.z)), true, player.carrying), to, radius)

func _trace(cost: PackedInt32Array, to: Vector3, radius: float) -> PackedVector2Array:
	var goal := Vector2i(-1, -1)
	var best := 1 << 30
	var span := ceili(radius / CELL)
	for i in range(-span, span + 1):
		for j in range(-span, span + 1):
			var cell := _cell(Vector2(to.x, to.z)) + Vector2i(i, j)
			if Vector2(i, j).length() * CELL <= radius and Rect2i(0, 0, COLS, ROWS).has_point(cell) and cost[cell.y * COLS + cell.x] < best:
				var eye := Vector3(_point(cell).x, player.position.y + 1.5, _point(cell).y)
				if radius > 0.5 and not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye.lerp(Vector3(to.x, eye.y - 0.3, to.z), 0.75), 1, [player.get_rid()])).is_empty():
					continue
				best = cost[cell.y * COLS + cell.x]
				goal = cell
	var way := PackedVector2Array()
	while goal.x >= 0:
		way.append(_point(goal))
		var next := goal
		for i in [-1, 0, 1]:
			for j in [-1, 0, 1]:
				var c := goal + Vector2i(i, j)
				if Rect2i(0, 0, COLS, ROWS).has_point(c) and cost[c.y * COLS + c.x] < cost[next.y * COLS + next.x]: next = c
		if next == goal: break
		goal = next
	way.reverse()
	return way

## Walks there, cutting the barricades that stand between.
func _go(to: Vector3, radius := 1.6) -> bool:
	for attempt in 6:
		var way := _way(to, radius)
		if way.is_empty():
			if not await _clear(to): return false
			continue
		if await _follow(way): return true
	return false

func _follow(way: PackedVector2Array) -> bool:
	var at := 0
	var stuck := 0
	var before := player.position
	while at < way.size() - 1 or Vector2(player.position.x, player.position.z).distance_to(way[-1]) > 0.18:
		var here := Vector2(player.position.x, player.position.z)
		while at < way.size() - 1 and here.distance_to(way[at]) < 0.45: at += 1
		var low_here := false
		for k in range(maxi(0, at - 6), mini(way.size(), at + 6)):
			var cell := _cell(way[k])
			low_here = low_here or grid[cell.y * COLS + cell.x] == 1
		_hold("crouch", low_here)
		_look(Vector3(way[at].x, 0, way[at].y), true)
		# The feet go where the way goes, whatever the head is still turning to.
		var step: Vector2 = (way[at] - here).normalized().rotated(player.rotation.y)
		_steer(step * clampf(here.distance_to(way[at]) * 3.0, 0.25, 1.0))
		await _ticks(1)
		stuck = stuck + 1 if player.position.distance_to(before) < 0.004 else 0
		before = player.position
		if stuck > 90:
			_steer(Vector2.ZERO)
			_hold("crouch", false)
			_grid_of = []
			return false
	_steer(Vector2.ZERO)
	_hold("crouch", false)
	await _ticks(12)
	return true

func _steer(step: Vector2) -> void:
	for pair: Array in [["move_left", -step.x], ["move_right", step.x], ["move_forward", -step.y], ["move_back", step.y]]:
		if pair[1] > 0.01: Input.action_press(pair[0], pair[1])
		else: Input.action_release(pair[0])

func _hold(action: String, down: bool) -> void:
	if down: Input.action_press(action)
	elif Input.is_action_pressed(action): Input.action_release(action)

## The nearest barricade that can be cut from here.
func _clear(to: Vector3) -> bool:
	var best := ""
	var shortest := INF
	for id: String in world.ruins.gates:
		var gate: Dictionary = world.ruins.gates[id]
		if gate.floor == player.nearest_floor() and id not in game.supplies_used:
			var length: float = gate.node.global_position.distance_to(to)
			if length < shortest and not _way(_before(id), 0.8 if world.ruins.open_side(id) else 2.2).is_empty():
				best = id
				shortest = length
	return not best.is_empty() and await _work(best)

## Where the axe can work from: the open side when there is only one.
func _before(id: String) -> Vector3:
	var side: Vector2 = world.ruins.open_side(id)
	return world.ruins.gates[id].node.global_position + Vector3(side.x, 0, side.y) * 1.3

# --- acting ------------------------------------------------------------------------

func _object(kind: String, number: int) -> Node3D:
	for object: Node3D in game.world_data.interactables:
		if object.get_meta("kind") == kind and int(object.get_meta("floor")) == number: return object
	return null

func _aim(object: Node3D) -> bool:
	var kind: String = object.get_meta("kind")
	for i in 90:
		var focus: Vector3 = game._legacy_interaction_focus(object)
		if kind == "equipment": focus = object.global_position + object.get_meta("focus_offset", Vector3(0, 0.85, 0))
		elif kind.get_slice("_", 0) in ["continuation", "commerce", "residential"]: focus = object.global_position + object.get_meta("focus_offset", Vector3(0, 1.2, 0))
		var left := _look(focus)
		await _ticks(1)
		if left < 0.05 and game.nearest == object: return true
	return false

func _face(object: Node3D) -> bool:
	for radius: float in [2.0, 1.4, 0.9]:
		if await _go(object.global_position, radius) and await _aim(object): return true
	_check(false, "%s : hors d’atteinte depuis %s (visé : %s)." % [object.get_meta("id", object.name), player.position, game.nearest.get_meta("id") if game.nearest else "rien"])
	return false

func _use(object: Node3D) -> void:
	if await _face(object):
		await _tap("interact")

func _work(id: String) -> bool:
	var site: Node3D = game._worksite(id)
	if world.ruins.gates.has(id) and world.ruins.open_side(id): await _go(_before(id), 0.6)
	if not await _face(site): return false
	var tool: String = Equipment.ACTIONS[id].tool
	await _tap("tool_%d" % (Equipment.TOOLS.find(tool) + 1))
	for i in 50:
		_look(site.global_position + site.get_meta("focus_offset", Vector3(0, 0.85, 0)))
		await _ticks(1)
	await _picture_of(id + "_pret")
	_press("interact")
	var before: int = game.supplies_used.size()
	for i in 420:
		await _ticks(1)
		if i in [40, 66, 90]: await _picture_of("%s_%d" % [id, i])
		if game.supplies_used.size() > before: break
	_press("interact", false)
	await _ticks(30)
	_check(id in game.supplies_used, id + " : le travail n’aboutit pas.")
	return id in game.supplies_used

func _rescue(number: int) -> void:
	await _use(_object("survivor", number))
	_check(player.carrying, "A%d : personne au harnais." % number)
	await _ticks(30)
	_check(not player.hands.right.visible, "A%d : un outil reste en main pendant le portage." % number)
	var rig: Node3D = game.rescue_visuals.carry_rig
	var gloves: Array = game.rescue_visuals._gloves
	_check(gloves.size() == 2 and gloves.all(func(glove: Node3D) -> bool: return glove.is_visible_in_tree() and rig.is_ancestor_of(glove)), "A%d : les deux mains ne tiennent pas la sangle." % number)
	await _picture_of("portage_%d" % number)
	await _use(_object("beacon", number))
	await _ticks(60)
	await _picture_of("treuil_%d" % number)
	for i in 1200:
		if game.rescued.size() > 0 and "survivor_%d" % number in game.rescued: break
		await _ticks(1)
	_check("survivor_%d" % number in game.rescued, "A%d : la réception n’arrive pas." % number)

func _bravo() -> void:
	await _go(_object("observation", 29).global_position, 1.2)
	for i in 600:
		if game.incident.phase != "intact": break
		_look(game.world_data.get("twin_view_target", Vector3(46, 32, -6)))
		await _ticks(1)
	_check(game.incident.phase == "warning", "La baie Est ne déclenche rien.")
	for i in 1800:
		if game.incident.phase == "aftermath": break
		await _ticks(1)
		if i == 1000: await _picture_of("effondrement")
	_check(game.incident.phase == "aftermath", "Hespérie ne finit pas de tomber.")
	await _ticks(60)

func _stairs(upper: int) -> void:
	var route := Routes.for_id("S%d_%d" % [upper, upper - 1])
	if not await _go(route.top_entry, 0.4):
		_check(false, "A%d : escalier inaccessible." % upper)
		return
	for point: Vector3 in route.path_points:
		for i in 600:
			var gap := Vector2(point.x - player.position.x, point.z - player.position.z)
			if gap.length() < 0.15: break
			_look(point, true)
			_steer(gap.normalized().rotated(player.rotation.y) * clampf(gap.length() * 3.0, 0.3, 1.0))
			await _ticks(1)
			if point == route.path_points[4] and i == 10: await _picture_of("escalier_%d" % upper)
	_steer(Vector2.ZERO)
	await _ticks(20)
	_check(player.nearest_floor() == upper - 1 and player.is_at_landing(), "A%d : l’escalier s’arrête à %s." % [upper, player.position])

func _rope(upper: int) -> void:
	var line := _object("rappel", upper)
	_check(await _go(line.global_position, 0.5) and await _aim(line), "A%d : le repère bleu est hors d’atteinte." % upper)
	await _tap("interact")
	_check(player.on_rope, "A%d : la longe ne s’engage pas." % upper)
	await _ticks(60)
	var side := "move_left"
	var goal := Routes.floor_height(upper - 1)
	for i in 3000:
		if player.position.y < goal + 0.2 or not player.on_rope: break
		_hold("move_back", true)
		await _ticks(1)
		if i == 40: await _picture_of("rappel_%d" % upper)
		if player.rope_obstructed:
			# A slab: swing to one side, then the other.
			_hold("move_back", false)
			_hold(side, true)
			await _ticks(70)
			_hold("move_back", true)
			await _ticks(70)
			_hold(side, false)
			side = "move_right" if side == "move_left" else "move_left"
	_hold("move_back", false)
	for i in 300:
		await _ticks(1)
		if player.can_exit_rope(): break
	await _tap("interact")
	await _ticks(90)
	_check(not player.on_rope and player.nearest_floor() == upper - 1, "A%d : le rappel finit à %s." % [upper, player.position])

func _picture_of(moment: String) -> void:
	if report.is_empty(): return
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [report[0], _shots, moment])
	_shots += 1

extends SceneTree
## The floors below the refuge of the 15, played with the keyboard: walking,
## looking, crouching, holding E, ropes, people to lead, dangers and threats
## alive. Nobody is placed by hand. Each extension of this file plays one leg,
## from the record a player would have there.
const Chapter = preload("res://content/descente/chapitre.gd")
const Record = preload("res://content/descente/pointage.gd")
const Menace = preload("res://content/descente/menace.gd")
## Loaded, not preloaded: Godot leaves a catalogue imported twice open at exit.
var Places: GDScript = load("res://content/descente/catalogue.gd")
## First place played, then the one that ends the leg (empty: up to an ending).
var leg := ["A14", "A05"]
var ending := ""
## What to answer where the first answer is not the one wanted.
var answers := {"I04": "Isoler"}
var checks := 0
var failures: Array[String] = []
var chapter: Node3D
var player: CharacterBody3D
var mission: Node3D
var carte: RefCounted
var ticks := 0
var falls := 0
var _down := {}
var _trail := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func _run() -> void:
	var key := "qa_parcours_%d" % Time.get_ticks_usec()
	var order: Array = Places.campaign(leg[0]).keys()
	var first: int = order.find(leg[0])
	if first > 0:
		var state := Record.initial(order[0])
		state.merge({"place": leg[0], "from": order[first - 1], "visited": order.slice(0, first), "facts": Places.facts_in(leg[0]).filter(func(f: String) -> bool: return order.find(f.get_slice(".", 0)) < first)}, true)
		_check(Record.save_checkpoint(Record.path_for(key), state) == OK, "Pointage de départ refusé.")
	chapter = Chapter.new()
	chapter.embedded = true
	chapter.start_place = order[0]
	chapter.campaign_key = key
	root.add_child(chapter)
	await process_frame
	player = chapter.player
	_take_hold()
	RenderingServer.render_loop_enabled = false
	for turn in 40:
		var here: String = chapter.state.place
		var from := ticks
		if here == leg[1] or not failures.is_empty(): break
		await _place()
		_trail.append("%s %d s" % [here, (ticks - from) / 60])
		if OS.has_environment("PARCOURS"): print("> ", _trail[-1], ", ", falls)
		if chapter.mode == "report" or not failures.is_empty(): break
		_check(chapter.state.place != here, "%s : la sortie ne mène nulle part (%s)." % [here, mission.objective()])
	if not ending.is_empty(): _check(chapter.mode == "report" and chapter.state.ending == ending, "Fin attendue : %s, obtenue : « %s »." % [ending, chapter.state.ending])
	elif failures.is_empty(): _check(chapter.state.place == leg[1], "%s jamais atteint." % leg[1])
	RenderingServer.render_loop_enabled = true
	for pressed: Key in _down.keys(): _key(pressed, false)
	chapter.free()
	DirAccess.remove_absolute(Record.path_for(key))
	for i in 6:
		OS.delay_msec(50)
		await process_frame
	for failure in failures: printerr("FAIL ", failure)
	print("   ", ", ".join(_trail))
	print("%s parcours descente %s: %d checks; %d min %02d s, %d chutes." % ["PASS" if failures.is_empty() else "FAIL", leg[0], checks, ticks / 3600, ticks / 60 % 60, falls])
	quit(0 if failures.is_empty() else 1)

func _take_hold() -> void:
	mission = chapter.mission
	carte = mission.carte

# --- hands ---------------------------------------------------------------------

func _key(code: Key, down: bool) -> void:
	if _down.get(code, false) == down: return
	_down[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _type(code: Key) -> void:
	_key(code, true)
	await _tick(3)
	_key(code, false)
	await _tick(2)

func _tick(count := 1) -> void:
	for i in count:
		await physics_frame
		ticks += 1
	_take_hold()
	if mission._wounded:
		mission._wounded = false
		falls += 1

func _still() -> void:
	for code: Key in [KEY_W, KEY_SHIFT, KEY_C, KEY_S]: _key(code, false)

## Turns as a mouse would, no faster than a wrist. Returns what is left to turn.
func _face(at: Vector3) -> float:
	var to: Vector3 = at - player.camera.global_position
	var turn := wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	var lift: float = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.8, 0.8) - player.pitch
	player.look(Vector2(-clampf(turn, -0.12, 0.12), -clampf(lift, -0.06, 0.06)) / player.LOOK_SPEED)
	return absf(turn)

# --- one place -----------------------------------------------------------------

func _place() -> void:
	_take_hold()
	var id: String = mission.id
	await _tick(8)
	if chapter.mode == "brief": await _type(KEY_ENTER)
	_check(chapter.mode == "play", id + " reste sur son briefing.")
	if player.radio: await _type(KEY_R)
	for turn in 90:
		if not _here(id): return
		var mark := _wish()
		if mark.is_empty():
			var figure := _routine()
			if figure == null: break
			await _watch(figure, id)
			continue
		if OS.has_environment("PARCOURS"): print("  ", ticks / 60, " ", id, " ", mark, " ", roundi(player.health))
		var before: int = chapter.state.facts.size()
		await _do(mark, id)
		if not failures.is_empty(): return
		if _here(id) and chapter.state.facts.size() == before: _tried[id + mark] = _tried.get(id + mark, 0) + 1
	if not _here(id): return
	_check(mission.current_goal().is_empty(), "%s : reste à faire « %s », depuis %s." % [id, mission.objective(), carte.cell_at(player.position)])
	if not failures.is_empty(): return
	var way_out := _onward(id)
	_check(not way_out.is_empty(), id + " sans sortie accessible.")
	if not way_out.is_empty(): await _do(way_out, id)

func _here(id: String) -> bool:
	return chapter.state.place == id and chapter.mode != "report" and failures.is_empty()

var _tried := {}

## The nearest thing left to do, rest first when hurt.
func _wish() -> String:
	var best := ""
	var nearest := INF
	for mark: String in mission.place.points:
		var point: Dictionary = mission.place.points[mark]
		if point.kind in ["path", "exit", "rope"] or not carte.anchors.has(mark) or not mission.offered(mark) or not mission.open_to(point): continue
		if point.kind == "rest" and player.health > 65.0 and (not point.has("fact") or mission.has_fact(point.fact)): continue
		if point.kind != "rest" and (not point.has("fact") and not point.has("options") or point.has("fact") and mission.has_fact(point.fact)): continue
		if _tried.get(mission.id + mark, 0) > 4: continue
		# A last decision waits until everything else is done.
		var far: float = _distance(mark) + (1000.0 if point.has("options") and point.options.any(func(o: Dictionary) -> bool: return o.has("to") or o.get("end", false)) else 0.0) + 60.0 * _tried.get(mission.id + mark, 0)
		if far < nearest:
			nearest = far
			best = mark
	return best

## Where this place leads that has not been seen yet, following the campaign.
func _onward(id: String) -> String:
	var order: Array = Places.campaign(id).keys()
	var ahead := func(to: String) -> bool: return to in order and (to not in chapter.state.visited)
	var best := ""
	for mark: String in mission.place.points:
		var point: Dictionary = mission.place.points[mark]
		if point.kind != "exit" or not carte.anchors.has(mark) or not mission.open_to(point) or not mission.offered(mark) or _distance(mark) == INF: continue
		if ahead.call(point.to) and (best.is_empty() or order.find(point.to) > order.find(mission.place.points[best].to)): best = mark
		elif best.is_empty() and point.to in order and order.find(point.to) < order.find(id) and id.begins_with("H_") and not point.to.begins_with("H_"): best = mark
	return best

# --- moving --------------------------------------------------------------------

func _length(way: PackedVector3Array) -> float:
	return mission._length(way) if way.size() > 1 else 0.0

## Metres to a point, ropes included; INF when nothing leads there.
func _distance(mark: String) -> float:
	var total := 0.0
	var steps := _steps(mark)
	if steps.is_empty(): return INF
	var from: Vector3 = player.position
	for step: String in steps:
		total += _length(carte.path(from, carte.anchors[step]))
		if step != mark:
			total += 25.0
			from = carte.anchors[mission.place.points[step].to]
	return total

## The ropes to take, then the point itself.
func _steps(mark: String) -> Array:
	var queue := [[player.position, []]]
	var seen := {}
	while not queue.is_empty():
		var state: Array = queue.pop_front()
		if not carte.path(state[0], carte.anchors[mark]).is_empty(): return state[1] + [mark]
		for other: String in mission.place.points:
			var point: Dictionary = mission.place.points[other]
			if point.kind == "rope" and not seen.has(other) and carte.anchors.has(other) and mission.offered(other) and mission.open_to(point) and not carte.path(state[0], carte.anchors[other]).is_empty():
				seen[other] = true
				queue.append([carte.anchors[point.to], state[1] + [other]])
	return []

## The same ground as the game's, but keeping clear of what prowls on it.
func _plan(goal: Vector3) -> PackedVector3Array:
	var from: Vector3i = carte.cell_at(player.position)
	var to: Vector3i = carte.cell_at(goal)
	var way := PackedVector3Array()
	if from.z != to.z or carte.path(player.position, goal).is_empty(): return way
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, carte.size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for r in carte.size.y:
		for c in carte.size.x:
			var cell := Vector3i(c, r, from.z)
			var mark: String = carte.at(cell)
			grid.set_point_solid(Vector2i(c, r), not carte.walkable(mark))
			var cost := 3.0 if _hazard(mark) != null else 1.0
			for foe: Menace in mission.foes:
				if foe.kind != "E01" and foe.state != Menace.State.DONE: cost += 14.0 * maxf(0.0, 1.0 - foe.flat_to(carte.world(cell)) / 3.6)
			grid.set_point_weight_scale(Vector2i(c, r), cost)
	var start := Vector2i(from.x, from.y)
	if grid.is_point_solid(start): return carte.path(player.position, goal)
	for step in grid.get_id_path(start, Vector2i(to.x, to.y)): way.append(carte.world(Vector3i(step.x, step.y, from.z)))
	return way

func _reach(mark: String, id: String) -> bool:
	for turn in 12:
		var steps := _steps(mark)
		if steps.is_empty() or not _here(id): return false
		if not await _walk(steps[0], id): return false
		if steps.size() == 1: return true
		await _rope(steps[0], id)
	return false

## Walks up to a point; false when something changed on the way.
func _walk(mark: String, id: String) -> bool:
	var way := PackedVector3Array()
	var goal: Vector3 = carte.anchors[mark]
	var best := INF
	var left := 0
	var clock := 0
	var from := ticks
	var patient := ticks + 2400
	while _here(id):
		if ticks - from > 10800:
			_check(false, "%s : trois minutes sans atteindre %s, en %s, menaces %s." % [id, mark, carte.cell_at(player.position), mission.foes.map(func(foe: Menace) -> Array: return [foe.kind, foe.state, carte.cell_at(foe.position), roundf(foe.flat_to(player.position))])])
		var apart := Vector2(goal.x - player.position.x, goal.z - player.position.z).length()
		if (mission._target() == mark and apart < minf(1.5, mission.place.points[mark].get("reach", 1.9) - 0.2)) or (not mission.offered(mark) and apart < 0.8):
			_still()
			return true
		if await _defend(id, way):
			way.clear()
			left = 0
			continue
		if ticks < patient and _occupied(goal, apart):
			_still()
			await _tick()
			continue
		if way.is_empty() or clock % 30 == 0:
			way = _plan(goal)
			if way.is_empty(): return false
			if way.size() > 1: way.remove_at(0)
			best = INF
		clock += 1
		var gap := Vector2(way[0].x - player.position.x, way[0].z - player.position.z).length()
		if gap < 0.35 and way.size() > 1:
			way.remove_at(0)
			best = INF
			left = maxi(0, left - 30)
			continue
		var under: String = carte.mark_at(player.position)
		var next: String = carte.mark_at(way[0])
		if next != under and _dangerous(next):
			_still()
			_face(way[0] + Vector3.UP * 1.5)
			left = 0
			await _tick()
			continue
		_key(KEY_C, under == "_" or next == "_" or _gusty(under))
		_key(KEY_SHIFT, (_hazard(under) != null or _hunted()) and under != "-" and next != "-")
		_key(KEY_W, _face(way[0] + Vector3.UP * 1.5) < 0.5)
		await _tick()
		if gap < best - 0.04:
			best = gap
			left = maxi(0, left - 2)
		left += 1
		if left == 150: way.clear()
		if left > 420:
			_check(false, "%s : bloqué vers %s en %s, case « %s », suivante « %s », visé « %s »." % [id, mark, carte.cell_at(player.position), under, next, mission._target()])
	_still()
	return false

## Something walks its round where one wants to go: wait for it to move on.
func _occupied(goal: Vector3, apart: float) -> bool:
	return apart > 7.0 and mission.foes.any(func(foe: Menace) -> bool: return foe.stops.size() > 1 and foe.kind != "E01" and foe.state in [Menace.State.ROUND, Menace.State.RETURN] and foe.flat_to(goal) < 6.0 and foe.flat_to(player.position) > 5.0)

func _hazard(mark: String) -> Variant:
	for entry: Dictionary in mission._hazards:
		var data: Dictionary = entry.data
		if data.cells == mark and not (data.has("stop") and mission.has_fact(data.stop)) and not (data.has("starts") and not mission.has_fact(data.starts)): return entry
	return null

## Nobody steps onto a marked floor unless the calm has just begun.
func _dangerous(mark: String) -> bool:
	var entry: Variant = _hazard(mark)
	return entry != null and not entry.data.get("crouch", false) and (entry.phase != 0 or entry.clock > entry.data.get("calm", 8.0) * 0.45)

func _gusty(mark: String) -> bool:
	var entry: Variant = _hazard(mark)
	return entry != null and entry.data.get("crouch", false) and entry.phase != 0

func _hunted() -> bool:
	return mission.foes.any(func(foe: Menace) -> bool: return foe.state == Menace.State.HUNT and foe.kind not in ["E06", "E07"])

# --- threats -------------------------------------------------------------------

## What the game teaches against each of them. True when it took over the body.
## `way` is where one was going, `busy` the seconds a gesture still needs.
func _defend(id: String, way := PackedVector3Array(), busy := 0.0) -> bool:
	for foe: Menace in mission.foes:
		if foe.can_push(player.position):
			_still()
			await _type(KEY_E)
			return true
		var near: float = foe.flat_to(player.position)
		var after: bool = foe.state in [Menace.State.HUNT, Menace.State.WINDUP]
		if foe.kind == "E03" and (after or foe.state == Menace.State.RECOVER) and near < 8.0 and foe.clear_to(player.position):
			await _dazzle(foe, id)
			return true
		if not after: continue
		if foe.data.has("appease") and foe.data.appease.all(mission.has_fact) and not mission.has_fact(foe.data.fact):
			return await _appease(foe, id)
		if foe.state == Menace.State.WINDUP and near < foe.sheet.reach + 1.2:
			if busy > 0.0 and foe.clock + busy < foe.sheet.windup - 0.1: return false
			if way.size() > 4 and foe.flat_to(way[1]) > 1.3 and foe.flat_to(way[4]) > foe.sheet.reach + 1.0: return false
			await _step_back(foe, id)
			return true
		if foe.kind == "E06" and near < 8.0:
			_still()
			for i in 260:
				if foe.state != Menace.State.HUNT or foe.can_push(player.position): break
				await _tick()
			return true
	return false

## The lamp held on it while backing away, until it stops.
func _dazzle(foe: Menace, id: String) -> void:
	_still()
	if not player.lamp.visible: await _type(KEY_F)
	for i in 300:
		if not _here(id) or foe.state not in [Menace.State.HUNT, Menace.State.WINDUP, Menace.State.RECOVER] or not foe.clear_to(player.position): break
		_face(foe.global_position + Vector3.UP * 1.2)
		_key(KEY_S, foe.flat_to(player.position) < 3.0 and foe.state != Menace.State.RECOVER)
		await _tick()
	_still()

## Out of reach of a blow that has been announced.
func _step_back(foe: Menace, id: String) -> void:
	var best := player.position
	var here: Vector3i = carte.cell_at(player.position)
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var cell := here + Vector3i(dx, dy, 0)
			if not carte.walkable(carte.at(cell)) or _hazard(carte.at(cell)) != null: continue
			var at: Vector3 = carte.world(cell)
			var way: PackedVector3Array = carte.path(player.position, at)
			if way.is_empty() or _length(way) > 6.5: continue
			if foe.flat_to(at) > foe.flat_to(best) + 0.5 and foe.flat_to(way[mini(1, way.size() - 1)]) > 1.0: best = at
	var way: PackedVector3Array = carte.path(player.position, best)
	while _here(id) and foe.state == Menace.State.WINDUP:
		if not way.is_empty() and Vector2(way[0].x - player.position.x, way[0].z - player.position.z).length() < 0.35: way.remove_at(0)
		if way.is_empty(): _still()
		else:
			_key(KEY_C, carte.mark_at(way[0]) == "_" or carte.mark_at(player.position) == "_")
			_key(KEY_SHIFT, carte.mark_at(way[0]) != "-")
			_key(KEY_W, _face(way[0] + Vector3.UP * 1.5) < 0.6)
		await _tick()
	_still()

func _appease(foe: Menace, id: String) -> bool:
	_still()
	if player.lamp.visible: await _type(KEY_F)
	_key(KEY_E, true)
	for i in 400:
		if mission.has_fact(foe.data.fact) or not _here(id) or foe.flat_to(player.position) > 6.0: break
		_face(foe.global_position + Vector3.UP * 1.4)
		await _tick()
	_key(KEY_E, false)
	await _tick(2)
	return true

func _routine() -> Menace:
	for foe: Menace in mission.foes:
		if foe.kind == "E01" and foe.data.has("fact") and not mission.has_fact(foe.data.fact): return foe
		if foe.data.has("appease") and foe.data.appease.all(mission.has_fact) and not mission.has_fact(foe.data.fact) and foe.state != Menace.State.DONE: return foe
	return null

## Follows a figure at a distance, never losing sight of it.
func _watch(foe: Menace, id: String) -> void:
	var way := PackedVector3Array()
	for i in 14400:
		if not _here(id) or mission.has_fact(foe.data.fact): break
		var far: float = foe.flat_to(player.position)
		if foe.data.has("appease") and far < 5.5 and foe.clear_to(player.position):
			await _appease(foe, id)
			continue
		if far > 4.5 or not foe.clear_to(player.position):
			if i % 30 == 0 or way.is_empty():
				way = carte.path(player.position, foe.position)
				if way.size() > 1: way.remove_at(0)
			if not way.is_empty():
				_key(KEY_C, "_" in [carte.mark_at(player.position), carte.mark_at(way[0])])
				if Vector2(way[0].x - player.position.x, way[0].z - player.position.z).length() < 0.35: way.remove_at(0)
				else: _key(KEY_W, _face(way[0] + Vector3.UP * 1.5) < 0.5)
		else:
			_still()
			_face(foe.global_position + Vector3.UP * 1.4)
		await _tick()
	_still()
	if _here(id): _check(mission.has_fact(foe.data.fact), "%s : %s, suivi quatre minutes, ne révèle rien." % [id, foe.kind])

# --- gestures ------------------------------------------------------------------

func _do(mark: String, id: String) -> void:
	var point: Dictionary = mission.place.points[mark]
	if not await _reach(mark, id): return
	if point.get("time", 0.0) > 0.0:
		await _hold(mark, point, id)
		return
	await _type(KEY_E)
	match point.kind:
		"read":
			_check(chapter.mode == "recording", "%s %s ne s’ouvre pas." % [id, mark])
			await _type(KEY_ENTER)
		"choice", "call":
			_check(chapter.mode == "choice", "%s %s n’ouvre pas sa décision." % [id, mark])
			for i in 8:
				var chosen := root.gui_get_focus_owner() as Button
				if chosen != null and chosen.text.begins_with(answers.get(id, "")): break
				await _type(KEY_DOWN)
			await _type(KEY_ENTER)
		"escort": await _lead(point, id)
		"exit": await _tick(6)
		_: await _tick(6)
	if failures.is_empty() and chapter.mode != "play" and chapter.mode != "brief" and chapter.mode != "report":
		_check(false, "%s %s : l’écran « %s » reste ouvert." % [id, mark, chapter.mode])

func _hold(mark: String, point: Dictionary, id: String) -> void:
	for i in 1500:
		if not _here(id) or point.has("fact") and mission.has_fact(point.fact) or mission._target() != mark: break
		if await _defend(id, PackedVector3Array(), point.time - mission.held): break
		var kept: Menace = null
		for foe: Menace in mission.foes:
			if point.has("guard") and foe.kind == point.guard and foe.state != Menace.State.DONE and foe.flat_to(carte.anchors[mark]) < 4.5: kept = foe
		var ready: bool = kept == null and not (point.get("liaison", false) and (mission.wave() > 0.0 or mission.held == 0.0 and mission._hazards[0].clock > 9.0 - point.time - 0.5))
		if _hazard(carte.mark_at(player.position)) != null and _hazard(carte.mark_at(player.position)).phase != 0: break
		_key(KEY_E, ready)
		await _tick()
	_key(KEY_E, false)
	await _tick(2)

func _rope(mark: String, id: String) -> void:
	var point: Dictionary = mission.place.points[mark]
	var down: bool = carte.anchors[mark].y > carte.anchors[point.to].y
	await _type(KEY_E)
	_check(mission.is_traversing(), "%s %s : la ligne ne prend pas." % [id, mark])
	for i in 7200:
		if mission.rope.is_empty() or not _here(id): break
		var busy: bool = mission.rope.blocked or mission.rope.get("grip", -1) >= 0
		_key(KEY_E, busy)
		_key(KEY_S if down else KEY_W, not busy)
		await _tick()
	for code: Key in [KEY_E, KEY_S, KEY_W]: _key(code, false)
	_check(mission.rope.is_empty() and player.position.distance_to(carte.anchors[point.to]) < 0.8, "%s %s : la ligne n’arrive pas." % [id, mark])
	await _tick(4)

func _lead(point: Dictionary, id: String) -> void:
	for turn in 4:
		if mission._follow.is_empty() or not _here(id): return
		if not await _reach(point.to, id): continue
		for i in 1800:
			if mission._follow.is_empty() or not _here(id) or await _defend(id): break
			await _tick()
	_check(mission.has_fact(point.fact) or falls > 0, "%s : %s n’arrive pas au relais." % [id, point.who])

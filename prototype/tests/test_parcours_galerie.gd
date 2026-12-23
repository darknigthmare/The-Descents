extends "res://tests/test_parcours.gd"
## The same controls from the refuge of the 25 to the exhibition of the 23, with
## Léa and Idris brought up. Also holds what the lower runs share.
const Fixture = preload("res://tests/visual_commerce_preview.gd")
const Store = preload("res://scripts/save_store.gd")
const Continuation = preload("res://scripts/continuation_director.gd")

func _begin() -> void:
	spoken = 4
	var fixture := Fixture.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	saved.floor = 25
	saved.clues = ["evidence_29", "evidence_27", "evidence_26"]
	saved.seen_floors = [31, 30, 29, 28, 27, 26, 25]
	saved.continuation = Continuation.new().snapshot()
	_restore(saved)

func _restore(saved: Dictionary) -> void:
	_check(Store.save_data(saved, game.save_path) == OK, "Point de départ refusé.")
	game._continue_game()

func _mission() -> void:
	await _play([
		_next, _stairs.bind(25), _call_on.bind("continuation_duo_24"), _escort.bind(["continuation:0", "continuation:1"]),
		_stairs.bind(25), _rope.bind(24), _read.bind("continuation_model_23"), _read.bind("continuation_photo_23"), _debrief.bind("continuation_terminal_23")])

# --- chapters ----------------------------------------------------------------------

func _named(id: String) -> Node3D:
	for object: Node3D in game.world_data.interactables:
		if object.get_meta("id", "") == id: return object
	_check(false, id + " : introuvable.")
	return null

func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _type(code: Key) -> void:
	_key(code)
	await _ticks(3)
	_key(code, false)
	await _ticks(3)

func _confirm(button: Button, what: String) -> void:
	_check(button != null and button.is_visible_in_tree() and not button.disabled, what + " : bouton absent.")
	if failures.is_empty():
		button.grab_focus()
		await _type(KEY_ENTER)

func _next() -> void:
	await _confirm(game.hud.end_panel.descent_button, "Poursuite")
	await _settle_in()
	_check(not game.completed, "La suite ne s’ouvre pas après le bilan.")

func _debrief(id: String) -> void:
	await _use(_named(id))
	await _ticks(60)
	_check(game.completed and game.hud.end_panel.visible, id + " : le bilan ne s’ouvre pas.")
	await _picture_of(id)

func _read(id: String) -> void:
	await _use(_named(id))
	_check(id in game.clues, id + " : le constat n’est pas relevé.")
	await _picture_of(id)

func _act(chapter: String, id: String) -> void:
	var object := _named("%s_action_%s" % [chapter, id])
	if object == null or not await _face(object): return
	await _hold_on(chapter, id, object)

func _hold_on(chapter: String, id: String, object: Node3D) -> void:
	var director: RefCounted = game.get(chapter)
	var tool: String = director.ACTIONS[id].tool
	if not tool.is_empty(): await _tap("tool_%d" % (Equipment.TOOLS.find(tool) + 1))
	await _aim(object)
	_press("interact")
	for i in 300:
		_look(object.global_position + object.get_meta("focus_offset", Vector3(0, 1.2, 0)))
		await _ticks(1)
		if i == 60: await _picture_of(id)
		if director.has_action(id): break
	_press("interact", false)
	await _ticks(20)
	_check(director.has_action(id), id + " : le geste n’aboutit pas.")

## The man of the 22 wants the lamp down and two metres between you.
func _calm() -> void:
	var object := _named("commerce_action_resident")
	if game.player.lamp_enabled: await _tap("flashlight")
	_check(await _go(object.global_position, 2.7), "Le Retranché est hors d’atteinte.")
	if failures.is_empty(): await _hold_on("commerce", "resident", object)
	await _tap("flashlight")

func _call_on(id: String) -> void:
	await _use(_named(id))
	await _ticks(10)
	await _picture_of(id)

func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

# --- walking with people -----------------------------------------------------------

func _person(tag: String) -> Dictionary:
	var visuals: Node3D = game.get(tag.get_slice(":", 0) + "_visuals")
	var id: Variant = tag.get_slice(":", 1)
	if visuals.people is Array: id = int(id)
	var path: Array = visuals.paths[id]
	var cursor: int = visuals.path_indices[id] if visuals.people is Array else visuals.cursors[id]
	var left := 0.0
	var from: Vector3 = visuals.people[id].global_position
	for k in range(cursor, path.size()):
		left += from.distance_to(path[k])
		from = path[k]
	return {"at": visuals.people[id].global_position, "arrived": visuals.arrived[id], "left": left}

## Stays a couple of metres behind whoever is last, on the ground they walked.
## Ends when all are in, or when all stand on the floor `until`.
func _escort(tags: Array, until := 0) -> void:
	var trails := {}
	for tag: String in tags: trails[tag] = [_person(tag).at]
	var stuck := 0
	var idle := 0
	var held := 0
	var place := Vector3.INF
	var before := player.position
	for i in 18000:
		var last := ""
		var longest := -1.0
		var done := true
		for tag: String in tags:
			var person := _person(tag)
			if person.at.distance_to(trails[tag][-1]) > 0.3: trails[tag].append(person.at)
			done = done and (person.arrived or (until > 0 and absf(person.at.y - Routes.floor_height(until)) < 0.3 and absf(person.at.z) < 5.0))
			if not person.arrived and person.left > longest:
				longest = person.left
				last = tag
		if done: break
		var trail: Array = trails[last]
		while trail.size() > 1 and player.position.distance_to(trail[0]) < 0.5: trail.pop_front()
		if _flat(player.position).distance_to(_flat(trail[0])) > 2.2 and absf(player.position.y - _person(last).at.y) < 0.5:
			# Someone else is behind: round the shaft, not over it.
			_steer(Vector2.ZERO)
			if not await _go(_person(last).at, 1.5):
				_check(false, "%s : impossible à rejoindre depuis %s." % [last, player.position])
				return
			trails[last] = [_person(last).at]
			continue
		var gap: Vector3 = trail[0] - player.position
		gap.y = 0.0
		_look(trail[mini(4, trail.size() - 1)], true)
		var wait: bool = player.position.distance_to(_person(last).at) < 1.8
		_steer(Vector2.ZERO if wait else Vector2(gap.x, gap.z).normalized().rotated(player.rotation.y) * clampf(gap.length() * 2.0, 0.3, 0.75))
		await _ticks(1)
		if i % 900 == 200: await _picture_of("escorte_%s" % last.get_slice(":", 1))
		stuck = 0 if wait or player.position.distance_to(before) > 0.004 else stuck + 1
		idle = idle + 1 if trail.size() == 1 and wait and player.position.distance_to(before) < 0.004 else 0
		before = player.position
		if stuck > 60:
			_steer(Vector2.ZERO)
			await _go(_person(last).at, 1.5)
			trails[last] = [_person(last).at]
			stuck = 0
		held = held + 1 if _person(last).at.distance_to(place) < 0.004 and wait else 0
		place = _person(last).at
		if held > 120:
			# A closed barricade: the game says so, and the axe opens it.
			_steer(Vector2.ZERO)
			for id: String in world.ruins.gates:
				if id not in game.supplies_used and place.distance_to(world.ruins.gates[id].node.global_position) < 2.2:
					_check("hache" in game.hud.notify_label.text, "Rien n’explique pourquoi %s s’arrête : « %s »." % [last, game.hud.notify_label.text])
					if not await _work(id): return
					await _go(_person(last).at, 1.5)
					trails[last] = [_person(last).at]
					break
			held = 0
		if idle > 600:
			_check(false, "%s ne bouge plus à %s (joueur à %s)." % [last, _person(last).at, player.position])
			break
	_steer(Vector2.ZERO)
	if until > 0:
		for i in 1200:
			if player.nearest_floor() == until and player.is_at_landing() and absf(player.position.z) < 5.1: break
			var trail: Array = trails[tags[0]]
			while trail.size() > 1 and player.position.distance_to(trail[0]) < 0.5: trail.pop_front()
			var gap: Vector3 = trail[0] - player.position
			_look(trail[0], true)
			_steer(Vector2(gap.x, gap.z).normalized().rotated(player.rotation.y) * 0.7)
			await _ticks(1)
		_steer(Vector2.ZERO)
	await _ticks(60)
	for tag: String in tags:
		_check(until > 0 or _person(tag).arrived, "%s n’arrive pas : %s, joueur à %s." % [tag, _person(tag), player.position])

extends SceneTree
## Every place below the 15 walked with the real body and a held key: from the
## way in to each point of the drawing, through the built walls and furniture.
const Rooms = preload("res://content/descente/architecture.gd")
const Course = preload("res://content/descente/parcours.gd")
const Player = preload("res://content/descente/joueur.gd")
const Record = preload("res://content/descente/pointage.gd")
const DT := 1.0 / 60.0
var Places: GDScript = load("res://content/descente/catalogue.gd")
var checks := 0
var failures: Array[String] = []
var metres := 0.0
var rooms: Node3D
var player: CharacterBody3D

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL ", message)

func _run() -> void:
	for id: String in Places.places():
		await _place(id)
	_hold(KEY_W, false)
	for i in 6:
		OS.delay_msec(50)
		await process_frame
	print("PASS descente marche: %d checks, %d m à pied" % [checks, metres] if failures.is_empty() else "%d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _hold(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

## Everything opened: what stays shut is checked by the solver of the drawings.
func _place(id: String) -> void:
	var state := Record.initial()
	state.place = id
	state.facts = Places.all_facts().keys()
	var place: Dictionary = Places.get_place(id)
	var known: Array = state.facts.filter(func(f: String) -> bool: return f.begins_with(id + ".")).map(func(f: String) -> String: return f.get_slice(".", 1)) + state.facts
	rooms = Rooms.new(id, place, known)
	root.add_child(rooms)
	player = Player.new()
	root.add_child(player)
	var course := Course.new()
	course.setup(id, state, rooms, 1)
	root.add_child(course)
	course.start(player)
	for foe: Node3D in course.foes: foe.collision_layer = 0
	await physics_frame
	await physics_frame
	_hold(KEY_W, true)
	for layer in rooms.carte.layers.size():
		var marks: Array = rooms.carte.anchors.keys().filter(func(m: String) -> bool: return rooms.carte.cell_at(rooms.carte.anchors[m]).z == layer)
		if marks.is_empty(): continue
		var here: String = "S" if "S" in marks else marks[0]
		for mark: String in marks:
			# From the way in to the point, then back: both directions count.
			if mark == here: continue
			var way: PackedVector3Array = rooms.carte.path(rooms.carte.anchors[here], rooms.carte.anchors[mark])
			if way.is_empty(): continue
			_set_at(rooms.carte.anchors[here])
			var stopped := _follow(way)
			_check(stopped == Vector3.INF, "%s : de %s à %s, arrêté en %s (case %s)" % [id, here, mark, stopped, rooms.carte.cell_at(stopped) if stopped.is_finite() else ""])
			if stopped == Vector3.INF:
				way.reverse()
				stopped = _follow(way)
				_check(stopped == Vector3.INF, "%s : retour de %s à %s, arrêté en %s (case %s)" % [id, mark, here, stopped, rooms.carte.cell_at(stopped) if stopped.is_finite() else ""])
	for node: Node in [course, player, rooms]: node.free()

func _set_at(at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.07
	player.velocity = Vector3.ZERO

## Where the body stays blocked for a second and a half, or INF once arrived.
func _follow(way: PackedVector3Array) -> Vector3:
	for point in way:
		var left := 1.5
		var best := INF
		while true:
			var gap := Vector2(point.x - player.position.x, point.z - player.position.z)
			if gap.length() < 0.42: break
			player.rotation.y = atan2(-gap.x, -gap.y)
			player.force_low = rooms.carte.mark_at(player.position) == "_" or rooms.carte.mark_at(point) == "_"
			var before := player.position
			player.walk(DT)
			metres += Vector2(player.position.x - before.x, player.position.z - before.z).length()
			if gap.length() < best - 0.05:
				best = gap.length()
				left = 1.5
			left -= DT
			if left < 0.0 or player.position.y < rooms.lowest: return player.position
	return Vector3.INF

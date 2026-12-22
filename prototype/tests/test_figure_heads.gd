extends SceneTree
## Named faces: valid geometry, distinct people, gaze limited to the player.
const Heads = preload("res://scripts/figure_head.gd")
const Figures = preload("res://scripts/figure_mesh.gd")
const Presentation = preload("res://scripts/presentation_geometry.gd")
const Gaze = preload("res://scripts/figure_gaze.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var seen := {}
	for id: String in Heads.LOOKS:
		var parts: Dictionary = Figures.new().build(Color.GRAY, false, id)
		var head: ArrayMesh = parts.Head
		var data := head.surface_get_arrays(0)
		var sound := true
		for i in data[Mesh.ARRAY_VERTEX].size():
			sound = sound and data[Mesh.ARRAY_VERTEX][i].is_finite() and is_equal_approx(data[Mesh.ARRAY_NORMAL][i].length(), 1.0)
		_check(sound, "Géométrie invalide pour « %s »." % id)
		_check(head.get_aabb().size.y < 0.42 and head.get_aabb().size.x < 0.24, "Tête hors d’échelle pour « %s » : %s." % [id, head.get_aabb().size])
		_check(parts.Lids.surface_get_array_index_len(0) > 0, "Paupières absentes.")
		var mark := hash([data[Mesh.ARRAY_VERTEX], data[Mesh.ARRAY_COLOR]])
		_check(not seen.has(mark), "Deux personnes ont le même visage : %s." % id)
		seen[mark] = true
	_check(not Figures.new().build(Color.GRAY, true).has("Head"), "Le casque reçoit une seconde tête.")
	var world := Node3D.new()
	root.add_child(world)
	var figure: Node3D = Presentation.human(world, world, Vector3.ZERO, StandardMaterial3D.new(), false, "ana")
	var stranger: Node3D = Presentation.human(world, world, Vector3(3, 0, 0), StandardMaterial3D.new(), false)
	var head: Node3D = figure.get_node("Body/Head")
	_check(head.is_processing() and not stranger.get_node("Body/Head").is_processing(), "Une silhouette anonyme suit le joueur du regard.")
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	camera.position = Vector3(-1.2, 1.62, -1.6)
	_look(head, 60)
	_check(head.rotation.is_zero_approx(), "Un personnage regarde une caméra de cinéma.")
	camera.add_to_group(Gaze.EYE_GROUP)
	_look(head, 120)
	var facing: Vector3 = -head.global_basis.z
	_check(facing.dot((camera.position - head.global_position).normalized()) > 0.98, "Le regard ne rejoint pas Alex.")
	camera.position = Vector3(2.4, 1.62, -0.1)
	_look(head, 120)
	_check(absf(head.rotation.y) <= Gaze.TURN + 0.001 and head.rotation.y < -0.9, "Le cou dépasse sa limite ou tourne du mauvais côté.")
	for far: Vector3 in [Vector3(0, 1.62, 3), Vector3(0, 1.62, -12)]:
		camera.position = far
		_look(head, 160)
		_check(head.rotation.length() < 0.01, "La tête ne revient pas au repos.")
	var blinks := 0
	var shut := false
	for i in 444:
		head._process(1.0 / 60.0)
		if head.lids.visible and not shut:
			blinks += 1
		shut = head.lids.visible
	_check(blinks == 2, "Clignements attendus : 2, obtenus : %d." % blinks)
	world.free()
	if failures.is_empty():
		print("PASS figure heads: %d checks; thirteen distinct faces, player-only gaze, neck limits and blinks." % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL figure heads: %d failures / %d checks." % [failures.size(), checks])
		quit(1)

func _look(head: Node3D, frames: int) -> void:
	for i in frames:
		head._process(1.0 / 60.0)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

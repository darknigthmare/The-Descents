extends SceneTree
## Walk the actual blue ribbon from the drop point to the personal rope.
const Main = preload("res://scenes/main.tscn")
const Routes = preload("res://scripts/route_catalog.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _run() -> void:
	var mission := Main.instantiate()
	var path := "user://qa_helipad_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	mission.save_path = path + ".json"
	mission.preferences_path = path + ".cfg"
	mission.sound_enabled = false
	root.add_child(mission)
	mission._start_new(271104)
	mission._skip_cinematic()
	var player: CharacterBody3D = mission.player
	for step in 30:
		await physics_frame
	var deck: Node3D = mission.world.get_node("RoofCommandPost/FlightDeck")
	_check(deck.find_children("*", "CollisionObject3D", true, false).is_empty(), "Le balisage crée un obstacle sur le toit.")
	_check(not deck.find_children("*", "MultiMeshInstance3D", true, false).is_empty(), "Les repères lumineux sont absents.")
	var paint: MeshInstance3D = deck.get_node("Guidance")
	# The first surface is the blue lane. Read its paired edges at each joint
	# instead of steering with a second, independently maintained waypoint list.
	var ribbon: PackedVector3Array = paint.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var start := paint.to_global((ribbon[0] + ribbon[2]) * 0.5)
	_check(player.global_position.distance_to(start) < 0.3, "La bande bleue manque la dépose.")
	for i in range(0, ribbon.size(), 6):
		var destination := paint.to_global((ribbon[i+1] + ribbon[i+5]) * 0.5)
		var reached := false
		Input.action_press("move_forward")
		for step in 240:
			var delta := destination - player.global_position
			if Vector2(delta.x, delta.z).length() < 0.10:
				reached = true
				break
			player.rotation.y = atan2(-delta.x, -delta.z)
			await physics_frame
			if not player.is_on_floor():
				break
		Input.action_release("move_forward")
		_check(reached, "Trajet interrompu vers %s." % destination)
		if not reached:
			break
	for step in 12:
		await physics_frame
	mission._find_nearest()
	_check(is_instance_valid(mission.nearest) and mission.nearest.get_meta("route_id", "") == "R31_30",
		"L’arrivée au marquage bleu doit sélectionner la ligne personnelle.")
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = pressed
		root.push_input(event)
		await process_frame
	for step in 60:
		await physics_frame
	var rope_top: Vector3 = Routes.for_id("R31_30").rope_top
	_check(player.on_rope and player.global_position.distance_to(rope_top) < 0.05, "L’accès au rappel est obstrué.")
	mission.free()
	# The mixer lets go of the last sound a moment later.
	OS.delay_msec(150)
	await process_frame
	for suffix in [".json", ".cfg"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if failures.is_empty():
		print("PASS rooftop wayfinding: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

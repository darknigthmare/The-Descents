extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Island = preload("res://scripts/nacre_island.gd")
const Scope = preload("res://scripts/coastal_scope.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame

func _walk_to(player: CharacterBody3D, destination: Vector2) -> bool:
	Input.action_press("move_forward")
	var remaining := Vector2.ZERO
	var supported := true
	for step in 720:
		remaining = destination - Vector2(player.position.x, player.position.z)
		if remaining.length() < 0.08:
			break
		player.rotation.y = atan2(-remaining.x, -remaining.y)
		await physics_frame
		supported = supported and player.is_on_floor()
	Input.action_release("move_forward")
	return remaining.length() < 0.08 and supported

func _run() -> void:
	var mission := Main.instantiate()
	var save_file := "user://qa_ferry_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	mission.save_path = save_file
	mission.preferences_path = save_file + ".cfg"
	root.add_child(mission)
	mission._start_new(271104)
	await physics_frame
	await _press(KEY_E)
	for step in 40:
		await physics_frame

	var player: CharacterBody3D = mission.player
	var camera: Camera3D = player.camera
	# From Alpha's real drop point, pass to the west of the command console,
	# turn south of the equipment cases and cross the roof to the ramp.
	var spawn: Vector3 = mission.world_data.roof_spawn
	_check(Vector2(player.position.x, player.position.z).distance_to(Vector2(spawn.x, spawn.z)) < 0.1,
		"Le trajet commence au point de dépose d’Alpha dans la campagne.")
	for waypoint: Vector2 in [Vector2(4.0, 7.0), Vector2(4.0, 14.4), Vector2(-27.5, 14.4)]:
		var reached := await _walk_to(player, waypoint)
		_check(reached, "Le sauveteur rejoint à pied le repère du toit %s." % waypoint)
	player.rotation.y = PI
	await physics_frame
	var supported := true
	Input.action_press("move_forward")
	for step in 460:
		await physics_frame
		supported = supported and player.is_on_floor()
	Input.action_release("move_forward")
	for step in 10:
		await physics_frame
	_check(supported, "Le sauveteur gravit la rampe en gardant un appui, sans saut.")
	_check(absf(player.position.y - 43.5) < 0.04 and absf(player.position.z - 32.20) < 0.13,
		"La rambarde arrête le sauveteur sur le belvédère, au-dessus de la corniche.")

	var target: Vector3 = Island.landmarks().gare_maritime
	var direction := (target - camera.global_position).normalized()
	var pitch := asin(direction.y)
	_check(absf(pitch) < player.MAX_DOWNWARD_PITCH, "Le feu de quai est dans le débattement normal du regard.")
	player.rotation.y = atan2(-direction.x, -direction.z)
	player.head.rotation.x = pitch
	await _press(KEY_B)
	for step in 5:
		await physics_frame
	var scope: Control = mission.coastal_scope
	_check(scope.active and scope.landmark_id == &"gare_maritime", "B identifie le feu à travers la véritable scène depuis le poste.")
	_check(absf(scope.range_metres - camera.global_position.distance_to(target)) < 0.12,
		"Le télémètre mesure la distance jusqu’au feu depuis l’œil du joueur.")
	_check(absf(scope.azimuth_degrees - 182.2) < 0.3, "Le poste observe le quai au sud de la tour.")
	_check(Scope.NAMES.get("gare_maritime", "") == "Gare maritime", "Le repère possède un libellé dans les jumelles.")
	var basin: Vector3 = Island.landmarks().marina
	_check(rad_to_deg(direction.angle_to((basin - camera.global_position).normalized())) > Scope.MAX_ANGLE * 2.0,
		"Les champs d’identification du bassin et de la gare sont distincts depuis le poste.")

	# Walking back down the ramp leaves the observation deck with no jump,
	# descent interaction, or change of mission floor.
	player.rotation.y = PI
	player.head.rotation.x = 0.0
	Input.action_press("move_back")
	for step in 350:
		await physics_frame
	Input.action_release("move_back")
	for step in 5:
		await physics_frame
	_check(not scope.active, "Quitter le belvédère par la rampe range les jumelles.")
	_check(is_same(player, mission.player) and player.nearest_floor() == 31 and player.is_at_landing() and player.position.z < 16,
		"Le même sauveteur retrouve le toit et ses interactions à pied.")
	mission.free()
	for path in [save_file, save_file + ".cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await process_frame
	var mix_ms := ceili(1000.0 * (AudioServer.get_output_latency() + AudioServer.get_time_to_next_mix()))
	OS.delay_msec(maxi(100, 2 * mix_ms))
	await process_frame
	print(("PASS" if failures.is_empty() else "FAIL") + " ferry lookout: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

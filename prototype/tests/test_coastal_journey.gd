extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Island = preload("res://scripts/nacre_island.gd")
const Weather = preload("res://scripts/maritime_atmosphere.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		push_error(what)

func _press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame

func _run() -> void:
	var mission := Main.instantiate()
	var checkpoint := "user://qa_coast_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	mission.save_path = checkpoint
	mission.preferences_path = checkpoint+".cfg"
	root.add_child(mission)
	mission._start_new(271104)
	await physics_frame
	_check(mission.arrival_playing,"Une nouvelle intervention présente le survol de l’île.")
	await _press(KEY_B)
	_check(not mission.coastal_scope.active,"Les jumelles restent rangées dans l’hélicoptère.")
	await _press(KEY_E)
	for _step in 35: await physics_frame
	_check(not mission.arrival_playing and mission.player.active,"Le déploiement rend le contrôle au joueur.")
	var cfg_fov: float = mission.player.camera.fov
	var expected_time: float = mission.world.atmosphere.snapshot().weather_time
	_check(expected_time >= 27.9 and expected_time < 32.0,"Le passage de la cinématique rejoint la fin de l’accalmie d’approche.")
	await _press(KEY_B)
	_check(mission.coastal_scope.active and mission.player.camera.fov < cfg_fov,"B sort les jumelles sur le toit et change réellement le champ de vision.")
	await _press(KEY_ESCAPE)
	_check(not mission.coastal_scope.active and not mission.paused and is_equal_approx(mission.player.camera.fov,cfg_fov),"Échap rend le champ de vision et les commandes au joueur.")
	await _press(KEY_B)
	mission._pause()
	_check(not mission.coastal_scope.active and mission.paused,"Le menu suspend le relevé.")
	mission._resume()
	var old_player: int = mission.player.get_instance_id()
	mission.player.global_position = Vector3(70,-65,50)
	for _step in 18: await physics_frame
	_check(mission.player.get_instance_id() != old_player and is_instance_valid(mission.world.atmosphere), "Une chute réelle restaure le monde et sa météo après le signal physique.")
	mission.player.global_position = Vector3(-5,36.04,5)
	mission.player.last_ground_height = 36.04
	await _press(KEY_B)
	_check(not mission.coastal_scope.active,"Les commandes de l’étage du restaurant restent prioritaires.")
	var signal_set: Node3D = mission.world.maritime_signals
	_check(signal_set.buoys.size()==2 and signal_set.segments.size()==5,"La manche à air et les deux marques de chenal sont présentes.")
	var before: Transform3D
	signal_set.sample(93.0,0.91,true)
	before = signal_set.buoys[0].transform
	signal_set.sample(96.0,0.91,true)
	_check(signal_set.buoys[0].transform.is_equal_approx(before),"Les bouées restent stables avec les mouvements réduits.")
	signal_set.sample(96.0,0.91,false)
	_check(not signal_set.buoys[0].transform.is_equal_approx(before),"Les mêmes bouées suivent la houle avec l’animation active.")
	for mark: Vector2 in signal_set.HARBOUR_MARKS:
		_check(Island.ground_height(mark)<Island.SEA_Y,"Chaque marque est amarrée dans l’eau.")
	mission.free()
	if FileAccess.file_exists(checkpoint):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint))
	if FileAccess.file_exists(checkpoint+".cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint+".cfg"))
	await process_frame
	var mix_ms := ceili(1000.0*(AudioServer.get_output_latency()+AudioServer.get_time_to_next_mix()))
	OS.delay_msec(maxi(100,2*mix_ms))
	await process_frame
	print(("PASS" if failures.is_empty() else "FAIL")+" Nacre mission: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

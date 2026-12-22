extends SceneTree
## Playable approach: free look, four readable signals, reward and handoff.
const Director = preload("res://scripts/cinematic_director.gd")
const Lookout = preload("res://scripts/arrival_lookout.gd")
const MainScene = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/save_store.gd")
const Preferences = preload("res://scripts/preferences_store.gd")
const SAVE := "user://qa_lookout.json"
const PREFS := "user://qa_lookout.cfg"
var checks := 0
var failures: Array[String] = []
var mission: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_cleanup()
	for steady: bool in [false, true]:
		_test_reach(steady)
		Preferences.save_settings({"audio":false,"flashes":false,"reduced_motion":steady,"startup_intro":false}, PREFS)
		mission = MainScene.instantiate()
		mission.save_path = SAVE
		mission.preferences_path = PREFS
		root.add_child(mission)
		_approach()
		_check(mission.world.helicopter_origins[0].is_equal_approx(Director.ALPHA_MARK), "Le siège n’est pas attaché à la position réelle d’Alpha.")
		_test_untouched()
		_test_partial()
		await _test_complete()
		_test_replay()
		mission.free()
		await process_frame
	_cleanup()
	if failures.is_empty():
		print("PASS arrival lookout: %d checks; four reachable signals, player-only credit, pause, handoff, saved report and replay." % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL arrival lookout: %d failures / %d checks." % [failures.size(), checks])
		quit(1)

func _approach(replay := false) -> void:
	mission._start_new(271104, replay)
	mission.set_process(false)
	mission.world.set_process(false)
	mission.player.set_physics_process(false)
	mission._process(mission.Prologue.DURATION)

func _gaze(signal_data: Dictionary) -> void:
	var way: Vector3 = (signal_data.at as Vector3) - mission.menu_camera.global_position
	mission.lookout.steer(atan2(-way.x, -way.z) - mission.lookout.yaw, atan2(way.y, Vector2(way.x, way.z).length()) - mission.lookout.pitch)

## A calm player has time to turn to every signal and hold it.
func _test_reach(steady: bool) -> void:
	var director := Director.new()
	for signal_data: Dictionary in Lookout.SIGNALS:
		for seconds: float in [0.5, 3.0, 6.0, 8.5]:
			director.start("arrival")
			director.advance(seconds)
			var way: Vector3 = (signal_data.at as Vector3) - (director.camera_sample(steady)["position"] as Vector3)
			_check(way.z < -8.0 and way.length() < 130.0, "%s n’est pas visible à %.1f s." % [signal_data.id, seconds])

func _test_untouched() -> void:
	mission._process(12.0)
	_check(mission.lookout.spotted.is_empty() and not mission.lookout.steered, "Un signal a été relevé sans action du joueur.")
	mission._process(16.0)
	_check(not mission.arrival_playing and not is_instance_valid(mission.lookout) and mission.flares == 3, "L’arrivée non jouée laisse un relevé ou une récompense.")
	_check(mission.radio.history.size() == 4, "Un compte rendu vide a été transmis.")

func _test_partial() -> void:
	_approach()
	mission._process(2.0)
	_gaze(Lookout.SIGNALS[1])
	mission._process(0.3)
	_check(mission.lookout.focus == "A28" and mission.lookout.spotted.is_empty(), "Un regard trop bref suffit à relever un signal.")
	var held: float = mission.lookout.held
	mission._pause()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(400, 90)
	var yaw: float = mission.lookout.yaw
	mission._input(motion)
	mission._process(5.0)
	_check(mission.lookout.held == held and mission.lookout.yaw == yaw, "La pause laisse tourner la tête ou avancer le relevé.")
	mission._resume()
	mission.world.set_process(false)
	mission._process(0.35)
	_check(mission.lookout.spotted == ["A28"], "Le signal fixé n’est pas relevé.")
	mission._input(motion)
	_check(mission.lookout.yaw < yaw, "La souris ne tourne pas la tête vers la droite.")
	mission.lookout.steer(0.0, 40.0)
	_check(mission.lookout.pitch <= 1.2, "Le regard dépasse la visière.")
	mission._process(22.0)
	mission.lookout.steer(1.1, -4.0)
	mission.lookout.steer(0.0, 1.0)
	var final_yaw: float = mission.lookout.yaw
	var final_pitch: float = mission.lookout.pitch
	mission._process(6.0)
	_check(not mission.arrival_playing and is_equal_approx(wrapf(mission.player.rotation.y - final_yaw, -PI, PI), 0.0) and is_equal_approx(mission.player.head.rotation.x, final_pitch), "Le contrôle ne revient pas dans la direction regardée.")
	_check(mission.flares == 3 and mission.radio.history.size() == 5 and "A28" in str(mission.radio.history[-1].message), "Le compte rendu partiel est absent ou récompensé.")

func _test_complete() -> void:
	_approach()
	for signal_data: Dictionary in Lookout.SIGNALS:
		mission._process(1.1)
		_gaze(signal_data)
		mission._process(0.35)
		_gaze(signal_data)
		mission._process(0.35)
	_check(mission.arrival_time < Lookout.WINDOW and mission.lookout.spotted.size() == 4, "Les quatre signaux ne tiennent pas dans le passage : %s." % str(mission.lookout.spotted))
	mission._finish_arrival()
	_check(mission.flares == 4 and mission.elapsed == 0.0 and mission.world.helicopters[0].get_node("PilotRight").visible, "Le relevé complet ne donne pas sa fusée ou modifie la mission.")
	mission.player.set_physics_process(true)
	for i in 40:
		await physics_frame
	mission._process(0.05)
	var saved: Dictionary = Store.load_data(SAVE)
	_check(int(saved.get("flares", 0)) == 4 and "Relevé complet" in str(saved.get("transmissions")), "Le relevé complet n’est pas conservé au point sûr.")

func _test_replay() -> void:
	var bytes := FileAccess.get_file_as_string(SAVE)
	mission._return_to_menu()
	_approach(true)
	mission._process(2.0)
	_gaze(Lookout.SIGNALS[0])
	mission._process(0.7)
	mission._finish_arrival()
	_check(not mission.started and FileAccess.get_file_as_string(SAVE) == bytes, "Revoir l’introduction a modifié la sauvegarde.")

func _cleanup() -> void:
	for path: String in [SAVE, PREFS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

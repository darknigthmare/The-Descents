extends SceneTree

const Main = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/save_store.gd")
const Prefs = preload("res://scripts/preferences_store.gd")
const Story = preload("res://scripts/nacre_prologue_director.gd")
const SAVE := "user://qa_nacre5_opening.json"
const PREF := "user://qa_nacre5_opening.cfg"
var mission
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(valid: bool, message: String) -> void:
	count += 1
	if not valid:
		failures.append(message)

func _clean() -> void:
	for file in [SAVE, PREF, PREF + ".tmp", SAVE + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func _run() -> void:
	_clean()
	Prefs.save_settings({"audio": false, "startup_intro": false, "reduced_motion": false}, PREF)
	mission = Main.instantiate()
	mission.save_path = SAVE
	mission.preferences_path = PREF
	root.add_child(mission)
	mission.set_process(false)
	mission.world.set_process(false)
	_check(mission.world.prologue_coast.phase == &"sunny", "The empty menu must show the island before the disaster.")
	mission.hud.menu.prologue_requested.emit()
	var last := 0.0
	var previous_progress := 0.0
	for row: Array in [[4.5,"briefing",&"typhoon"], [10.5,"alert",&"typhoon"], [19.0,"approach_wave",&"wave"], [26.0,"impact",&"wave"], [33.0,"gear",&"aftermath"], [39.5,"boarding",&"aftermath"], [52.0,"cabin",&"aftermath"], [63.0,"pullback",&"aftermath"]]:
		mission._process(row[0] - last)
		last = row[0]
		_check(Story.sample(mission.prologue_time).shot == row[1] and mission.world.prologue_coast.phase == row[2], "Wrong coast or shot for " + str(row[1]))
		_check(mission.elapsed == 0.0 and mission.replaying_deployment and not mission.player.active and not FileAccess.file_exists(SAVE), "Preview changed game state at " + str(row[1]))
		_check(mission.hud.cinematic.progress.value > previous_progress, "Opening progress did not advance.")
		previous_progress = mission.hud.cinematic.progress.value
		if row[1] == "cabin":
			var pose: Transform3D = mission.menu_camera.global_transform
			mission._pause()
			mission._process(100.0)
			_check(mission.prologue_time == last and mission.menu_camera.global_transform == pose and not mission.hud.cinematic.visible, "Pause did not freeze the airborne camera.")
			mission._resume()
			_check(mission.hud.cinematic.visible and not mission.player.active, "Resume lost the cabin.")
	mission._process(69.0 - last)
	_check(not is_instance_valid(mission.prologue_set) and mission.arrival_playing and mission.hud.cinematic.progress.value > previous_progress, "The rooftop handoff interrupted playback progress.")
	mission._process(29.0)
	_check(not mission.started and mission.hud.menu.visible and mission.world.prologue_coast.phase == &"sunny" and not FileAccess.file_exists(SAVE), "Full replay from the first menu changed progress.")
	mission._start_new(60012)
	mission._process(17.5)
	mission._return_to_menu()
	_check(not FileAccess.file_exists(SAVE) and mission.world.prologue_coast.phase == &"sunny", "Abandoning the deployment wrote past the disaster.")
	mission._start_new(60012)
	mission._skip_cinematic()
	var bytes := FileAccess.get_file_as_bytes(SAVE)
	_check(Store.load_data(SAVE).get("seed") == 60012 and mission.world.prologue_coast.phase == &"aftermath" and mission.player.active, "An early skip lost the post-disaster rooftop.")
	mission._return_to_menu()
	mission.hud.menu.prologue_requested.emit()
	mission._process(71.0)
	mission._skip_cinematic()
	_check(mission.hud.menu.visible and FileAccess.get_file_as_bytes(SAVE) == bytes and mission.world.prologue_coast.phase == &"aftermath", "Replay from a checkpoint changed the saved campaign or menu coastline.")
	mission.hud.continue_button.pressed.emit()
	_check(mission.player.active and not mission.arrival_playing and mission.current_seed == 60012, "Continue replayed the prologue.")
	mission.free()
	await process_frame
	# Fixed-FPS tests can outrun the real audio mix thread during shutdown.
	var mix_ms := ceili(1000.0 * (AudioServer.get_output_latency() + AudioServer.get_time_to_next_mix()))
	OS.delay_msec(maxi(160, 3 * mix_ms))
	await process_frame
	_clean()
	for failure in failures:
		push_error(failure)
	print(("PASS" if failures.is_empty() else "FAIL") + " prologue integration: %d checks." % count)
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Exercise the actual menu signals and count heavyweight worlds for each transition.

const MainScene = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world_builder.gd")
const Store = preload("res://scripts/save_store.gd")
const Preferences = preload("res://scripts/preferences_store.gd")
const Weather = preload("res://scripts/maritime_atmosphere.gd")
const Director = preload("res://scripts/cinematic_director.gd")

var worlds := 0
var checks := 0
var failures: Array[String] = []
var mission: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _world_added(node: Node) -> void:
	if node.get_script() == World:
		worlds += 1

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _press(panel: Control, label: String) -> void:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == label:
			button.pressed.emit()
			return
	_check(false, "Missing real menu button: " + label)

func _deploy() -> void:
	mission.hud.start_button.pressed.emit()
	_press(mission.hud.menu.new_panel, "DÉPLOYER ALPHA")

func _survivor(key: String) -> Node3D:
	for target: Node3D in mission.world_data.interactables:
		if mission._key(target) == key:
			return target
	return null

func _run() -> void:
	var path := "user://qa_preview_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var prefs := path + ".cfg"
	var options := Preferences.normalize({"audio": false, "reduced_motion": false, "flashes": true, "field_of_view": 86.0, "startup_intro": false})
	_check(Preferences.save_settings(options, prefs) == OK, "Write isolated comfort preferences.")
	var original_options := FileAccess.get_file_as_bytes(prefs)
	node_added.connect(_world_added)
	mission = MainScene.instantiate()
	mission.save_path = path
	mission.preferences_path = prefs
	root.add_child(mission)
	_check(worlds == 1 and mission.hud.menu.visible and mission.menu_camera.current, "Opening from the main scene constructs one preview and selects its camera.")
	var first_world: int = mission.world.get_instance_id()
	var first_player: int = mission.player.get_instance_id()
	var initial_rng: int = mission.world.rng.state
	var first_equipment: int = mission.equipment_visuals.get_instance_id()
	var initial_windsock: Transform3D = mission.world.maritime_signals.windsock.transform
	var initial_buoy: Transform3D = mission.world.maritime_signals.buoys[0].transform
	var roof: Vector3 = mission.world_data.roof_spawn
	var initial_weather: Dictionary = Weather.presentation_sample(0, false)
	mission.world._process(96.0)
	_check(mission.world.atmosphere.snapshot().weather_label == "Grain sur la côte", "A long wait in the preview reaches the real weather front.")
	_press(mission.hud.menu, "REVOIR L’INTRODUCTION")
	_check(worlds == 1 and mission.boot_playing and mission.hud.cinematic.visible and mission.world.atmosphere.snapshot() == initial_weather, "Starting the studio sequence reuses and rewinds the blank scene.")
	mission.world._process(15.0)
	mission._process(15.0)
	_check(worlds == 1 and not mission.boot_playing and mission.hud.menu.visible and mission.world.atmosphere.snapshot() == initial_weather, "Natural intro completion returns the same blank world to menu weather.")
	mission.world._process(96.0)
	# A visual offset belongs to its preview; even an arbitrary prior clock
	# must not phase-shift the operational weather when deployment is confirmed.
	mission.world.atmosphere.set_mission_offset(67.5)
	_check(int(mission.hud.seed_input.value) == 271104 and not FileAccess.file_exists(path), "The untouched deployment UI proposes the original seed without a checkpoint.")
	_deploy()
	_check(worlds == 1 and mission.world.get_instance_id() == first_world and mission.player.get_instance_id() == first_player, "The initial same-seed confirmation retains the world and player.")
	_check(mission.equipment_visuals.get_instance_id() == first_equipment and mission.equipment.selected == "fire_axe" and mission.equipment.completed.is_empty() and mission.equipment.charges_left() == 3, "The first deployment retains its original full set of clean rescue equipment.")
	_check(mission.world.rng.state == initial_rng and mission.current_seed == 271104 and mission.player.position == roof, "Preview activity preserves the procedural seed, generator state and exact starting position.")
	_check(mission.arrival_playing and not mission.player.active and root.get_camera_3d() == mission.menu_camera and mission.player.camera.fov == 86.0, "The aerial camera has control and the real roof lens already reflects preferences.")
	_check(mission.world.elapsed == 0 and mission.world.atmosphere.snapshot() == initial_weather and mission.world.rain.position == mission.world.rain_origin, "Deployment restarts the rain and full weather sample at zero.")
	_check(mission.world.maritime_signals.windsock.transform.is_equal_approx(initial_windsock) and mission.world.maritime_signals.buoys[0].transform.is_equal_approx(initial_buoy), "Buoys and the windsock return to their original physical poses.")
	_check(is_equal_approx(mission.world.get_node("StormLight").light_energy, 0.60), "The lightning circuit returns to its opening intensity.")
	var initial_save: Dictionary = Store.load_data(path)
	_check(initial_save.get("seed") == 271104 and initial_save.get("floor") == 31 and initial_save.get("elapsed") == 0.0, "Only confirmation creates the canonical rooftop checkpoint.")
	mission.world._process(7.0)
	mission._process(7.0)
	mission.hud.cinematic.skip_button.pressed.emit()
	_check(mission.player.active and root.get_camera_3d() == mission.player.camera and is_equal_approx(mission.world.atmosphere.snapshot().weather_time, Director.ARRIVAL_DURATION), "Skipping a partly watched arrival restores the player camera at the proper landing weather phase.")

	# A banked inland checkpoint must never qualify as a blank preview.
	var saved := initial_save.duplicate(true)
	saved["floor"] = 29
	saved["health"] = 83.0
	saved["elapsed"] = 96.0
	saved["rescued"] = ["survivor_30"]
	saved["supplies_used"] = ["equipment_fire_28"]
	saved["incident_state"] = "aftermath"
	saved["seen_floors"] = [31, 30, 29]
	_check(Store.save_data(saved, path) == OK, "Prepare a valid progressed checkpoint for the same seed.")
	var saved_bytes := FileAccess.get_file_as_bytes(path)
	mission.player.teleport_to_floor(29)
	mission.hud.return_requested.emit()
	_check(worlds == 2 and mission.menu_camera.current and mission.menu_context.floor == 29 and not _survivor("survivor_30").visible, "Leaving a played world constructs a distinct saved preview with the rescued contact removed.")
	_check(FileAccess.get_file_as_bytes(path) == saved_bytes and FileAccess.get_file_as_bytes(prefs) == original_options, "The existing checkpoint and preferences survive the trip to the menu byte for byte.")
	_press(mission.hud.menu, "REVOIR L’INTRODUCTION")
	_check(worlds == 3 and mission.boot_playing and mission.equipment.completed.is_empty() and mission.incident.phase == "intact" and _survivor("survivor_30").visible, "The neutral studio sequence is free of a saved incident, rescue or spent tool.")
	mission.hud.cinematic.skip_button.pressed.emit()
	_check(worlds == 4 and mission.incident.phase == "aftermath" and FileAccess.get_file_as_bytes(path) == saved_bytes, "Leaving the studio restores the saved preview and preserves its exact bytes.")
	mission.hud.continue_button.pressed.emit()
	_check(worlds == 5 and mission.player.active and root.get_camera_3d() == mission.player.camera and mission.player.nearest_floor() == 29, "Continue opens a distinct world at the saved indoor landing.")
	_check(mission.equipment.completed == ["equipment_fire_28"] and mission.rescued == ["survivor_30"] and mission.health == 83.0 and not _survivor("survivor_30").visible, "Continue restores inventory, rescue state and vitality.")
	_check(is_equal_approx(mission.world.atmosphere.snapshot().weather_time, 96.0 + Director.ARRIVAL_DURATION) and FileAccess.get_file_as_bytes(path) == saved_bytes, "Continue restores the checkpoint weather phase without modifying saved bytes.")
	mission.hud.return_requested.emit()
	var contextual_world: int = mission.world.get_instance_id()
	_deploy()
	_check(worlds == 7 and mission.world.get_instance_id() != contextual_world and mission.incident.phase == "intact" and mission.world.atmosphere.snapshot() == initial_weather, "A new run with identical seed replaces the saved preview and clears its weather.")
	_check(mission.health == 100 and mission.equipment.completed.is_empty() and mission.equipment.charges_left() == 3 and _survivor("survivor_30").visible and mission.player.position == roof, "After playing indoors a new intervention has the full rescue team, roof position and tools.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	mission.hud.return_requested.emit()
	var fresh_preview: int = mission.world.get_instance_id()
	mission.hud.start_button.pressed.emit()
	mission.hud.seed_input.value = 50231
	_press(mission.hud.menu.new_panel, "DÉPLOYER ALPHA")
	_check(worlds == 9 and mission.world.get_instance_id() != fresh_preview and mission.current_seed == 50231 and mission.world.rng.state != initial_rng, "A different seed rebuilds a blank preview with its own procedural layout.")
	mission.world._process(Director.ARRIVAL_DURATION)
	mission._process(Director.ARRIVAL_DURATION)
	_check(mission.player.active and mission.world.atmosphere.snapshot().weather_time == Director.ARRIVAL_DURATION and FileAccess.get_file_as_bytes(prefs) == original_options, "Watching the full approach and skipping reach the same weather; options survive every restart.")
	mission.free()
	for file in [path, prefs]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await process_frame
	var mix_ms := ceili(1000.0 * (AudioServer.get_output_latency()+AudioServer.get_time_to_next_mix()))
	OS.delay_msec(maxi(100, 2 * mix_ms))
	await process_frame
	print(("PASS" if failures.is_empty() else "FAIL") + " deployment preview: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

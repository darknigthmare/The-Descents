extends SceneTree
## Run in Godot Movie Maker mode at 24 frames per second with a fresh user data folder.
const Game = preload("res://scenes/main.tscn")
const Preferences = preload("res://scripts/preferences_store.gd")

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var settings := "user://cinema_preview.cfg"
	Preferences.save_settings({"audio": false, "startup_intro": false, "reduced_motion": false, "flashes": false}, settings)
	var mission = Game.instantiate()
	mission.preferences_path = settings
	mission.save_path = "user://cinema_preview.json"
	root.add_child(mission)
	mission.hud.menu._process(1.0)
	for frame in range(72):
		await process_frame
	mission._start_new(271104)
	for frame in range(68 * 24):
		await process_frame
	print("CAPTURE_NACRE_5_COMPLETE")
	quit()

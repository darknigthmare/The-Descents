extends SceneTree
## Exercise the same keyboard and button paths as the main menu.
const Main = preload("res://scenes/main.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame

func _run() -> void:
	var game := Main.instantiate()
	var path := "user://qa_tour_%d.json" % Time.get_ticks_usec()
	game.save_path = path
	game.preferences_path = path + ".cfg"
	root.add_child(game)
	await process_frame
	var menu: Control = game.hud.menu
	var original: Node3D = game.world
	var original_3d := root.disable_3d
	_check(menu.start_button.has_focus(), "La visite ne doit pas prendre le focus initial.")
	await _key(KEY_ENTER)
	await _key(KEY_V)
	_check(menu.new_panel.visible and game.comparison == null, "Le briefing reste prioritaire.")
	await _key(KEY_ESCAPE)
	await _key(KEY_V)
	var visit: Control = game.comparison
	if not is_instance_valid(visit):
		_check(false, "V n’a pas ouvert la visite.")
		quit(1)
		return
	_check(visit.world.get_world_3d() != original.get_world_3d(), "L’aperçu doit disposer de son propre monde.")
	_check(not menu.visible and not game.started and visit.world.prologue_coast.phase == &"sunny", "La visite commence avant le tsunami.")
	_check(not visit.world.tsunami_damage.visible, "La tour doit commencer intacte.")
	_check(not visit.world.helicopters[0].visible and visit.camera.cull_mask == 1, "Les secours et les marqueurs restent masqués.")
	var first: Transform3D = visit.camera.transform
	await _key(KEY_SPACE)
	_check(visit.after and visit.world.prologue_coast.phase == &"aftermath" and visit.camera.transform == first, "Espace change uniquement l’état de la tour.")
	await _key(KEY_LEFT)
	_check(visit.index == visit.VIEWS.size() - 1 and visit.after, "Gauche boucle vers le dernier cadrage sans changer l’état.")
	await _key(KEY_RIGHT)
	_check(visit.index == 0 and visit.camera.transform == first, "Droite revient au même cadrage.")
	var visited := {}
	_check(visit._sports_view == null, "A16 reste déchargé tant que la visite ne l’atteint pas.")
	for i in visit.VIEWS.size():
		visit.select_view(i)
		var floor_id: String = visit.VIEWS[i][0]
		visited[floor_id] = true
		var active: SubViewport = visit._sports_view if floor_id == "A16" else visit.viewport
		_check(active.get_camera_3d() == visit.camera and visit._photo.texture == active.get_texture(), "La caméra et la photo montrent le même monde en " + floor_id)
		_check(visit._title.get_combined_minimum_size().x + 2 * visit._title.position.x <= visit._title.get_parent().size.x, "Le titre doit tenir dans son cartouche.")
		var pose: Transform3D = visit.camera.transform
		visit.toggle_phase()
		if floor_id == "A16":
			_check(visit._sports.get_node("CoursiveRompue").visible == visit.after and visit._sports.weather.visible == visit.after, "La brèche et le ciel d’A16 suivent la visite.")
		_check(visit.world.tsunami_damage.visible == visit.after, "Les dégâts suivent la phase affichée.")
		_check(visit.camera.transform == pose and visit.world.incident_stage == "intact", "La comparaison ne déclenche pas la réplique.")
	for floor_number in range(16, 32):
		_check(visited.has("A%d" % floor_number), "Palier absent de la visite A%d." % floor_number)
	await _key(KEY_ESCAPE)
	_check(game.comparison == null and menu.visible and menu.start_button.has_focus(), "Échap rend le focus à la commande initiale.")
	_check(root.disable_3d == original_3d and original == game.world and game.menu_camera.current, "La visite conserve le monde du menu et son affichage.")
	_check(not FileAccess.file_exists(path), "La visite ne produit aucune sauvegarde.")
	game._start_new(271104)
	game._finish_arrival()
	game._return_to_menu()
	var previous := FileAccess.get_file_as_bytes(path)
	menu.comparison_button.grab_focus()
	menu.comparison_button.pressed.emit()
	_check(previous.size() > 0 and is_instance_valid(game.comparison), "La visite fonctionne aussi depuis un point sûr.")
	game.comparison._toggle.pressed.emit()
	_check(game.comparison.after, "Le bouton alterne les deux instants.")
	game.comparison._exit()
	await process_frame
	_check(menu.comparison_button.has_focus() and menu.continue_button.visible, "Retour restaure la sélection et la reprise.")
	_check(FileAccess.get_file_as_bytes(path) == previous, "Le point sûr ne doit pas changer.")
	game.free()
	for file in [path, path + ".cfg"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await process_frame
	OS.delay_msec(180)
	await process_frame
	print(("PASS" if failures == 0 else "FAIL") + " tour comparison: %d checks." % checks)
	quit(0 if failures == 0 else 1)

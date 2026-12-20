extends SceneTree
## Run against an installed campaign, with its real main scene and save loader.
const Host = preload("res://scenes/main.tscn")
const Pointage = preload("res://content/a16/pointage.gd")
const Store = preload("res://scripts/save_store.gd")
const Residential = preload("res://scripts/residential_director.gd")
const Fixture = preload("res://tests/visual_residential_preview.gd")

var failures: Array[String] = []
var checks := 0
var save: String
var host: Node
var final_bytes: PackedByteArray
var chapter_save := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)
	return condition

func _keypress(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func _run() -> void:
	save = "user://qa_a16_campaign_%s.json" % Time.get_ticks_usec()
	var fixture := Fixture.new()
	var refuge: Dictionary = fixture._checkpoint()
	fixture.free()
	var final_checkpoint := refuge.duplicate(true)
	final_checkpoint.floor = 17
	final_checkpoint.seen_floors.append_array([19, 18, 17])
	final_checkpoint.clues.append_array(Residential.CLUES.keys())
	final_checkpoint.residential = {
		"phase": "complete", "actions": Residential.ACTIONS.keys(),
		"contacted": ["jeanne", "marc", "ines"],
		"people": {"jeanne": "received", "marc": "received", "ines": "received"}}
	host = Host.instantiate()
	host.save_path = save
	host.preferences_path = save + ".cfg"
	root.add_child(host)
	var ok := _check(Store.save_data(refuge, save) == OK, "Ancien bilan du refuge invalide.")
	if not ok: _finish(); return
	host._continue_game()
	var panel: Control = host.hud.end_panel
	var button_path := NodePath("DescendreAu16")
	var button: Button = panel.footer.get_node_or_null(button_path)
	_check(panel.is_visible_in_tree() and (not button or not button.visible) and panel.descent_button.visible, "L'ancien bilan du 20 doit garder sa poursuite vers les résidences.")
	if not _check(Store.save_data(final_checkpoint, save) == OK, "Bilan final v6 du 17 invalide."):
		_finish(); return
	final_bytes = FileAccess.get_file_as_bytes(save)
	host._return_to_menu()
	host._continue_game()
	await process_frame
	await process_frame
	panel = host.hud.end_panel
	button = panel.footer.get_node_or_null(button_path)
	if not _check(button and button.is_visible_in_tree() and panel.model.get("floor", 0) == 17, "Bouton absent du bilan du 17."):
		_finish(); return
	var old_model: Dictionary = panel.model.duplicate(true)
	var old_world: Node = host.world
	var previous_mode: int = host.process_mode
	_check(panel.return_button.get_node(panel.return_button.focus_next) == button and button.get_node(button.focus_next) == panel.completion_text, "Le parcours de focus doit inclure le bouton.")
	host._open_journal()
	button.pressed.emit()
	_check(not root.has_node("ChapitreSportsA16"), "Un signal masqué au journal ne doit pas lancer A16.")
	host._resume()
	await process_frame
	for visit in range(2):
		button.grab_focus()
		_keypress(KEY_ENTER)
		await process_frame
		var overlay := root.get_node_or_null("ChapitreSportsA16")
		if not _check(overlay != null, "La pression du bouton visible doit créer l'étage."):
			_finish(); return
		_check(not host.can_process() and not host.hud.visible, "La campagne doit être suspendue et son HUD caché.")
		var chapter: Node3D = overlay.chapter
		var view: SubViewport = overlay.view
		_check(is_equal_approx(float(chapter.architecture.weather.snapshot().weather_time),float(host.world.atmosphere.snapshot().weather_time)), "La transition du relais à A16 préserve la météo.")
		_check(chapter.architecture.exterior.to_global(Vector3(-12,-48,0)).is_equal_approx(Vector3.ZERO), "A16 reprend les mêmes coordonnées géographiques qu’Aube.")
		_check(chapter.architecture.exterior.has_node("NacreSubmergedCity/CoastalLandmarks") and chapter.architecture.exterior.has_node("HesperieTower/HesperieExterior"), "Le paysage du 16 contient la véritable île et Hespérie.")
		chapter_save = Pointage.path_for("%s|%s" % [save,host.current_seed])
		_check(chapter.checkpoint_path == chapter_save and chapter_save != save, "Le pointage doit être propre au fichier et à la graine de campagne.")
		_check(chapter.comfort == host.preferences and is_equal_approx(chapter.player.camera.fov,float(host.preferences.field_of_view)), "Le regard respecte les réglages de campagne.")
		if visit == 1:
			_check(chapter.checkpoint.get("marker","") == "camera" and chapter.checkpoint.get("film_read",false), "L’archive de la caméra doit persister à la seconde visite.")
		_check(chapter and chapter.is_node_ready() and chapter.embedded and chapter.get_parent() == view, "Le vrai chapitre doit être chargé en mode intégré.")
		_check(view.find_world_3d() != host.get_world_3d() and chapter.can_process(), "Le monde physique et le traitement du chapitre sont indépendants.")
		button.pressed.emit()
		_check(root.get_node_or_null("ChapitreSportsA162") == null and root.get_node("ChapitreSportsA16") == overlay, "Une seule instance de chapitre doit être ouverte.")
		var elapsed := float(host.elapsed)
		for i in range(3): await physics_frame
		_check(is_equal_approx(float(host.elapsed), elapsed), "L'horloge de mission doit rester figée.")
		await process_frame
		_keypress(KEY_ENTER)
		await process_frame
		_check(chapter.mode == "play", "Le bouton Entrer du véritable briefing doit recevoir la touche du viewport principal.")
		if visit == 0:
			chapter.player.position = Vector3(-6,0.07,-12)
			_keypress(KEY_E)
			await process_frame
			_check(chapter.mode == "recording", "La caméra 04 doit ouvrir son enregistrement.")
			_keypress(KEY_ESCAPE)
			await process_frame
		else:
			_check(chapter.player.position.distance_to(Vector3(-6,0.07,-12)) < 0.4, "Le retour à la caméra doit placer le joueur au pointage.")
		_keypress(KEY_M)
		await process_frame
		_check(chapter.mode == "map" and not host.paused and not host.hud.visible, "M doit ouvrir seulement le plan A16.")
		_keypress(KEY_ESCAPE)
		await process_frame
		_check(chapter.mode == "play", "Échap doit fermer le plan intégré.")
		_keypress(KEY_ESCAPE)
		await process_frame
		_check(chapter.mode == "pause", "Échap en jeu doit ouvrir la pause du chapitre.")
		var exit_button: Button
		for control in chapter.ui.content.get_children():
			if control is Button and control.text == "Retour au bilan du 17":
				exit_button = control
		if not _check(is_instance_valid(exit_button), "La pause doit proposer le vrai bouton Retour au bilan du 17."):
			_finish(); return
		exit_button.grab_focus()
		_keypress(KEY_ENTER)
		await process_frame
		await process_frame
		_check(not root.has_node("ChapitreSportsA16") and host.process_mode == previous_mode, "Retour incomplet à la campagne.")
		_check(host.world == old_world and host.hud.end_panel == panel and panel.model == old_model, "Le repli doit restaurer la même instance et les mêmes données du bilan.")
		_check(host.hud.visible and button.is_visible_in_tree() and root.gui_get_focus_owner() == button, "Le bouton de retour doit retrouver le focus.")
		_check(FileAccess.get_file_as_bytes(save) == final_bytes, "Les octets de sauvegarde ont changé.")
	_finish()

func _finish() -> void:
	if is_instance_valid(host): host.free()
	# Let the mixer release the campaign wind stream before engine shutdown.
	var mix_ms := ceili(1000.0 * (AudioServer.get_output_latency() + AudioServer.get_time_to_next_mix()))
	OS.delay_msec(maxi(160, 3 * mix_ms))
	await process_frame
	for path in [save, save + ".cfg", chapter_save]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print(("PASS" if failures.is_empty() else "FAIL") + " A16 campaign bridge: %d checks; refuge 20, actual relay 17, journal guard, two chapter visits, isolated physics, preserved checkpoint and focus." % checks)
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Refuge médical, par la vraie campagne : pont, soins, registre, choix gardé.
const Host = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/save_store.gd")
const Descent = preload("res://content/descente/chapitre.gd")
const DescentRecord = preload("res://content/descente/pointage.gd")
const Residential = preload("res://scripts/residential_director.gd")
const Fixture = preload("res://tests/visual_residential_preview.gd")
const Record15 = preload("res://content/a15/pointage.gd")
const Record16 = preload("res://content/a16/pointage.gd")
const Refuge = preload("res://content/a15/refuge.gd")
const Rooms = preload("res://content/a15/architecture.gd")
const Chapter = preload("res://content/a15/chapitre.gd")
const Storekeeper = preload("res://scripts/retranche.gd")
var checks := 0
var failures: Array[String] = []
var save := "user://qa_a15_%d.json" % Time.get_ticks_usec()
var host: Node
var overlay: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _run() -> void:
	_records()
	await _rooms()
	var fixture := Fixture.new()
	var data: Dictionary = fixture._checkpoint()
	fixture.free()
	data.floor = 17
	data.seen_floors.append_array([19, 18, 17])
	data.clues.append_array(Residential.CLUES.keys())
	data.supplies_used.append(Storekeeper.TALKED)
	data.residential = {"phase": "complete", "actions": Residential.ACTIONS.keys(), "contacted": ["jeanne", "marc", "ines"],
		"people": {"jeanne": "received", "marc": "received", "ines": "received"}}
	data.merge({"health": 40.0, "oxygen": 55.0, "stress": 61.0, "anchors": 1, "flares": 6}, true)
	_check(Store.save_data(data, save) == OK, "Campagne préparée refusée.")
	host = Host.instantiate()
	host.save_path = save
	host.preferences_path = save + ".cfg"
	root.add_child(host)
	host._continue_game()
	for i in 2: await process_frame
	var key := "%s|%s" % [save, host.current_seed]
	var button: Button = host.hud.end_panel.footer.get_node("DescendreAu16")
	button.pressed.emit()
	await process_frame
	overlay = root.get_node("ChapitreSportsA16")
	_check(not _has("Descendre au refuge médical du 15"), "Le 15 s’ouvre avant l’arrivée de Rémi.")
	overlay.chapter._action("start")
	overlay.chapter.mission.restore_checkpoint({"chapter": "A16", "version": 1, "phase": "received", "marker": "repli", "film_read": false, "passage": true})
	overlay.chapter._save_checkpoint()
	overlay.chapter._report()
	_check(_has("Descendre au refuge médical du 15"), "Le bilan du 16 ne propose pas le 15.")
	overlay.chapter._action("level_15")
	for i in 3: await physics_frame
	var chapter: Node = overlay.chapter
	_check(chapter is Chapter and overlay.view.get_child_count() == 1, "Le 16 reste chargé sous le refuge.")
	_check(chapter.mode == "brief" and "115" in chapter.ui.compass.text and "MÉDICAL" in chapter.ui.compass.text, "Le refuge s’annonce avec le mauvais étage.")
	chapter._action("start")
	_check(FileAccess.file_exists(Record15.path_for(key)), "L’entrée au refuge n’est pas enregistrée.")
	var refuge: Node3D = chapter.mission
	_at(chapter, Vector3(-1.0, 0.07, -1.7))
	await physics_frame
	_check(chapter.mission.prompt() == "Remettre vos informations", "La soignante n’est pas joignable au tri : %s" % chapter.mission.prompt())
	refuge.interact()
	_check("rien d’autre" in chapter.ui.message_label.text, "La soignante confond les gens et les phénomènes.")
	refuge.interact()
	_check("SILLAGE" in chapter.ui.message_label.text, "Elle ne reconnaît pas les documents rapportés.")
	_at(chapter, Vector3(-2.5, 0.07, 6.2))
	await physics_frame
	refuge.interact()
	var after: Dictionary = Store.load_data(save)
	_check(after.health == 100.0 and after.oxygen == 100.0 and after.stress == 8.0 and after.anchors == 4 and after.flares == 6, "Le repos n’est pas rendu à la campagne, ou retire du matériel.")
	_check(after.completed and after.floor == 17 and after.residential == data.residential, "Le repos a touché au bilan du 17.")
	_at(chapter, Vector3(-3.4, 0.07, -2.6))
	await physics_frame
	refuge.interact()
	var lines: Array[String] = refuge.register_lines()
	_check("Ana Rios" in lines[0] and "Mina" in lines[2] and "Jeanne" in lines[3] and "partagé" in lines[4], "Le registre ne suit pas les secours réels : %s" % [lines])
	refuge.campaign_record = {"supplies_used": [Storekeeper.YIELDED]}
	_check("aucun" in refuge.register_lines()[0] and "refuse" in refuge.register_lines()[4], "Le registre invente des arrivées.")
	for route: String in ["direct", "service"]:
		_at(chapter, Refuge.POINTS[route][0] + Vector3(1.2, 0.07, 0))
		await physics_frame
		refuge.interact()
		_check(refuge.snapshot().route == route, "Le choix %s n’est pas pris." % route)
	refuge.interact()
	_check(chapter.mode == "report" and "à couvert" in refuge.report(), "La sortie choisie n’ouvre pas le bilan.")
	chapter._action("level_16")
	for i in 3: await physics_frame
	var sports: Node3D = overlay.chapter.mission
	_check("transferred" in sports and sports.transferred, "Le 16 ignore le transfert.")
	overlay.chapter._action("resume_save")
	_check(not sports._props._client_model.visible and not sports._props._coach.visible and "refuge médical du 15" in sports.report(), "Rémi et Maëlle sont aux deux étages à la fois.")
	overlay.chapter._action("level_15")
	for i in 2: await physics_frame
	overlay.chapter._action("resume_save")
	_check(overlay.chapter.mission.snapshot() == {"chapter": "A15", "version": 1, "briefed": true, "rested": true, "read": true, "route": "service"}, "La reprise perd l’état du refuge.")
	overlay.chapter._action("map")
	await process_frame
	_check(overlay.chapter.mode == "map" and overlay.chapter.ui.map_view.obstacles.size() > 20, "Le plan du refuge est vide.")
	overlay.chapter._action("play")
	# The way down really opens, at the door that was chosen, and leads back.
	overlay.chapter._report()
	_check(_has("Descendre au 14"), "Le bilan du refuge ne mène pas au 14.")
	overlay.chapter._action("level_14")
	await process_frame
	var descent: Node = overlay.chapter
	_check(descent is Descent and overlay.view.get_child_count() == 1 and descent.state.place == "A14", "Le 14 ne s’ouvre pas depuis le refuge.")
	_check(descent.by_service and descent.player.position.distance_to(descent.mission.carte.anchors["V"]) < 1.0, "Le détour de service n’arrive pas à sa porte.")
	descent._action("enter")
	descent._save_checkpoint()
	descent._action("level_15")
	await process_frame
	_check(overlay.chapter is Chapter, "Le 14 ne remonte pas au refuge.")
	DirAccess.remove_absolute(DescentRecord.path_for(overlay.chapter.campaign_key))
	overlay.chapter._action("return")
	for i in 3: await process_frame
	_check(not root.has_node("ChapitreSportsA16") and host.hud.visible and button.is_visible_in_tree(), "Le retour au bilan du 17 est incomplet.")
	host.free()
	for i in 3:
		OS.delay_msec(60)
		await process_frame
	for path: String in [save, save + ".cfg", Record15.path_for(key), Record16.path_for(key)]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for failure in failures:
		printerr("FAIL ", failure)
	print("%s A15 refuge: %d checks; rooms, record, campaign bridge, care, register, saved route and no duplicated people." % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)

func _at(chapter: Node, point: Vector3) -> void:
	chapter.player.global_position = point

func _has(caption: String) -> bool:
	return overlay.chapter.ui.content.get_children().any(func(node: Node) -> bool: return node is Button and node.text == caption)

func _records() -> void:
	_check(Record15.path_for("a") != Record15.path_for("b") and Record15.path_for("a") != Record16.path_for("a"), "Des pointages partagent un fichier.")
	_check(Record15.normalize(Record15.initial()) == Record15.initial(), "L’état initial est refusé.")
	for bad: Array in [["route", "ailleurs"], ["briefed", 1], ["chapter", "A16"], ["version", 2], ["x", 1]]:
		var record := Record15.initial()
		record[bad[0]] = bad[1]
		_check(Record15.normalize(record).is_empty(), "Pointage invalide accepté : %s." % bad[0])
	_check(Record15.save_checkpoint("user://save_v1.json", Record15.initial()) == ERR_INVALID_PARAMETER, "Le refuge peut écrire dans la campagne.")

## Sizes from the sheet, then every room and action reached on foot.
func _rooms() -> void:
	_check(Rooms.ROOMS.TRI.size == Vector2(10, 8) and Rooms.ROOMS["ALCÔVE 1"].size == Vector2(4, 4) and Rooms.ROOMS["RÉSERVE"].size == Vector2(5, 4), "Les pièces ne suivent pas la fiche.")
	var world := Rooms.new()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.72
	query.shape = capsule
	query.collision_mask = 1
	var space := world.get_world_3d().direct_space_state
	const CELL := 0.2
	var start := Vector2i(roundi(world.arrival.x / CELL), roundi(world.arrival.z / CELL))
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next) or absi(next.x) > 60 or absi(next.y) > 60: continue
			query.transform.origin = Vector3(next.x * CELL, 0.92, next.y * CELL)
			if space.intersect_shape(query, 1).is_empty():
				seen[next] = true
				queue.append(next)
	_check(seen.keys().all(func(cell: Vector2i) -> bool: return absf(cell.x * CELL) < 9.3 and cell.y * CELL > -4.2 and cell.y * CELL < 8.4), "On sort du refuge à travers un mur.")
	for id: String in Rooms.ROOMS:
		_check(seen.keys().any(func(cell: Vector2i) -> bool: return Rooms.ROOMS[id].has_point(Vector2(cell) * CELL)), "%s est inaccessible." % id)
	for id: String in Refuge.POINTS:
		var point := Vector2(Refuge.POINTS[id][0].x, Refuge.POINTS[id][0].z)
		_check(seen.keys().any(func(cell: Vector2i) -> bool: return (Vector2(cell) * CELL).distance_to(point) < Refuge.POINTS[id][1] - 0.1), "Action hors d’atteinte : %s." % id)
	world.free()

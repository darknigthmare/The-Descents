extends SceneTree

const Pointage = preload("../content/a16/pointage.gd")
const Mission = preload("../content/a16/intervention.gd")
const Architecture = preload("../content/a16/architecture.gd")
const Explorer = preload("../content/a16/explorateur.gd")

var assertions := 0
var errors: Array[String] = []
var events := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		errors.append(message)

func _run() -> void:
	var unique := "qa/%s/%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := Pointage.path_for(unique)
	var other := Pointage.path_for(unique + "/b")
	var initial := Pointage.initial()
	var escort := initial.duplicate()
	escort.merge({"phase": "escort", "marker": "vestiaires_centre", "film_read": true, "passage": true}, true)
	_check(path != other and path != Pointage.path_for(), "Deux campagnes et la partie autonome ont des chemins distincts.")
	_check(Pointage.save_checkpoint("user://save_v1.json", escort) == ERR_INVALID_PARAMETER, "Le fichier de la campagne v0.13 est protégé.")
	_check(Pointage.load_checkpoint(path).is_empty(), "Un emplacement absent reste vide.")
	_check(Pointage.save_checkpoint(path, initial) == OK and Pointage.save_checkpoint(path, escort) == OK, "Le point suivant remplace le précédent.")
	_check(Pointage.save_checkpoint(other, initial) == OK and Pointage.load_checkpoint(other) == initial, "La deuxième campagne conserve sa progression.")
	_check(Pointage.load_checkpoint(path) == escort, "Le passage par JSON préserve tous les champs.")
	var bad := escort.duplicate()
	bad.marker = "position_libre"
	_check(Pointage.save_checkpoint(path, bad) == ERR_INVALID_DATA and Pointage.load_checkpoint(path) == escort, "Un enregistrement invalide préserve le précédent.")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(Architecture.new())
	var alex := Explorer.new()
	world.add_child(alex)
	var mission := Mission.new()
	world.add_child(mission)
	mission.checkpoint_reached.connect(func(): events += 1)
	mission.start(alex)
	mission.start(alex)
	_check(mission.get_child_count() == 2 and mission.snapshot() == initial and events == 0 and Pointage.load_checkpoint(path) == escort, "Deux ouvertures ne créent qu'un client et ne touchent pas au point enregistré.")
	await physics_frame
	await physics_frame
	for phase in ["search", "escort", "received"]:
		var markers := [ "repli" ]
		if phase == "search":
			markers = Pointage.SEARCH_MARKERS
		elif phase == "escort":
			markers = Pointage.ESCORT_MARKERS
		for marker in markers:
			var data := initial.duplicate()
			data.merge({"phase": phase, "marker": marker, "film_read": true, "passage": phase != "search"}, true)
			_check(mission.restore_checkpoint(data) and mission.snapshot() == data, "Reprise du jalon " + phase + "/" + marker)
			var client: CharacterBody3D = mission.get_node("RemiLacoste")
			for i in range(14):
				await physics_frame
				alex.walk(1.0 / 60.0)
				mission.tick(1.0 / 60.0)
			_check(alex.is_on_floor() and client.is_on_floor() and alex.position.y > -0.1 and client.position.y > -0.1, "Alex et Rémi reposent sur la dalle à " + marker)
			if phase == "escort":
				_check(mission.prompt().contains("Reprendre"), "Rémi est à portée au jalon " + marker)
			elif phase == "received":
				_check(mission.prompt().contains("bilan"), "Le bilan reste accessible après réouverture.")
	_check(mission.restore_checkpoint(Pointage.load_checkpoint(path)) and mission.report().contains("04 h 12"), "Le film consulté reste disponible après la reprise de l'escorte.")
	_check(not mission.restore_checkpoint(bad) and mission.snapshot() == escort, "Une reprise invalide préserve la session.")
	_check(mission.restore_checkpoint(initial) and mission.snapshot() == initial and mission.report().contains("non consulté"), "Une nouvelle intervention remet à zéro accueil, film et étape.")
	_check(events == 0, "Relire ou recommencer en mémoire ne réécrit pas le fichier.")
	alex.position = Mission.SOUTH_ANCHOR + Vector3.UP * 0.04
	mission.interact()
	for i in range(150):
		await physics_frame
		mission.tick(1.0 / 60.0)
	_check(mission.is_traversing() and alex.position.y > 1.0 and mission.snapshot() == initial, "Le câble garde le dernier jalon réellement atteint.")
	_check(mission.restore_checkpoint(mission.snapshot()) and not mission.is_traversing() and alex.position.distance_to(Mission.REFUGE) < 0.1, "Reprendre en pleine traversée replace Alex au repli.")
	alex.position = Mission.CAMERA_STATION + Vector3.UP * 0.05
	mission.interact()
	mission.interact()
	_check(events == 1 and mission.snapshot().marker == "camera" and mission.snapshot().film_read, "Seule la première lecture au même poste inscrit un point.")
	_check(Pointage.load_checkpoint(other) == initial, "Les restaurations n'affectent pas une autre campagne.")
	var old := escort.duplicate()
	old.erase("passage")
	_check(Pointage.normalize(old) == escort, "Un ancien pointage d’escorte reprend avec le passage ouvert.")
	old.merge({"phase": "search", "marker": "camera"}, true)
	_check(Pointage.normalize(old).passage == false, "Un ancien pointage de reconnaissance retrouve le passage fermé.")
	var unknown := escort.duplicate()
	unknown.version = 2
	var malformed_records: Array = ["", "[]", "{", JSON.stringify(unknown), "x".repeat(Pointage.MAX_BYTES + 1)]
	for pair: Array in [["version", 1.5], ["chapter", "A17"], ["phase", "autre"], ["film_read", 1], ["marker", "camera"], ["passage", false], ["passage", 1], ["x", 1]]:
		var record := escort.duplicate()
		record[pair[0]] = pair[1]
		malformed_records.append(JSON.stringify(record))
	for raw: String in malformed_records:
		var fixture := FileAccess.open(path, FileAccess.WRITE)
		fixture.store_string(raw)
		fixture.close()
		_check(Pointage.load_checkpoint(path).is_empty() and FileAccess.get_file_as_string(path) == raw, "Une lecture invalide reste sans effet sur le fichier.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(other))
	world.free()
	for failure in errors:
		printerr("FAIL ", failure)
	print("%s A16 pointage: %d checks." % ["PASS" if errors.is_empty() else "FAIL", assertions])
	quit(0 if errors.is_empty() else 1)

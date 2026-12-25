extends SceneTree

const Mission = preload("../content/a16/intervention.gd")
const Architecture = preload("../content/a16/architecture.gd")
const Player = preload("../content/a16/explorateur.gd")
var assertions := 0
var errors: Array[String] = []
var notices: Array[String] = []
var recording_views := 0
var reports := 0
var world: Node3D
var body: CharacterBody3D
var mission: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		errors.append(description)

func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	world.add_child(Architecture.new())
	body = Player.new()
	world.add_child(body)
	mission = Mission.new()
	world.add_child(mission)
	mission.notice.connect(func(value: String): notices.append(value))
	mission.completed.connect(func(): reports += 1)
	mission.recording_requested.connect(func(): recording_views += 1)
	mission.start(body)
	await _step(12)
	mission.interact()
	_check(reports == 0 and mission.report().contains("en attente"), "Un refuge vide ne confirme personne.")
	body.position = Mission.SOUTH_ANCHOR + Vector3(0, 1.5, 0)
	_check(mission.prompt().is_empty(), "Impossible de prendre le câble depuis une hauteur étrangère.")
	body.position = Mission.SOUTH_ANCHOR + Vector3(-0.7, 0.04, 0.7)
	_check(mission.prompt().contains("traverser"), "Ancrage sud accessible.")
	await _cross(Mission.NORTH_ANCHOR, "sud vers nord")
	await _cross(Mission.SOUTH_ANCHOR, "nord vers sud")
	# Aborting a traverse must carry the capsule back along clear space.
	var obstruction := StaticBody3D.new()
	var rail := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 4.0, 0.2)
	rail.shape = box
	obstruction.add_child(rail)
	obstruction.position = Vector3(14.0, 3.0, 0.4)
	world.add_child(obstruction)
	await _step(2)
	mission.interact()
	await _step(700)
	_check(not mission.is_traversing() and body.position.distance_to(Mission.SOUTH_ANCHOR) < 0.15, "Une obstruction ramène au bon appui.")
	obstruction.free()
	body.position = Mission.COACH + Vector3(0.4,0.04,0)
	_check(mission.prompt().contains("monitrice"), "Monitrice identifiable par proximité.")
	mission.interact()
	_check(notices.back().contains("MAËLLE"), "Orientation donnée par la monitrice.")
	body.position = Mission.CAMERA_STATION + Vector3(0.25,0.05,0.25)
	_check(mission.report().contains("non consulté"), "Le bilan distingue l'indice non lu.")
	mission.interact()
	_check(recording_views == 1 and mission.report().contains("04 h 12"), "Le lecteur reçoit le film et le verdict après interaction.")
	mission.interact()
	_check(recording_views == 2 and mission.prompt().contains("Revoir"), "Le film reste relisible.")
	body.position = Mission.CLIENT_START + Vector3(0, 0.04, 1.4)
	_check(mission.prompt().contains("Parler au client"), "Contact client accessible côté terrain.")
	mission.interact()
	await _step(12)
	_check(mission.prompt().contains("Parler") and notices.back().contains("casiers"), "Rémi attend que le passage soit ouvert.")
	body.position = Vector3(2.3, 0.04, 1.6)
	_check(mission.prompt().contains("casiers"), "Les casiers tombés se dégagent depuis le vestiaire sud.")
	mission.interact()
	await _step(60)
	body.position = Vector3(2.3, 0.04, 4.2)
	await _step(2)
	body.position = Vector3(2.3, 0.04, -1.6)
	_check(mission.prompt().ends_with("tombés") and not mission.snapshot().passage, "S’éloigner interrompt le dégagement, reprise possible du côté nord.")
	mission.interact()
	await _step(230)
	_check(mission.snapshot().passage and not mission.prompt().contains("casiers"), "Le passage entre les vestiaires s’ouvre.")
	body.position = Mission.CLIENT_START + Vector3(0, 0.04, 1.4)
	mission.interact()
	await _step(12)
	mission.interact()
	var client: CharacterBody3D = mission.get_node("RemiLacoste")
	var resting := client.position
	await _step(40)
	_check(client.position.distance_to(resting) < 0.03 and mission.prompt().contains("Reprendre"), "L'ordre d'attendre suspend la marche sur place.")
	mission.interact()
	body.position = Mission.NORTH_ANCHOR + Vector3.UP * 0.04
	mission.interact()
	_check(not mission.is_traversing() and mission.prompt().contains("vestiaires"), "Le transfert refuse l'escorte active.")
	await _step(35)
	var waiting := client.position
	await _step(25)
	_check(client.position.distance_to(waiting) < 0.03 and mission.objective().contains("attend"), "Le client attend si le guide est trop loin.")
	var waypoint_width := 0.0
	var max_step := 0.0
	var distance := 0.0
	var unsupported := 0
	var frames := 0
	# Synthetic guide, actual civilian controller, authored geometry and collision solver.
	while frames < 3400 and not mission.report().contains("arrivé"):
		await physics_frame
		var before := client.position
		body.position = client.position + Vector3(0.9,0.035,-0.75)
		mission.tick(1.0 / 60.0)
		var moved := client.position.distance_to(before)
		max_step = maxf(max_step, moved)
		distance += moved
		if moved > 0.001 and not client.is_on_floor():
			unsupported += 1
		if client.position.z > -3.0 and client.position.z < 3.0:
			waypoint_width = maxf(waypoint_width, absf(client.position.x - 2.3))
		frames += 1
	_check(frames < 3400, "L'escorte atteint son point de repli dans la géométrie complète.")
	_check(max_step < 0.035 and distance > 65.0 and unsupported == 0, "Réception après marche réelle et continue sur appui.")
	_check(waypoint_width < 0.2 and not mission.is_traversing(), "Passage du client par le trou entre les deux vestiaires.")
	body.position = Mission.REFUGE + Vector3.UP * 0.04
	_check(mission.prompt().contains("bilan"), "Le refuge propose le bilan après la réception.")
	mission.interact()
	mission.interact()
	_check(reports == 2 and mission.report().contains("04 h 12") and mission.report().contains("arrivé"), "Le bilan rassemble accueil et lecture, puis peut être rouvert.")
	for failure in errors:
		printerr("FAIL ", failure)
	var outcome := "PASS" if errors.is_empty() else "FAIL"
	print("%s A16 intervention: %d checks; escort %.2f m in %d physics steps, max step %.4f m, no-support steps %d." % [outcome, assertions, distance, frames, max_step, unsupported])
	world.free()
	quit(0 if errors.is_empty() else 1)

func _step(count: int) -> void:
	for i in range(count):
		await physics_frame
		mission.tick(1.0 / 60.0)

func _cross(end: Vector3, direction: String) -> void:
	var origin := body.position
	mission.interact()
	_check(mission.is_traversing(), "Attaché : " + direction)
	var max_height := 0.0
	var max_step := 0.0
	var frames := 0
	while mission.is_traversing() and frames < 430:
		var before := body.position
		await _step(1)
		max_step = maxf(max_step, body.position.distance_to(before))
		max_height = maxf(max_height, body.position.y)
		frames += 1
	_check(not mission.is_traversing() and body.position.distance_to(end) < 0.16, "Réception du transfert : " + direction)
	_check(max_height > 2.0 and max_step < 0.13 and frames > 300 and body.position.distance_to(origin) > 9.0, "Franchissement continu au-dessus de la brèche : " + direction)

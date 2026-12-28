extends SceneTree
## People: sound skinned bodies, distinct faces, joints that follow the pivots,
## gaze limited to the player.
const Person = preload("res://scripts/person.gd")
const People = preload("res://scripts/people_tones.gd").PEOPLE
const Presentation = preload("res://scripts/presentation_geometry.gd")
const Voix = preload("res://scripts/voix.gd")
const Gaze = preload("res://scripts/figure_gaze.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var seen := {}
	for id: String in People:
		var body := Person.new()
		root.add_child(body)
		body.build(id, Color.GRAY, false)
		var tall := 0.0
		var floor_at := 1.0
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, mesh.mesh.get_aabb().end.y)
			floor_at = minf(floor_at, mesh.mesh.get_aabb().position.y)
			for i in mesh.mesh.get_surface_count():
				var data: Array = mesh.mesh.surface_get_arrays(i)
				_check(data[Mesh.ARRAY_WEIGHTS] != null and mesh.get_surface_override_material(i) != null, "Surface sans os ou sans matière chez « %s »." % id)
				if mesh.mesh.surface_get_material(i).resource_name.begins_with("peau_"):
					var mark := hash(data[Mesh.ARRAY_VERTEX])
					_check(not seen.has(mark), "Deux personnes ont le même visage : %s." % id)
					seen[mark] = true
		_check(tall > 1.5 and tall < 2.0 and absf(floor_at) < 0.005, "« %s » : taille %.2f, sol %.3f." % [id, tall, floor_at])
		body.free()
	for id: String in Person.CREW + Person.STRANGERS:
		_check(People.has(id), "Modèle absent : %s." % id)
	var world := Node3D.new()
	root.add_child(world)
	var figure: Node3D = Presentation.human(world, world, Vector3.ZERO, StandardMaterial3D.new(), false, "ana")
	var stranger: Node3D = Presentation.human(world, world, Vector3(3, 0, 0), StandardMaterial3D.new(), false)
	var head: Node3D = figure.get_node("Body/Head")
	_check(head.is_processing() and not stranger.get_node("Body/Head").is_processing(), "Une silhouette anonyme suit le joueur du regard.")
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	camera.position = Vector3(-1.2, 1.62, -1.6)
	_look(head, 60)
	_check(head.rotation.is_zero_approx(), "Un personnage regarde une caméra de cinéma.")
	camera.add_to_group(Gaze.EYE_GROUP)
	_look(head, 120)
	var facing: Vector3 = -head.global_basis.z
	_check(facing.dot((camera.position - head.global_position).normalized()) > 0.98, "Le regard ne rejoint pas Alex.")
	camera.position = Vector3(2.4, 1.62, -0.1)
	_look(head, 120)
	_check(absf(head.rotation.y) <= Gaze.TURN + 0.001 and head.rotation.y < -0.9, "Le cou dépasse sa limite ou tourne du mauvais côté.")
	for far: Vector3 in [Vector3(0, 1.62, 3), Vector3(0, 1.62, -12)]:
		camera.position = far
		_look(head, 160)
		_check(head.rotation.length() < 0.01, "La tête ne revient pas au repos.")
	# Whoever animates a figure turns plain pivots; the skeleton must answer.
	figure.get_node("LeftLeg").rotation.x = PI * 0.5
	figure.get_node("RightArm").rotation.x = PI * 0.5
	figure.knees = PI * 0.5
	figure._pose()
	var hip := _joint(figure, "thigh_l")
	var knee := _joint(figure, "calf_l")
	var ankle := _joint(figure, "foot_l")
	_check(knee.z < hip.z - 0.3 and absf(knee.y - hip.y) < 0.08, "La cuisse ne suit pas son pivot : %s → %s." % [hip, knee])
	_check(ankle.y < knee.y - 0.3 and absf(ankle.z - knee.z) < 0.08, "Le genou ne plie pas : %s → %s." % [knee, ankle])
	_check(_joint(figure, "hand_r").z < _joint(figure, "upperarm_r").z - 0.35, "Le bras ne se tend pas vers l’avant.")
	var blinks := 0
	var shut := false
	for i in 444:
		head._process(1.0 / 60.0)
		if head.shut and not shut:
			blinks += 1
		shut = head.shut
	_check(blinks == 2, "Clignements attendus : 2, obtenus : %d." % blinks)
	_speech(world, figure, stranger, camera)
	# The mixer lets go of a stopped voice a moment later.
	OS.delay_msec(150)
	await process_frame
	world.free()
	if failures.is_empty():
		print("PASS figure heads: %d checks; %d distinct people, bones on their pivots, player-only gaze, neck limits and blinks." % [checks, People.size()])
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL figure heads: %d failures / %d checks." % [failures.size(), checks])
		quit(1)

## A recorded line opens the mouth of whoever says it, and of nobody else.
func _speech(world: Node3D, figure: Node3D, stranger: Node3D, camera: Camera3D) -> void:
	var mouths := 0
	for file: String in Voix.Mouths.LINES:
		var entry: String = Voix.Mouths.LINES[file]
		var stream: AudioStream = load(Voix.FOLDER + file + ".ogg")
		_check(stream != null and absf(entry.get_slice("|", 1).length() / 24.0 - stream.get_length()) < 0.2, "Bouche et voix décalées : %s." % file)
		mouths += 1
	_check(mouths > 100, "Trop peu de répliques animées : %d." % mouths)
	var file: String = Voix.Mouths.LINES.keys().filter(func(k: String) -> bool: return Voix.Mouths.LINES[k].begins_with("ana|"))[0]
	camera.position = Vector3(0, 1.62, -2)
	var voice := AudioStreamPlayer.new()
	world.add_child(voice)
	voice.stream = load(Voix.FOLDER + file + ".ogg")
	voice.play()
	var head: Node3D = figure.get_node("Body/Head")
	var other: Node3D = stranger.get_node("Body/Head")
	Voix.face_of(voice, file)
	var open: int = head.face.find_blend_shape_by_name(&"Ouvre")
	_check(open >= 0 and head.face.find_blend_shape_by_name(&"Rond") >= 0, "Un visage n’a pas de bouche mobile.")
	var widest := 0.0
	for i in 90:
		head._process(1.0 / 60.0)
		widest = maxf(widest, head.face.get_blend_shape_value(open))
	_check(widest > 0.15 and widest < Gaze.FULL and head.talk > 0.2 and other.talk == 0.0, "La bouche d’Ana ne suit pas sa voix : %.2f." % widest)
	voice.stop()
	_look(head, 120)
	_check(head.face.get_blend_shape_value(open) < 0.01 and head.talk < 0.01, "La bouche reste ouverte après la réplique.")
	# Fear, pain, relief: each moves its own shape, slowly, and the last one leaves.
	for mood in Gaze.MOODS:
		var shape: int = head.face.find_blend_shape_by_name(mood)
		_check(shape >= 0, "Un visage n’a pas l’expression %s." % mood)
		figure.feel(mood)
		_look(head, 3)
		_check(head.face.get_blend_shape_value(shape) < 0.4, "%s arrive d’un coup." % mood)
		_look(head, 150)
		var others: Array = Gaze.MOODS.filter(func(m: StringName) -> bool: return m != mood and head.face.get_blend_shape_value(head.face.find_blend_shape_by_name(m)) > 0.02)
		_check(head.face.get_blend_shape_value(shape) > 0.9 and others.is_empty(), "%s ne se lit pas seule sur le visage." % mood)
	figure.feel(&"")
	_look(head, 150)
	_check(Gaze.MOODS.all(func(m: StringName) -> bool: return head.face.get_blend_shape_value(head.face.find_blend_shape_by_name(m)) < 0.02), "Une expression ne s’efface pas.")

func _joint(figure: Node3D, bone: String) -> Vector3:
	return figure.skeleton.get_bone_global_pose(figure.skeleton.find_bone(bone)).origin

func _look(head: Node3D, frames: int) -> void:
	for i in frames:
		head._process(1.0 / 60.0)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

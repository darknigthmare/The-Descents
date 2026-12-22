extends SceneTree
## Sweep a player-sized capsule over the constructed campaign geometry, including the former facades.
const World = preload("res://scripts/world_builder.gd")
const Wing = preload("res://scripts/floor_wing.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const Atmosphere = preload("res://scripts/maritime_atmosphere.gd")

var world: Node3D
var capsule := CapsuleShape3D.new()
var checks := 0
var room_count := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures.append(description)

func _run() -> void:
	capsule.radius = 0.38
	capsule.height = 1.80
	world = World.new()
	root.add_child(world)
	world.build(47, Generator.generate(47), true, true, true)
	# The building itself; the collapse has its own suite in test_ruin_routes.
	world.ruins.set_damage(false)
	world.set_process(false)
	await physics_frame
	await physics_frame
	for floor_number in range(17, 32):
		var y := float(floor_number - 24) * 6.0
		for pos in [Vector2(-58, -28.5), Vector2(-58, 28.5), Vector2(10, -28.5), Vector2(10, 28.5), Vector2(-20.5, 0)]:
			_check(_support(pos, y), "Dalle A%d autour de %s" % [floor_number, pos])
		_check(not _support(Vector2(Wing.WEST - 0.8, 0), y) and not _support(Vector2(12.8, 15), y) and not _support(Vector2(-20.5, -Wing.HALF_DEPTH - 0.8), y) and not _support(Vector2(-20.5, Wing.HALF_DEPTH + 0.8), y), "Enveloppe de 72 × 60 m au A%d" % floor_number)
		_check(_clear(Vector2(-11.8, 0), Vector2(-20.5, 0), y), "L'ancien mur ouest laisse entrer au A%d" % floor_number)
		for side in [-1.0, 1.0]:
			_check(_clear(Vector2(3.7, side * 11.8), Vector2(3.7, side * 17.2), y), "L'ancien parapet laisse traverser vers l'allée %s du A%d" % [side, floor_number])
		if floor_number >= 30:
			_check(_clear(Vector2(-13, 0), Vector2(-58, 0), y) and _clear(Vector2(-24, -22), Vector2(-24, 22), y), "Les deux axes du grand volume restent ouverts au A%d" % floor_number)
			continue
		for z in [-16, 0, 16]:
			_check(_clear(Vector2(-15.5, z), Vector2(-20.5, z), y), "Entrée de galerie A%d, z=%s" % [floor_number, z])
		_check(_clear(Vector2(-20.5, -22.8), Vector2(-20.5, 22.8), y), "Parcours intégral du couloir A%d" % floor_number)
		for side in [-1.0, 1.0]:
			_check(_clear(Vector2(10.8, side * 16.6), Vector2(-15.5, side * 16.0), y), "Allée des cours libre au A%d, côté %s" % [floor_number, side])
		var names: Array = Wing.ROOMS[floor_number]
		var room_length := Wing.FOOTPRINT.size.y / names.size()
		for index in names.size():
			var door_z := -Wing.HALF_DEPTH + (index + 0.5) * room_length
			var inside := Vector2(-27.6, door_z)
			_check(_clear(Vector2(-20.5, door_z), inside, y) and _support(inside, y), "Accès sur appui : " + names[index])
			if floor_number == 29:
				_check_suite(inside, y, names[index])
			var aisle_z := door_z + room_length * 0.40
			_check(_clear(Vector2(inside.x, door_z), Vector2(inside.x, aisle_z), y) and _clear(Vector2(inside.x, aisle_z), Vector2(-55, aisle_z), y) and _support(Vector2(-55, aisle_z), y), "Chemin de plain-pied jusqu’à la baie ouest : " + names[index])
			var wall_z := door_z + 2.0
			_check(not _clear(Vector2(-20.5, wall_z), Vector2(-25, wall_z), y), "Cloison de " + names[index])
			if index + 1 < names.size():
				var partition := door_z + 0.5 * room_length
				_check(not _clear(Vector2(-26, partition - 1), Vector2(-26, partition + 1), y), "Séparation physique de " + names[index])
			if floor_number != 29:
				_check_sequence(inside, aisle_z, y, floor_number, index)
			room_count += 1
	var dry := true
	for band in range(2):
		for i in range(640 if band == 0 else 384):
			var point := Atmosphere.rain_column(i, band)
			dry = dry and not Wing.FOOTPRINT.grow(2.5).has_point(Vector2(point.x, point.z))
	_check(dry, "La météo laisse secs les 4 320 m² des planchers.")
	world.free()
	for failure in failures:
		printerr("FAIL ", failure)
	print("%s Aube footprint: %d checks; %d room entrances, floors 30–17 plus roof, 72 × 60 m." % ["PASS" if failures.is_empty() else "FAIL", checks, room_count])
	quit(0 if failures.is_empty() else 1)

func _check_sequence(entrance: Vector2, aisle_z: float, y: float, floor_number: int, index: int) -> void:
	# Foyer, activity and sea bay read in order along the axis; the side aisle loops back.
	var title: String = Wing.ROOMS[floor_number][index]
	var before := Vector2(-35.75, entrance.y)
	var after := Vector2(-49.3, entrance.y)
	_check(_clear(entrance, before, y), title + " · premier seuil dans l’axe")
	_check(_clear(before, Vector2(before.x, aisle_z), y), title + " · de l’axe à l’allée latérale")
	_check(_clear(after, Vector2(after.x, aisle_z), y), title + " · retour depuis la baie")
	if Wing.Interiors.ROOMS[floor_number][index][1] is Array:
		_check(_clear(before, after, y), title + " · perspective jusqu’à la baie")

func _check_suite(entrance: Vector2, y: float, title: String) -> void:
	# Pass the coffee table, walk through the screen and reach both sides of the bed.
	var z := entrance.y
	var path := [entrance, Vector2(-32, z), Vector2(-34.5, z + 1.12), Vector2(-39.5, z + 1.12), Vector2(-41, z), Vector2(-45, z)]
	for i in range(1, path.size()):
		_check(_clear(path[i - 1], path[i], y) and _support(path[i], y), "%s · passage du salon, étape %d" % [title, i])
	for side in [-1, 1]:
		var aisle := Vector2(-45, z + side * 3.48)
		var window := Vector2(-58, aisle.y)
		_check(_clear(path.back(), aisle, y) and _clear(aisle, window, y) and _support(window, y), "%s · accès à la baie par %s" % [title, aisle])
	_check(not _clear(Vector2(-40, z + 2.6), Vector2(-44, z + 2.6), y), title + " · collision du claustra")
	_check(not _clear(path.back(), Vector2(-53, z), y), title + " · collision du lit")

func _support(at: Vector2, y: float) -> bool:
	var top := Vector3(at.x, y + 0.12, at.y)
	var query := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 0.26, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.normal.y > 0.9 and absf(hit.position.y - y) < 0.04

func _clear(start: Vector2, finish: Vector2, y: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform.origin = Vector3(start.x, y + 0.98, start.y)
	query.collision_mask = 1
	query.margin = 0.01
	var physics := world.get_world_3d().direct_space_state
	if not physics.intersect_shape(query, 1).is_empty():
		return false
	query.motion = Vector3(finish.x - start.x, 0, finish.y - start.y)
	return physics.cast_motion(query)[0] >= 0.9999

extends Node3D
## Aube's west wing. Coordinates are in metres, and match the existing rescue core.
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const FOOTPRINT := Dimensions.AUBE_CROWN
const WEST := FOOTPRINT.position.x
const EAST := FOOTPRINT.end.x
const HALF_DEPTH := FOOTPRINT.size.y * 0.5
const ROOM_FRONT := -23.0
const PASSAGE_WALL := -18.0
const DOOR := 2.40
const ROOMS := {
	29: ["Suite 12901", "Suite 12902", "Suite 12903", "Suite 12904", "Suite 12905", "Suite 12906"],
	28: ["Archives", "Salle du conseil", "Bureau des plans"],
	27: ["La cabane à livres", "Atelier des marées", "Salle de repos"],
	26: ["Cabines de repos", "Salon des bains"],
	25: ["Atelier", "Réserve", "Salle de veille"],
	24: ["Salle Corail", "Salle du Phare"],
	23: ["Les îles", "Le chantier", "Les tours"],
	22: ["L’herbier", "Comptoir du phare", "Maison du lin", "Librairie"],
	21: ["Préparation", "Garde-manger", "Cantine"],
	20: ["Dortoir", "Poste logistique"],
	19: ["Appartement 11901", "Appartement 11902", "Appartement 11903"],
	18: ["Appartement 11801", "Appartement 11802"],
	17: ["Salle des baies", "Contrôle réseau", "Réserve télécom"]
}
const FIXTURES := {
	29: ["bed"], 28: ["stacks", "table", "desk"], 27: ["stacks", "table", "bed"],
	26: ["lounge"], 25: ["desk", "stacks", "desk"], 24: ["table"],
	23: ["display"], 22: ["display", "counter", "display", "stacks"],
	21: ["counter", "stacks", "table"], 20: ["bed", "stacks"],
	19: ["suite"], 18: ["suite"], 17: ["rack", "desk", "rack"]
}
var _world: Node3D
var _static := StaticBody3D.new()
var _instances: Dictionary = {}

func build(host: Node3D, floor_number: int, elevation: float) -> void:
	_world = host
	position.y = elevation
	_static.name = "Collisions"
	add_child(_static)
	if floor_number == 30:
		_dining_hall()
	else:
		_rooms(floor_number)
	_public_areas(floor_number)
	_flush()

func _rooms(floor_number: int) -> void:
	var rooms: Array = ROOMS[floor_number]
	var fixtures: Array = FIXTURES[floor_number]
	var length := FOOTPRINT.size.y / rooms.size()
	var wall := "residential_linen" if floor_number in [29, 19, 18] else "cream"
	for i in range(rooms.size()):
		var z := -HALF_DEPTH + (i + 0.5) * length
		var front_piece := (length - DOOR) * 0.5
		for side in [-1.0, 1.0]:
			_block(Vector3(ROOM_FRONT, 2.7, z + side * (DOOR + front_piece) * 0.5), Vector3(0.18, 5.4, front_piece), wall, true)
			_block(Vector3(ROOM_FRONT + 0.11, 1.23, z + side * (DOOR * 0.5 + 0.08)), Vector3(0.12, 2.46, 0.13), "wood")
		_block(Vector3(ROOM_FRONT, 4.0, z), Vector3(0.18, 3.0, DOOR), wall, true)
		if i > 0:
			_block(Vector3((WEST + ROOM_FRONT) * 0.5, 2.7, z - length * 0.5), Vector3(ROOM_FRONT - WEST, 5.4, 0.18), wall, true)
		var sign_node: Label3D = _world._label(self, Vector3(ROOM_FRONT + 0.17, 2.91, z), rooms[i], 35, Color("eaf1de"), 0.007, false)
		sign_node.rotation.y = PI / 2.0
		_block(Vector3(ROOM_FRONT + 0.13, 2.91, z), Vector3(0.04, 0.48, 2.65), "dark")
		var fit: String = fixtures[i % fixtures.size()]
		_furnish(fit, Vector3(-49.5, 0.0, z), length)
		# Each room opens onto a separate entrance area and a usable window bay.
		_furnish("desk" if fit in ["bed","suite","stacks","rack"] else "lounge", Vector3(-32.0, 0.0, z), length)
		_block(Vector3(-49.5, 5.1, z), Vector3(3.3, 0.11, 0.55), "lit_amber")
		_downlight(Vector3(-49.5, 4.98, z), Color("ffdeb5"))
		_block(Vector3(-29.6, 4.92, z), Vector3(1.75, 0.1, 0.52), "lit_amber")
		_downlight(Vector3(-29.6, 4.82, z), Color("ffdeb5"))
	# Three openings give access to the gallery from the core and both cross aisles.
	for interval: Vector2 in [Vector2(-HALF_DEPTH, -17.8), Vector2(-14.2, -1.8), Vector2(1.8, 14.2), Vector2(17.8, HALF_DEPTH)]:
		_block(Vector3(PASSAGE_WALL, 2.7, (interval.x + interval.y) * 0.5), Vector3(0.18, 5.4, interval.y - interval.x), wall, true)
	for z in [-16.0, 0.0, 16.0]:
		_block(Vector3(PASSAGE_WALL, 4.55, z), Vector3(0.18, 1.7, 3.6), wall, true)
	for z in range(-27, 30, 6):
		_block(Vector3(-20.5, 5.52, z), Vector3(0.18, 0.09, 2.5), "lit_amber")
	for z in [-15.0, -3.0, 9.0, 21.0]:
		_downlight(Vector3(-20.5, 5.40, z), Color("e4eede"))
	var guide: Label3D = _world._label(self, Vector3(-18, 3.22, 0), "GALERIE OUEST", 39, Color("f3d7b0"), 0.008, false)
	guide.rotation.y = PI / 2.0
	_block(Vector3(-18.08, 3.22, 0), Vector3(0.14, 0.58, 3.6), "dark")

func _dining_hall() -> void:
	for x in [-52.0, -40.5, -29.5, -17.0]:
		for z in [-24.0, -13.0, 13.0, 24.0]:
			_table(Vector3(x, 0.0, z), "wood")
			_block(Vector3(x, 4.58, z), Vector3(2.2, 0.16, 0.68), "lit_amber")
			_block(Vector3(x, 5.12, z), Vector3(0.06, 1.05, 0.06), "gold")
			_downlight(Vector3(x, 4.46, z), Color("ffdaab"))
	for z in [-15.0, 15.0]:
		_block(Vector3(WEST + 1.28, 0.38, z), Vector3(1.7, 0.76, 9.0), "red", true)
		_block(Vector3(WEST + 0.55, 0.91, z), Vector3(0.24, 1.08, 9.0), "red")
	var sign_node: Label3D = _world._label(self, Vector3(WEST + 0.45, 3.35, 0), "LE BELVÉDÈRE", 82, Color("f1d5a2"), 0.016, false)
	sign_node.rotation.y = PI / 2.0

func _public_areas(floor_number: int) -> void:
	# Shared outer aisles leave the original vertical routes at their actual positions.
	for z in [-21.0, 21.0]:
		for x in [-8.0, 6.0]:
			var pos := Vector3(x, 0.0, z)
			if floor_number == 30:
				_table(pos, "wood")
			elif floor_number in [17, 21, 25]:
				_counter(pos, "metal")
			else:
				_block(pos + Vector3(0, 0.38, 0), Vector3(3.1, 0.76, 0.94), "wood", true)
				_block(pos + Vector3(0, 0.97, signf(z) * 0.41), Vector3(3.1, 0.72, 0.14), "green")
			_block(pos + Vector3(0, 5.52, 0), Vector3(2.0, 0.09, 0.40), "lit_amber")
			_downlight(pos + Vector3(0, 5.42, 0), Color("ddebea"))

func _downlight(pos: Vector3, tint: Color) -> void:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation_degrees.x = -90.0
	light.light_color = tint
	light.light_energy = 2.35
	light.spot_range = 8.0
	light.spot_angle = 66.0
	light.spot_attenuation = 0.62
	light.spot_angle_attenuation = 0.68
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 16.0
	light.distance_fade_length = 6.0
	light.light_bake_mode = Light3D.BAKE_STATIC
	light.light_volumetric_fog_energy = 0.0
	add_child(light)

func _furnish(kind: String, pos: Vector3, length: float) -> void:
	match kind:
		"bed", "suite":
			_bed(pos)
			if kind == "suite":
				_bed(pos + Vector3(0, 0, length * 0.28))
				_counter(pos + Vector3(2.8, 0, -length * 0.30), "wood")
		"table": _table(pos, "wood")
		"counter": _counter(pos, "metal")
		"desk":
			_counter(pos, "wood")
			_block(pos + Vector3(0, 1.48, -0.33), Vector3(1.06, 0.64, 0.12), "screen")
		"lounge":
			for z in [-2.5, 2.5]:
				_block(pos + Vector3(0, 0.33, z), Vector3(3.2, 0.66, 1.17), "cream", true)
				_block(pos + Vector3(-1.33, 0.79, z), Vector3(0.4, 0.7, 1.17), "green")
		"stacks", "rack":
			for z in [-1.70, 1.70]:
				_block(pos + Vector3(0, 1.16, z), Vector3(1.32, 2.32, 0.86), "metal", true)
				for h in [0.38, 0.89, 1.4, 1.91]:
					_block(pos + Vector3(0.68, h, z), Vector3(0.08, 0.14, 0.64), "screen" if kind == "rack" else "wood")
		"display":
			for z in [-1.9, 1.9]:
				_block(pos + Vector3(0, 0.54, z), Vector3(1.4, 1.08, 1.28), "stone", true)
				_block(pos + Vector3(0, 1.37, z), Vector3(0.57, 0.6, 0.57), "gold")

func _bed(pos: Vector3) -> void:
	_block(pos + Vector3(0, 0.32, 0), Vector3(3.76, 0.64, 2.34), "wood", true)
	_block(pos + Vector3(0, 0.72, 0), Vector3(3.7, 0.22, 2.28), "cream")
	_block(pos + Vector3(-1.31, 0.90, 0), Vector3(0.68, 0.17, 1.98), "white")
	_block(pos + Vector3(0.93, 0.86, 0), Vector3(1.31, 0.1, 2.3), "blue")

func _table(pos: Vector3, finish: String) -> void:
	_block(pos + Vector3(0, 0.78, 0), Vector3(3.3, 0.16, 1.52), finish, true)
	for x in [-1.22, 1.22]:
		_block(pos + Vector3(x, 0.36, 0), Vector3(0.14, 0.72, 1.22), "dark")
		for z in [-1.20, 1.20]:
			_block(pos + Vector3(x * 0.73, 0.40, z), Vector3(0.64, 0.8, 0.55), "green", true)
			_block(pos + Vector3(x * 0.73, 0.98, z + signf(z) * 0.22), Vector3(0.64, 0.52, 0.1), finish)
	_block(pos + Vector3(0, 0.99, 0), Vector3(0.17, 0.26, 0.17), "lit_amber")

func _counter(pos: Vector3, finish: String) -> void:
	_block(pos + Vector3(0, 0.49, 0), Vector3(3.55, 0.98, 1.21), finish, true)
	_block(pos + Vector3(0, 1.04, 0), Vector3(3.72, 0.12, 1.34), "cream")

func _block(pos: Vector3, size: Vector3, finish: String, solid := false) -> void:
	if not _instances.has(finish):
		_instances[finish] = []
	_instances[finish].append(Transform3D(Basis.IDENTITY.scaled(size), pos))
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		collision.position = pos
		_static.add_child(collision)

func _flush() -> void:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for finish: String in _instances:
		var transforms: Array = _instances[finish]
		var geometry := MultiMesh.new()
		geometry.transform_format = MultiMesh.TRANSFORM_3D
		geometry.mesh = unit
		geometry.instance_count = transforms.size()
		for i in transforms.size():
			geometry.set_instance_transform(i, transforms[i])
		var batch := MultiMeshInstance3D.new()
		batch.name = finish
		batch.multimesh = geometry
		batch.material_override = _world.materials[finish]
		add_child(batch)
	_instances.clear()

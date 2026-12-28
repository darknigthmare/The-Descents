extends Node3D

const ORANGE := Color("#e58a3d")
const BEACON := Color("#72dfc0")
const STEEL := Color("#43555d")
const PALE := Color("#d8e2df")

var _materials: Dictionary = {}
var _safe := false
var _client_model: Node3D
var _body: Node3D
var _coach: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _refuge_light: MeshInstance3D
var _blocker: StaticBody3D
var _cleared: Node3D

func build(client: CharacterBody3D, refuge: Vector3, south: Vector3, north: Vector3, coach: Vector3) -> void:
	_build_client(client)
	_build_coach(coach)
	for landing: Vector3 in [south, north]:
		_build_anchor(landing)
	var cable_colour := Color("#caa062")
	for index in range(8):
		var a := index / 8.0
		var b := (index + 1) / 8.0
		_rod(self, _cable_point(south, north, a), _cable_point(south, north, b), 0.035, cable_colour)
	var station := Node3D.new()
	station.position = refuge + Vector3(-1.5, 0, 0.85)
	add_child(station)
	_box(station, Vector3(0, 0.03, 0), Vector3(0.58, 0.06, 0.52), STEEL)
	_box(station, Vector3(0, 0.64, 0), Vector3(0.13, 1.23, 0.12), STEEL)
	_box(station, Vector3(0, 1.33, 0), Vector3(0.88, 0.36, 0.12), Color("#183b3e"))
	_refuge_light = _box(station, Vector3(0, 1.55, 0), Vector3(0.88, 0.06, 0.12), ORANGE, 0.35)
	_label(station, Vector3(0, 1.34, -0.072), "REPLI 16", 0.004, PI)
	_label(station, Vector3(0, 1.34, 0.072), "REPLI 16", 0.004)
	for side: float in [-1.0, 1.0]:
		_box(self, refuge + Vector3(side * 1.6, 0.014, 0.0), Vector3(0.055, 0.018, 2.8), BEACON, 0.15)
		_box(self, refuge + Vector3(0.0, 0.014, side * 1.4), Vector3(3.2, 0.018, 0.055), BEACON, 0.15)

## Two lockers jammed in the hole. Cleared, they lean against the partition.
func build_passage(at: Vector3) -> void:
	_blocker = StaticBody3D.new()
	_blocker.position = at
	add_child(_blocker)
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(1.5, 2.2, 0.75)
	collider.position.y = 1.1
	_blocker.add_child(collider)
	for pose: Array in [[Vector3(-0.12, 0.72, 0.05), Vector3(0.12, 0.2, 0.95)], [Vector3(0.2, 1.42, -0.08), Vector3(-0.15, -0.3, -1.15)], [Vector3(0.05, 0.34, -0.15), Vector3(0.3, 0.1, 1.5)]]:
		_locker(_blocker, pose[0], pose[1], 1.75)
	_cleared = Node3D.new()
	_cleared.position = at
	add_child(_cleared)
	_locker(_cleared, Vector3(1.22, 0.93, 0.36), Vector3(-0.14, 0, 0.04), 1.85)
	_locker(_cleared, Vector3(1.24, 0.93, -0.36), Vector3(0.14, 0, -0.05), 1.85)

func _locker(parent: Node3D, at: Vector3, turn: Vector3, tall: float) -> void:
	var locker := _joint(parent, at)
	locker.rotation = turn
	_box(locker, Vector3.ZERO, Vector3(0.62, tall, 0.44), Color("#236365"))
	_box(locker, Vector3(0, 0, 0.235), Vector3(0.56, tall - 0.12, 0.035), Color("#3a6e88"))
	_box(locker, Vector3(0.2, 0.05, 0.265), Vector3(0.045, 0.17, 0.05), Color("#e8a34b"))

func set_passage(open: bool, active: bool) -> void:
	_blocker.collision_layer = 1 if active and not open else 0
	_blocker.visible = not open
	_cleared.visible = open

func _build_anchor(landing: Vector3) -> void:
	var support := Node3D.new()
	support.position = landing
	add_child(support)
	_box(support, Vector3(1.04, 0.07, 0), Vector3(0.52, 0.14, 0.52), STEEL)
	_box(support, Vector3(1.04, 2.02, 0), Vector3(0.19, 4.0, 0.21), STEEL)
	_rod(support, Vector3(1.04, 3.31, 0), Vector3(0.02, 4.02, 0), 0.075, STEEL)
	_box(support, Vector3(0.5, 4.07, 0.0), Vector3(1.25, 0.14, 0.17), STEEL)
	_box(support, Vector3(0.02, 4.08, 0.0), Vector3(0.16, 0.23, 0.23), ORANGE)
	_box(support, Vector3(1.04, 1.34, 0), Vector3(0.31, 0.52, 0.32), Color("#203940"))
	_box(support, Vector3(1.04, 1.59, 0), Vector3(0.32, 0.12, 0.34), BEACON, 0.65)
	var marker := Vector3(0.99, 1.32, -0.17)
	_label(support, marker, "16", 0.0034, PI)
	_label(support, Vector3(0.99, 1.32, 0.17), "16", 0.0034)
	for offset: float in [-0.54, 0.54]:
		_box(support, Vector3(offset, 0.018, 0), Vector3(0.06, 0.024, 0.85), ORANGE, 0.28)

func _cable_point(south: Vector3, north: Vector3, t: float) -> Vector3:
	return south.lerp(north, t) + Vector3.UP * (4.08 - 0.18 * sin(PI * t))

func _build_client(client: CharacterBody3D) -> void:
	_client_model = _person(client, Vector3.ZERO, Color("#47768a"), "remi")
	_client_model.rotation.y = -PI * 0.30
	_body = _client_model.get_node("Body")
	for side: String in ["Left", "Right"]:
		_legs.append(_client_model.get_node(side + "Leg"))
		_arms.append(_client_model.get_node(side + "Arm"))
	pose(0.0, false, true)

func _build_coach(at: Vector3) -> void:
	_coach = _person(self, at, Color("#ae673e"), "maelle")
	_coach.name = "Maelle"
	_coach.rotation.y = PI * 1.05

func _person(parent: Node3D, at: Vector3, cloth: Color, id: String) -> Node3D:
	return preload("res://scripts/presentation_geometry.gd").human(self, parent, at, _material(cloth), false, id)

## Someone already received on the floor below is no longer waiting here.
func set_present(client: bool, coach: bool) -> void:
	_client_model.visible = client
	_coach.visible = coach

func face_direction(direction: Vector3, delta: float) -> void:
	var angle := atan2(-direction.x, -direction.z)
	_client_model.rotation.y = lerp_angle(_client_model.rotation.y, angle, 1.0 - exp(-8.0 * delta))

func pose(phase: float, walking: bool, fearful: bool) -> void:
	var stride := sin(phase) if walking else 0.0
	_client_model.feel(&"Soulagement" if _safe else &"Peur", 1.0 if fearful or _safe else 0.45)
	_body.rotation.x = -0.16 if fearful else -0.035
	_body.position.y = absf(cos(phase)) * 0.017 if walking else 0.0
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		_legs[i].rotation.x = side * stride * 0.24
		_arms[i].rotation.x = -side * stride * 0.18 + (0.49 if fearful else 0.055)
		_arms[i].rotation.z = -side * (0.12 if fearful else 0.07)

func set_refuge_received(value: bool) -> void:
	_safe = value
	_refuge_light.material_override = _material(BEACON, 0.8) if value else _material(ORANGE, 0.35)

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint

func _label(parent: Node3D, at: Vector3, value: String, pixel: float, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = yaw
	label.text = value
	label.font_size = 36
	label.outline_size = 4
	label.pixel_size = pixel
	label.modulate = Color("#e5f4e9")
	parent.add_child(label)

func _material(colour: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := colour.to_html() + str(glow)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.73
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = colour
			material.emission_energy_multiplier = glow
		_materials[key] = material
	return _materials[key]

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, colour: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var object := MeshInstance3D.new()
	object.mesh = mesh
	object.material_override = _material(colour, glow)
	object.position = at
	parent.add_child(object)
	return object

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, colour: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 8
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD).normalized()
	if side.length_squared() < 0.5:
		side = axis.cross(Vector3.RIGHT).normalized()
	var object := MeshInstance3D.new()
	object.mesh = mesh
	object.transform = Transform3D(Basis(side, axis, side.cross(axis)), (a + b) * 0.5)
	object.material_override = _material(colour)
	parent.add_child(object)

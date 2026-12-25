extends RefCounted
## Group fixed fittings by mesh and finish rather than creating a node per detail.
var _groups := {}
var _cube := BoxMesh.new()
var _drum := CylinderMesh.new()
var _globe := SphereMesh.new()
static var _cushion: ArrayMesh
const CONTACT_MARGIN := 0.45 # Same value in contact_shadow.gdshader.
static var _contact: ShaderMaterial

func _init() -> void:
	_drum.radial_segments = 24
	_drum.rings = 1
	_drum.height = 1.0
	_globe.radial_segments = 20
	_globe.rings = 10

func box(finish: String, p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	_add(_cube, finish, p, size, rotation)

## Upholstery and bedding: the same box with rounded edges.
func soft(finish: String, p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	if _cushion == null:
		_cushion = _rounded_cube(0.09)
	_add(_cushion, finish, p, size, rotation)

static func _rounded_cube(radius: float) -> ArrayMesh:
	var core := 0.5 - radius
	var steps := [-0.5, -core - radius * 0.45, -core, core, core + radius * 0.45, 0.5]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for axis in 3:
		for side: float in [-0.5, 0.5]:
			for i in 6:
				for j in 6:
					var point := Vector3.ZERO
					point[axis] = side
					point[(axis + 1) % 3] = steps[i]
					point[(axis + 2) % 3] = steps[j]
					var inner := point.clamp(Vector3.ONE * -core, Vector3.ONE * core)
					var outward := (point - inner).normalized()
					surface.set_normal(outward)
					surface.add_vertex(inner + outward * radius)
			for i in 5:
				for j in 5:
					var a := first + i * 6 + j
					var quad := [a, a + 1, a + 6, a + 6, a + 1, a + 7] if side > 0.0 else [a, a + 6, a + 1, a + 6, a + 7, a + 1]
					for index: int in quad:
						surface.add_index(index)
			first += 36
	return surface.commit()

func drum(finish: String, p: Vector3, diameter: float, height: float) -> void:
	_add(_drum, finish, p, Vector3(diameter, height, diameter), Basis.IDENTITY)

func globe(finish: String, p: Vector3, diameter: float) -> void:
	_add(_globe, finish, p, Vector3.ONE * diameter, Basis.IDENTITY)

func _add(mesh: Mesh, finish: String, p: Vector3, size: Vector3, rotation: Basis) -> void:
	if not _groups.has(mesh):
		_groups[mesh] = {}
	var by_finish: Dictionary = _groups[mesh]
	if not by_finish.has(finish):
		by_finish[finish] = []
	by_finish[finish].append(Transform3D(rotation.scaled_local(size), p))

func flush(parent: Node3D, materials: Dictionary, shadows := false) -> void:
	var contacts: Array[Transform3D] = []
	for mesh: Mesh in _groups:
		var casters: Array = []
		for finish: String in _groups[mesh]:
			var batch := _batch(parent, finish + mesh.get_class(), mesh, _groups[mesh][finish], materials[finish])
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not shadows:
				batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			elif not (materials[finish] is BaseMaterial3D and materials[finish].transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				casters.append_array(_groups[mesh][finish])
		# A shadow has no finish: one caster per shape replaces one per material.
		if not casters.is_empty():
			var caster := _batch(parent, "Ombre" + mesh.get_class(), mesh, casters, null)
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if shadows:
		for mesh: Mesh in [_cube, _drum, _cushion]:
			for poses: Array in _groups.get(mesh, {}).values():
				for pose: Transform3D in poses:
					_ground(pose, contacts)
	if not contacts.is_empty():
		if _contact == null:
			_contact = ShaderMaterial.new()
			_contact.shader = preload("res://shaders/contact_shadow.gdshader")
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		var shade := _batch(parent, "OmbresContact", plane, contacts, _contact)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_groups.clear()

# Upright pieces standing on, or just above, the floor at y = 0.
func _ground(pose: Transform3D, contacts: Array[Transform3D]) -> void:
	var size := pose.basis.get_scale()
	var foot := pose.origin.y - size.y * 0.5
	if size.y < 0.12 or foot < -0.2 or foot > 0.45 or absf(pose.basis.y.normalized().y) < 0.99:
		return
	var axes := pose.basis.orthonormalized()
	var strength := 0.62 * (1.0 - maxf(foot, 0.0) / 0.6)
	contacts.append(Transform3D(axes.scaled_local(Vector3(size.x + CONTACT_MARGIN * 2.0, strength, size.z + CONTACT_MARGIN * 2.0)), Vector3(pose.origin.x, 0.034, pose.origin.z)))

func _batch(parent: Node3D, title: String, mesh: Mesh, transforms: Array, material: Material) -> MultiMeshInstance3D:
	var geometry := MultiMesh.new()
	geometry.transform_format = MultiMesh.TRANSFORM_3D
	geometry.mesh = mesh
	geometry.instance_count = transforms.size()
	for i in transforms.size():
		geometry.set_instance_transform(i, transforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = title
	batch.multimesh = geometry
	batch.material_override = material
	parent.add_child(batch)
	return batch

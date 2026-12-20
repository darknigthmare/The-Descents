extends RefCounted
## Group fixed fittings by mesh and finish rather than creating a node per detail.
var _groups := {}
var _cube := BoxMesh.new()
var _drum := CylinderMesh.new()
var _globe := SphereMesh.new()

func _init() -> void:
	_drum.radial_segments = 24
	_drum.rings = 1
	_drum.height = 1.0
	_globe.radial_segments = 12
	_globe.rings = 6

func box(finish: String, p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	_add(_cube, finish, p, size, rotation)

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
	for mesh: Mesh in _groups:
		for finish: String in _groups[mesh]:
			var transforms: Array = _groups[mesh][finish]
			var geometry := MultiMesh.new()
			geometry.transform_format = MultiMesh.TRANSFORM_3D
			geometry.mesh = mesh
			geometry.instance_count = transforms.size()
			for i in transforms.size():
				geometry.set_instance_transform(i, transforms[i])
			var batch := MultiMeshInstance3D.new()
			batch.name = finish + mesh.get_class()
			batch.multimesh = geometry
			batch.material_override = materials[finish]
			if not shadows:
				batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			parent.add_child(batch)
	_groups.clear()

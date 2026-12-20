extends RefCounted
## Local metres above a deck. One private stream per sector keeps scattered
## fragments stable when other floors are added or a checkpoint is reloaded.
const Batches = preload("res://scripts/fixture_batches.gd")
const COLORS := {
	"plaster":"a29682", "concrete":"665f56", "iron":"4a4844", "ash":"29282a",
	"wood":"714433", "copper":"b46236", "glass":"729ca0", "ember":"ff7839",
	"wet":"273439", "paper":"e5d7b6", "red":"892e20", "black":"131619",
	"blue":"2e5862", "cloth":"905745"
}
var _rng := RandomNumberGenerator.new()
var _parts := Batches.new()
var _notes: Array[Label3D] = []
var _patches := {}
var _stamp := 0

func _init(sector: int) -> void:
	_rng.seed = 36007 * sector + 41719

func box(finish: String, p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	_parts.box(finish, p, size, rotation)

func beam(finish: String, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var axis := b - a
	if axis.length_squared() < 0.000001:
		return
	var z := axis.normalized()
	var ref := Vector3.RIGHT if absf(z.y) > 0.98 else Vector3.UP
	var x := ref.cross(z).normalized()
	box(finish, (a + b) * 0.5, Vector3(width, depth, axis.length()), Basis(x, z.cross(x), z))

func cable(a: Vector3, b: Vector3, sag: float) -> void:
	var previous := a
	for i in range(1, 10):
		var t := float(i) / 9
		var point := a.lerp(b, t) + Vector3.DOWN * (4 * sag * t * (1 - t))
		beam("black", previous, point, 0.027, 0.027)
		previous = point

func scatter(center: Vector3, radius: Vector2, count: int, finish := "plaster") -> void:
	for i in count:
		var offset := Vector2.RIGHT.rotated(_rng.randf_range(0, TAU)) * radius * sqrt(_rng.randf())
		var p := center + Vector3(offset.x, 0, offset.y)
		var length := _rng.randf_range(0.06, 0.38)
		var width := length * _rng.randf_range(0.24, 0.85)
		var thickness := length * _rng.randf_range(0.15, 0.4)
		var angle := _rng.randf_range(-PI, PI)
		if finish in ["paper", "cloth"]:
			length = _rng.randf_range(0.20, 0.33)
			width = length * 0.71
			thickness = 0.005
			p.y += _rng.randf_range(0.004, 0.022)
		elif finish == "glass":
			thickness *= 0.18
			width *= 0.6
		var pose := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
		box(finish, p + Vector3.UP * thickness * 0.5, Vector3(length, thickness, width), pose)
		if finish == "plaster" and i % 4 == 0:
			box("concrete", p + Vector3.UP * thickness * 0.76, Vector3(width * 1.4, thickness, width), Basis(Vector3.UP, -angle))

func crack(start: Vector3, end: Vector3, width := 0.035) -> void:
	var lateral := Vector3.UP.cross(end - start).normalized()
	var previous := start + Vector3.UP * 0.008
	for i in range(1, 12):
		var t := float(i) / 11
		var point := start.lerp(end, t) + Vector3.UP * 0.008
		if i < 11:
			point += lateral * _rng.randf_range(-0.15, 0.15)
		beam("black", previous, point, width * (1.3 - t), 0.006)
		if i in [3, 5, 8]:
			var fork := point + lateral * _rng.randf_range(-0.55, 0.55) - (end - start) * 0.06
			beam("ash", point, fork, width * 0.46, 0.005)
		previous = point

func stain(center: Vector3, span: Vector2, finish := "wet") -> void:
	# Hand-torn outlines, batched into one surface per finish. A few mm of
	# separation keep patches clear of deck paint without transparent sorting.
	if not _patches.has(finish):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_normal(Vector3.UP)
		_patches[finish] = surface
	var patch: SurfaceTool = _patches[finish]
	_stamp += 1
	var origin := center + Vector3.UP * (0.004 + (_stamp % 13) * 0.0006)
	var rim := PackedVector3Array()
	for i in 28:
		var ray := Vector2.RIGHT.rotated(i * TAU / 28.0) * span * _rng.randf_range(0.33, 0.52)
		rim.append(origin + Vector3(ray.x, 0, ray.y))
	for i in rim.size():
		patch.add_vertex(origin)
		patch.add_vertex(rim[i])
		patch.add_vertex(rim[(i + 1) % rim.size()])

func note(text: String, pos: Vector3, yaw: float, height: float) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font = preload("res://assets/fonts/OpenSans-CondBold.ttf")
	label.font_size = 60
	label.pixel_size = height / 45
	label.outline_size = 0
	label.modulate = Color("dfbd8d")
	label.shaded = true
	label.double_sided = false
	_notes.append(label)
	return label

static func palette() -> Dictionary:
	var finishes := {}
	for key: String in COLORS:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(COLORS[key])
		mat.roughness = 0.89
		if key in ["iron", "copper"]:
			mat.metallic = 0.65
			mat.roughness = 0.44
		elif key in ["wet", "glass"]:
			mat.metallic = 0.44
			mat.roughness = 0.09
		elif key == "ember":
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = 1.9
		finishes[key] = mat
	return finishes

func flush(parent: Node3D, finishes := palette()) -> void:
	_parts.flush(parent, finishes)
	for finish: String in _patches:
		var piece := MeshInstance3D.new()
		piece.name = finish + "Patches"
		piece.mesh = _patches[finish].commit()
		piece.material_override = finishes[finish]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(piece)
	for label in _notes:
		parent.add_child(label)
	_notes.clear()
	_patches.clear()

extends Node3D
## Torn water, on the graphics card in both renderers: along the shore where the
## swell meets rock and walls, and off the lip of the tsunami.

const Island := preload("res://scripts/nacre_island.gd")
const Coast := preload("res://scripts/nacre_prologue_coast.gd")
const Lighting := preload("res://scripts/cinematic_lighting.gd")
const SHADER := preload("res://shaders/sea_spray.gdshader")
const STEP := 8.0
const CREST_HALF := 215.0

## The harbour stands at two levels: the ordinary tide and the flood after the wave.
var shores: Array[GPUParticles3D] = []
var crest: GPUParticles3D
var _paint := ShaderMaterial.new()

func build(island: Node3D) -> void:
	name = "Embruns"
	position = island.position
	_paint.shader = SHADER
	_paint.set_shader_parameter("lace", preload("res://assets/weather/houle_nacre.png"))
	var native: bool = Lighting.runtime_capabilities().native_forward_plus
	for level: float in [Island.ORDINARY_TIDE_OFFSET, 0.0]:
		var line := shoreline(island, Island.SEA_Y + level)
		shores.append(_emitter(line[0], line[1], 700 if native else 320, 2.2, Vector2(5.0, 11.0), Vector2(3.0, 9.0)))
	var lip := PackedVector3Array()
	var throw := PackedVector3Array()
	for i in 256:
		var x := lerpf(-CREST_HALF, CREST_HALF, i / 255.0)
		lip.append(Vector3(x, 0.0, 8.0 * sin(x * 0.013) + 3.0 * sin(x * 0.043)))
		throw.append(Vector3(0.0, 0.55, -1.0).normalized())
	crest = _emitter(lip, throw, 1100 if native else 480, 2.6, Vector2(12.0, 30.0), Vector2(9.0, 30.0))

## Points where the sea at `level` touches land or a tower foot, with the way
## the water is thrown back.
static func shoreline(island: Node3D, level: float) -> Array[PackedVector3Array]:
	var at := PackedVector3Array()
	var away := PackedVector3Array()
	var area := Island.harbour_area()
	for row in int(area.w / STEP):
		for col in int(area.z / STEP):
			var p := Vector2(area.x + col * STEP, area.y + row * STEP)
			var depth: float = level - island.ground_height(p)
			if depth < 0.0 or depth > 4.0:
				continue
			var slope := Vector2(island.ground_height(p + Vector2(4, 0)) - island.ground_height(p - Vector2(4, 0)), island.ground_height(p + Vector2(0, 4)) - island.ground_height(p - Vector2(0, 4)))
			# A beach only washes. Water is thrown where the bed rises steeply.
			if slope.length() > 3.0:
				var back := -slope.normalized() * 0.45
				at.append(Vector3(p.x, level, p.y))
				away.append(Vector3(back.x, 1.0, back.y).normalized())
	for pad: Rect2 in [Island.Dimensions.AUBE_GROUND, Island.Dimensions.HESPERIE_GROUND]:
		for i in 48:
			var turn := TAU * i / 48.0
			var out := Vector2(cos(turn), sin(turn))
			var reach := minf(pad.size.x * 0.5 / maxf(absf(out.x), 0.001), pad.size.y * 0.5 / maxf(absf(out.y), 0.001))
			var p := pad.get_center() + out * (reach + 0.5)
			if island.ground_height(p) < level:
				at.append(Vector3(p.x, level, p.y))
				away.append(Vector3(out.x * 0.4, 1.0, out.y * 0.4).normalized())
	return [at, away]

func _emitter(points: PackedVector3Array, normals: PackedVector3Array, amount: int, life: float, speed: Vector2, size: Vector2) -> GPUParticles3D:
	var flight := ParticleProcessMaterial.new()
	flight.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_DIRECTED_POINTS
	flight.emission_point_count = points.size()
	flight.emission_point_texture = _texture(points)
	flight.emission_normal_texture = _texture(normals)
	flight.direction = Vector3(0, 0, 1)
	flight.spread = 16.0
	flight.initial_velocity_min = speed.x
	flight.initial_velocity_max = speed.y
	flight.gravity = Vector3(1.4, -8.0, 0.8)
	flight.damping_min = 0.6
	flight.damping_max = 1.8
	flight.scale_min = size.x
	flight.scale_max = size.y
	flight.angle_min = 0.0
	flight.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(0.45, 0.8))
	grow.add_point(Vector2(1, 1))
	flight.scale_curve = CurveTexture.new()
	flight.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.4, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	flight.color_ramp = GradientTexture1D.new()
	flight.color_ramp.gradient = fade
	var puff := QuadMesh.new()
	puff.material = _paint
	var cloud := GPUParticles3D.new()
	cloud.amount = amount
	cloud.lifetime = life
	cloud.randomness = 0.6
	cloud.fixed_fps = 30
	cloud.process_material = flight
	cloud.draw_pass_1 = puff
	cloud.local_coords = false
	cloud.emitting = false
	cloud.visible = false
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	cloud.visibility_aabb = bounds.grow(70.0)
	add_child(cloud)
	return cloud

static func _texture(values: PackedVector3Array) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(values.size(), 1, false, Image.FORMAT_RGBF, values.to_byte_array()))

## `sea` runs from flat calm to storm; `wave` is the travel of the tsunami, or -1.
func sample(sunny: bool, low_tide: bool, sea: float, wave: float, reduced: bool) -> void:
	var rides := wave > 0.10 and wave < 0.86
	_run(shores[0], low_tide and not sunny and wave < 0.35 and not reduced, sea)
	_run(shores[1], not low_tide and not reduced, sea)
	_run(crest, rides and not reduced, 1.0)
	if rides:
		var z := Coast.front_position(wave) + 3.0
		crest.position = Vector3(0, Coast.shell_height(Vector2(0, z + 4.0), wave) - 2.0, z)
	_paint.set_shader_parameter("tint", Color("93a4a9"))

func _run(cloud: GPUParticles3D, on: bool, share: float) -> void:
	if cloud.emitting != on:
		cloud.visible = on
		cloud.emitting = on
		if on:
			# A cut lands in the middle of the weather, not at its first drop.
			cloud.preprocess = cloud.lifetime
			cloud.restart()
	cloud.amount_ratio = clampf(share, 0.05, 1.0)

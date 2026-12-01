extends Node3D
class_name MaritimeAtmosphere

## Decorative weather only. Every pose is reconstructed from an explicit clock;
## this node never advances itself or touches mission RNG, save data or physics.
const FloorWing = preload("res://scripts/floor_wing.gd")
const SKY_SHADER = preload("res://shaders/storm_sky.gdshader")
const RAIN_SHADER = preload("res://shaders/maritime_rain.gdshader")
const CURTAIN_SHADER = preload("res://shaders/storm_curtain.gdshader")
const CLOUD_SHADER = preload("res://shaders/nacre_cloud_deck.gdshader")
const WEATHER_FIELD = preload("res://assets/weather/champ_maritime.png")
const PANORAMA_PATH := "res://assets/weather/ciel_nacre.webp"
const CYCLE_SECONDS := 230.0
const HORIZON_TINT: Color = Color("526b76")
const FOG_DENSITY: float = 0.00078
const SQUALL_FOG_DENSITY: float = 0.0025
const Island = preload("res://scripts/nacre_island.gd")
const SEA_LEVEL: float = Island.SEA_Y - 6.0
const RAIN_HEIGHT: float = 102.0 - SEA_LEVEL
const NEAR_DROPS: int = 640
const FAR_DROPS: int = 384
const CURTAIN_COUNT: int = 8

var rain_layers: Array[MultiMeshInstance3D] = []
var curtains: Array[MeshInstance3D] = []
var sky_material: ShaderMaterial
var cloud_material: ShaderMaterial
var air: Environment
var _mission_offset := 0.0
var _wind := 0.2
var _front_step := -1
var _wind_step := -1
var water_material: ShaderMaterial
var current_clock: float = 0.0
var motion_reduced: bool = false
var initialized: bool = false

func build(world: Node3D) -> void:
	if initialized:
		return
	name = "MaritimeAtmosphere"
	var environment_node: WorldEnvironment = world.get_node_or_null("environment")
	if environment_node == null or environment_node.environment == null:
		push_error("Maritime atmosphere requires the existing world environment.")
		return
	var environment: Environment = environment_node.environment
	air = environment
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("weather_field", WEATHER_FIELD)
	if ResourceLoader.exists(PANORAMA_PATH):
		set_cloud_panorama(load(PANORAMA_PATH) as Texture2D,138.0)
	sky_material.set_shader_parameter("horizon_tint", HORIZON_TINT)
	# Reuse the world Sky RID. Replacing a newly dirtied sky before its first
	# GL update can strand its queued radiance allocation in Godot 4.7.2.
	var sky: Sky = environment.sky
	if sky == null:
		sky = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.sky = sky
	environment.fog_enabled = true
	environment.fog_light_color = HORIZON_TINT
	environment.fog_light_energy = 1.0
	environment.fog_density = FOG_DENSITY
	environment.fog_sky_affect = 0.0
	var sea: MeshInstance3D = world.get_node_or_null("water")
	if is_instance_valid(sea) and sea.material_override is ShaderMaterial:
		water_material = sea.material_override
		water_material.set_shader_parameter("weather_field", WEATHER_FIELD)
		if sea.mesh is PlaneMesh:
			water_material.set_shader_parameter("half_extent", (sea.mesh as PlaneMesh).size * 0.5)
	# Leave the legacy grid allocated so its original RNG draws remain intact.
	# Its replacement excludes the room envelopes at every height.
	var legacy_rain: Node3D = world.get_node_or_null("Rain")
	if is_instance_valid(legacy_rain):
		legacy_rain.hide()
	_build_rain_layer(0, NEAR_DROPS, Vector3(0.016, 0.78, 0.016), 18.0, 0.28)
	_build_rain_layer(1, FAR_DROPS, Vector3(0.055, 1.9, 0.055), 22.0, 0.18)
	_build_curtains()
	_build_cloud_deck()
	initialized = true
	sample_world(0.0, "intact", false)

func set_cloud_panorama(texture: Texture2D, heading_degrees: float = 0.0) -> void:
	if is_instance_valid(sky_material):
		sky_material.set_shader_parameter("has_panorama", is_instance_valid(texture))
		sky_material.set_shader_parameter("panorama", texture)
		sky_material.set_shader_parameter("panorama_heading", fposmod(heading_degrees,360.0) / 360.0)

static func rain_column(index: int, band: int) -> Vector3:
	# An arithmetic low-discrepancy distribution never consumes a random source.
	var angle: float = fposmod(float(index) * 2.39996323 + float(band) * 0.71, TAU)
	var scatter: float = fposmod(float(index) * 0.75487766 + 0.31, 1.0)
	var radius: float = 18.0 + sqrt(scatter) * 64.0 if band == 0 else 100.0 + sqrt(scatter) * 250.0
	var point: Vector3 = Vector3(cos(angle) * radius, SEA_LEVEL, sin(angle) * radius)
	# Keep weather outside the built envelopes at every height.
	var protected := FloorWing.FOOTPRINT.grow(2.5)
	if protected.has_point(Vector2(point.x, point.z)):
		var half := protected.get_center()
		if absf(point.z - half.y) > absf(point.x - half.x):
			point.z = protected.end.y + 0.1 if point.z >= half.y else protected.position.y - 0.1
		else:
			point.x = protected.end.x + 0.1 if point.x >= half.x else protected.position.x - 0.1
	# Bravo's upper decks sweep towards Aube during the collapse. Displace
	# affected columns beyond both protected crowns, including Aube's deep south side.
	var bravo := FloorWing.Dimensions.HESPERIE_CROWN.grow(2.5)
	bravo = bravo.expand(Vector2(bravo.position.x - 25.0, bravo.position.y))
	if bravo.has_point(Vector2(point.x, point.z)):
		if point.x >= bravo.get_center().x:
			point.x = bravo.end.x + 0.1
		else:
			point.z = minf(protected.position.y, bravo.position.y) - 0.1 if point.z < bravo.get_center().y else maxf(protected.end.y, bravo.end.y) + 0.1
	return point

func _build_rain_layer(band: int, count: int, streak_size: Vector3, speed: float, opacity: float) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = RAIN_SHADER
	material.set_shader_parameter("fall_speed", speed)
	material.set_shader_parameter("volume_height", RAIN_HEIGHT)
	material.set_shader_parameter("opacity", opacity)
	var streak: BoxMesh = BoxMesh.new()
	streak.size = streak_size
	streak.material = material
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = streak
	multi.instance_count = count
	multi.custom_aabb = AABB(Vector3(-360, SEA_LEVEL - 2.0, -360), Vector3(720, RAIN_HEIGHT + 4.0, 720))
	# One row-major upload per layer: three transform rows plus four custom
	# floats. The exact uploaded buffer remains inspectable in headless mode,
	# where the rendering server's per-instance setters/getters are stubs.
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(count * 16)
	for index in range(count):
		var point: Vector3 = rain_column(index, band)
		var offset: int = index * 16
		buffer[offset] = 1.0
		buffer[offset + 3] = point.x
		buffer[offset + 5] = 1.0
		buffer[offset + 7] = point.y
		buffer[offset + 10] = 1.0
		buffer[offset + 11] = point.z
		buffer[offset + 12] = fposmod(float(index) * 0.61803399 + float(band) * 0.37, 1.0)
		buffer[offset + 13] = fposmod(float(index) * 0.41421356 + 0.23, 1.0)
		buffer[offset + 15] = 1.0
	multi.buffer = buffer
	var layer: MultiMeshInstance3D = MultiMeshInstance3D.new()
	layer.name = "NearRain" if band == 0 else "DistantRain"
	layer.multimesh = multi
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	rain_layers.append(layer)

func _build_curtains() -> void:
	for index in range(CURTAIN_COUNT):
		var angle: float = TAU * float(index) / float(CURTAIN_COUNT)
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = CURTAIN_SHADER
		material.set_shader_parameter("sector", float(index))
		material.set_shader_parameter("weather_field", WEATHER_FIELD)
		var mesh: QuadMesh = QuadMesh.new()
		mesh.size = Vector2(390.0, RAIN_HEIGHT + 40.0)
		var curtain: MeshInstance3D = MeshInstance3D.new()
		curtain.name = "RainCurtain%d" % index
		curtain.mesh = mesh
		curtain.material_override = material
		curtain.position = Vector3(sin(angle) * 540.0, SEA_LEVEL + RAIN_HEIGHT * 0.5, cos(angle) * 540.0)
		curtain.rotation.y = angle
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(curtain)
		curtains.append(curtain)

func _build_cloud_deck() -> void:
	# A single lit-colour sheet covers the low moving cloud base. The upper sky
	# keeps its radiance cache, including on Compatibility / WebGL.
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = CLOUD_SHADER
	cloud_material.set_shader_parameter("weather_field", WEATHER_FIELD)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2900.0, 2900.0)
	sheet.subdivide_width = 40
	sheet.subdivide_depth = 32
	var deck := MeshInstance3D.new()
	deck.name = "PlafondDuGrain"
	deck.mesh = sheet
	deck.material_override = cloud_material
	deck.position.y = 135.0
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck)

func set_mission_offset(seconds: float) -> void:
	_mission_offset = maxf(seconds,0.0) if is_finite(seconds) else 0.0
	if initialized:
		sample_world(current_clock, "", motion_reduced)

func wind_level() -> float:
	return _wind

static func presentation_sample(clock_value: float, reduce_motion: bool, offset: float = 0.0) -> Dictionary:
	var safe_clock := maxf(clock_value, 0.0) if is_finite(clock_value) else 0.0
	var safe_offset := maxf(offset, 0.0) if is_finite(offset) else 0.0
	var time := safe_clock + safe_offset
	if not is_finite(time): time = maxf(safe_clock,safe_offset)
	var phase := fposmod(time,CYCLE_SECONDS)
	# The first 28 seconds are reserved for Alpha and Bravo's aerial approach.
	var front := smoothstep(36.0,83.0,phase) * (1.0 - smoothstep(126.0,197.0,phase))
	var gust := 0.5 - 0.5 * cos(fposmod(time,19.0) * TAU / 19.0)
	var wind := 0.20 + front * (0.59 + 0.21 * gust)
	var label := "Accalmie sur Nacre"
	if front > 0.67:
		label = "Grain sur la côte"
	elif front > 0.10:
		label = "Front en approche" if phase < 83.0 else "Éclaircie sur la rade"
	return {
		"clock": safe_clock, "weather_time": time,
		"rain_clock": fposmod(time, 120.0) if not reduce_motion else 0.0,
		"curtain_clock": fposmod(time, TAU / 0.07) if not reduce_motion else 0.0,
		"water_clock": fposmod(time, TAU * 100.0) if not reduce_motion else 0.0,
		"rain_visible": not reduce_motion,
		"reduced_motion": reduce_motion,
		"front": front, "wind": wind, "weather_label": label
	}

func sample_world(clock_value: float, _incident_stage: String = "intact", reduce_motion: bool = false) -> void:
	var sample := presentation_sample(clock_value, reduce_motion, _mission_offset)
	current_clock = sample.clock
	var motion_changed := _front_step < 0 or motion_reduced != reduce_motion
	motion_reduced = reduce_motion
	_wind = sample.wind
	# Front density evolves over minutes. Cache its 256 display increments so
	# stable intervals do not push fog and material state to the renderer.
	var front_step := roundi(float(sample.front) * 255.0)
	var wind_step := roundi(_wind * 255.0)
	var new_front := front_step != _front_step or motion_changed
	var new_wind := wind_step != _wind_step or motion_changed
	var move_layers := not reduce_motion or motion_changed
	_front_step = front_step
	_wind_step = wind_step
	if not new_front and not move_layers:
		return
	var front := float(front_step) / 255.0
	if is_instance_valid(air) and new_front:
		air.fog_density = lerpf(FOG_DENSITY,SQUALL_FOG_DENSITY,front)
	if is_instance_valid(water_material):
		if move_layers:
			water_material.set_shader_parameter("clock", sample.water_clock)
		if new_front:
			water_material.set_shader_parameter("front", 0.33 if reduce_motion else front)
	if is_instance_valid(cloud_material):
		if move_layers:
			var angle: float = sample.water_clock * 0.01
			cloud_material.set_shader_parameter("drift", Vector2(sin(angle),1.0-cos(angle)) * 0.32)
		if new_front:
			cloud_material.set_shader_parameter("front", front)
			cloud_material.set_shader_parameter("geometry_front",0.33 if reduce_motion else front)
	for band in range(rain_layers.size()):
		var layer := rain_layers[band]
		var material: ShaderMaterial = layer.material_override
		if motion_changed:
			layer.visible = sample.rain_visible
		if move_layers:
			material.set_shader_parameter("clock", sample.rain_clock)
			if new_wind:
				material.set_shader_parameter("wind", _wind)
		if new_front:
			material.set_shader_parameter("opacity", lerpf(0.10,0.46,front) if band == 0 else lerpf(0.07,0.28,front))
	for curtain: MeshInstance3D in curtains:
		var material: ShaderMaterial = curtain.material_override
		if move_layers:
			material.set_shader_parameter("clock", sample.curtain_clock)
		if new_front:
			material.set_shader_parameter("front", front)

func snapshot() -> Dictionary:
	return presentation_sample(current_clock, motion_reduced, _mission_offset)

extends Node3D
class_name MaritimeAtmosphere

## Decorative weather only. Every pose is reconstructed from an explicit clock;
## this node never advances itself or touches mission RNG, save data or physics.
const FloorWing = preload("res://scripts/floor_wing.gd")
const SKY_SHADER = preload("res://shaders/storm_sky.gdshader")
const RAIN_SHADER = preload("res://shaders/maritime_rain.gdshader")
const CURTAIN_SHADER = preload("res://shaders/storm_curtain.gdshader")
const CLOUD_SHADER = preload("res://shaders/nacre_cloud_deck.gdshader")
const FAIR_SKY_SHADER = preload("res://shaders/nacre_sunlit_sky.gdshader")
const FAIR_HAZE := Color("afd9e1")
const FAIR_SUN := Vector3(-0.73, 0.19, -0.66)
## Share of the sun carried by the fog in front of it; the sky shader matches it.
const FAIR_SCATTER := 0.016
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
var fair_material: ShaderMaterial
var fair_sky_material: ShaderMaterial
var fair_deck: MeshInstance3D
var volumetric_clouds := true
# Outdoor materials that receive cloud shadows and rain from this same sky.
var _surfaces: Array[ShaderMaterial] = []
var _sun_direction := Vector3(0.37, 0.62, 0.69)
var _flash := 0.0
var air: Environment
var _mission_offset := 0.0
var _wind := 0.2
var _front_step := -1
var _wind_step := -1
var _wet_step := -1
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
	var sun: DirectionalLight3D = world.get_node_or_null("StormLight")
	if is_instance_valid(sun):
		_sun_direction = sun.basis.z.normalized()
	_build_cloud_deck()
	if is_instance_valid(water_material):
		_surfaces.append(water_material)
	var island: Node = world.get_node_or_null("NacreSubmergedCity")
	if is_instance_valid(island):
		_surfaces.append_array(island.weather_surfaces())
		if is_instance_valid(water_material):
			water_material.set_shader_parameter("harbour", island.harbour_chart)
			water_material.set_shader_parameter("harbour_area", Island.harbour_area())
		_share("chart_origin", island.global_position)
	_share("weather_field", WEATHER_FIELD)
	initialized = true
	set_fair_weather(false)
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
	# The volume is ray-marched on a dome around the camera. The upper sky keeps
	# its radiance cache, including on Compatibility / WebGL.
	var noise := FastNoiseLite.new()
	noise.seed = 1103
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.fractal_octaves = 3
	noise.frequency = 0.085
	var volume := ImageTexture3D.new()
	volume.create(Image.FORMAT_L8, 48, 48, 48, false, noise.get_seamless_image_3d(48, 48, 48, true))
	cloud_material = _cloud_volume(volume, false)
	add_child(_cloud_dome("PlafondDuGrain", cloud_material))
	fair_material = _cloud_volume(volume, true)
	fair_deck = _cloud_dome("CumulusDeBeauTemps", fair_material)
	# Sunny views hide this whole node, so its fair-weather layer is a sibling.
	get_parent().add_child(fair_deck)
	fair_sky_material = ShaderMaterial.new()
	fair_sky_material.shader = FAIR_SKY_SHADER
	fair_sky_material.set_shader_parameter("weather_field", WEATHER_FIELD)
	fair_sky_material.set_shader_parameter("haze_tint", FAIR_HAZE)
	fair_sky_material.set_shader_parameter("sun_direction", FAIR_SUN.normalized())
	fair_sky_material.set_shader_parameter("sun_glow", Vector3(1.0, 0.871, 0.610) * 1.65 * PI * FAIR_SCATTER)
	set_volumetric_clouds(volumetric_clouds)

func _cloud_volume(volume: ImageTexture3D, fair: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CLOUD_SHADER
	material.render_priority = -20
	material.set_shader_parameter("weather_field", WEATHER_FIELD)
	material.set_shader_parameter("cloud_noise", volume)
	material.set_shader_parameter("fair_weather", fair)
	material.set_shader_parameter("sun_direction", FAIR_SUN.normalized() if fair else _sun_direction)
	material.set_shader_parameter("haze_tint", FAIR_HAZE if fair else HORIZON_TINT)
	if fair:
		material.set_shader_parameter("sun_light", Color("ffe9c4"))
		material.set_shader_parameter("sky_light", Color("b9d3ea"))
		material.set_shader_parameter("sun_power", 2.6)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		material.set_shader_parameter("march_steps", 44)
	return material

func _cloud_dome(title: String, material: ShaderMaterial) -> MeshInstance3D:
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	dome.radial_segments = 32
	dome.rings = 8
	var deck := MeshInstance3D.new()
	deck.name = title
	deck.mesh = dome
	deck.material_override = material
	# The vertex shader recentres the dome on whichever camera is drawing.
	deck.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	deck.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return deck

func _share(parameter: String, value: Variant) -> void:
	for material: ShaderMaterial in _surfaces:
		material.set_shader_parameter(parameter, value)

func add_weather_surface(material: ShaderMaterial) -> void:
	_surfaces.append(material)
	material.set_shader_parameter("weather_field", WEATHER_FIELD)

func set_volumetric_clouds(enabled: bool) -> void:
	volumetric_clouds = enabled
	get_node("PlafondDuGrain").visible = enabled
	fair_deck.visible = enabled and not visible
	fair_sky_material.set_shader_parameter("flat_clouds", not enabled)

## Sky, haze, sun and cloud shadows switch together between the two islands.
func set_fair_weather(fair: bool) -> void:
	visible = not fair
	fair_deck.visible = fair and volumetric_clouds
	var active: ShaderMaterial = fair_sky_material if fair else sky_material
	if air.sky.sky_material != active:
		air.sky.sky_material = active
	air.fog_light_color = FAIR_HAZE if fair else HORIZON_TINT
	_share("haze_tint", air.fog_light_color)
	_share("cloud_fair", fair)
	_share("cloud_sun", FAIR_SUN.normalized() if fair else _sun_direction)
	if fair:
		_share("cloud_shadow", 0.46)
		_share("wetness", 0.0)
		_share("rain", 0.0)
	else:
		_front_step = -1
		_wet_step = -1

func sample_fair_weather(clock: float, reduce_motion: bool) -> void:
	var angle := 0.0 if reduce_motion else fmod(clock, TAU * 100.0) * 0.01
	var drift := Vector2(sin(angle), 1.0 - cos(angle)) * 0.16
	fair_material.set_shader_parameter("drift", drift)
	_share("cloud_drift", drift)

## Lightning illuminates the volume around the strike. Callers keep it at zero
## when flashes are disabled in the comfort settings.
func set_flash(strength: float, strike: int) -> void:
	if strength == _flash:
		return
	_flash = strength
	var bearing := float(strike) * 2.39996323
	cloud_material.set_shader_parameter("flash_at", Vector2(sin(bearing), cos(bearing)) * 1500.0)
	cloud_material.set_shader_parameter("flash", strength)

func set_mission_offset(seconds: float) -> void:
	_mission_offset = maxf(seconds,0.0) if is_finite(seconds) else 0.0
	if initialized:
		sample_world(current_clock, "", motion_reduced)

func wind_level() -> float:
	return _wind

## Thick cloud takes up to a third of the direct daylight.
func daylight() -> float:
	return 1.0 - 0.33 * maxf(float(_front_step), 0.0) / 255.0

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
	# Surfaces soak quickly under the squall, then dry during the clearing.
	var wetness := 0.22 + 0.78 * smoothstep(44.0,92.0,phase) * (1.0 - smoothstep(140.0,228.0,phase))
	return {
		"wetness": wetness, "clock": safe_clock, "weather_time": time,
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
		# Forward+ only: lamp cones and window light thicken with the damp air.
		air.volumetric_fog_density = lerpf(0.0025,0.0060,front)
	if move_layers:
		_share("rain_clock", sample.rain_clock)
	if new_front:
		_share("cloud_front", 0.33 if reduce_motion else front)
		_share("cloud_shadow", lerpf(0.30, 0.16, front))
		_share("rain", 0.0 if reduce_motion else lerpf(0.25, 1.0, front))
	var wet_step := roundi(float(sample.wetness) * 255.0)
	if wet_step != _wet_step or motion_changed:
		_wet_step = wet_step
		_share("wetness", float(wet_step) / 255.0)
	if is_instance_valid(water_material):
		if move_layers:
			water_material.set_shader_parameter("clock", sample.water_clock)
		if new_front:
			water_material.set_shader_parameter("front", 0.33 if reduce_motion else front)
	if is_instance_valid(cloud_material):
		if move_layers:
			var angle: float = sample.water_clock * 0.01
			var drift := Vector2(sin(angle),1.0-cos(angle)) * 0.32
			cloud_material.set_shader_parameter("drift", drift)
			_share("cloud_drift", drift)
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

extends RefCounted
## Presentation of one coastline before, during and after the tsunami.
## Progress is absolute so a cut or a skipped sequence never needs to simulate the surge.
const Island = preload("res://scripts/nacre_island.gd")
const ClearSky = preload("res://shaders/nacre_sunlit_sky.gdshader")
const LOW_OFFSET := Island.ORDINARY_TIDE_OFFSET
const OFFSHORE := 420.0
const INLAND := -228.0
const SUNNY := &"sunny"
const TYPHOON := &"typhoon"
const WAVE := &"wave"
const AFTERMATH := &"aftermath"

var phase: StringName = AFTERMATH
var progress := 0.0
var _world: Node3D
var _island: Node3D
var _sea: MeshInstance3D
var _light: DirectionalLight3D
var _air: Environment
var _water: ShaderMaterial
var _storm_sky: Material
var _day_sky: ShaderMaterial
var _storm_light_colour: Color
var _storm_light_rotation: Vector3
var _last_scenery_level := INF
var _last_damage := -1.0

func bind(world: Node3D) -> void:
	_world = world
	_island = world.get_node("NacreSubmergedCity")
	_sea = world.get_node("water")
	_water = _sea.material_override
	_light = world.get_node("StormLight")
	_air = world.get_node("environment").environment
	_storm_sky = _air.sky.sky_material
	_storm_light_rotation = _light.rotation
	_storm_light_colour = _light.light_color
	_day_sky = ShaderMaterial.new()
	_day_sky.shader = ClearSky
	_day_sky.set_shader_parameter("weather_field", _world.atmosphere.WEATHER_FIELD)
	# Vertex displacement reaches beyond the flat mesh's imported bounds.
	_sea.extra_cull_margin = 38.0

static func front_position(amount: float) -> float:
	return lerpf(OFFSHORE, INLAND, clampf(amount, 0.0, 1.0))

static func shell_height(point: Vector2, amount: float) -> float:
	# The same chart-space profile as the water vertex shader, without small ripples.
	var t := clampf(amount, 0.0, 1.0)
	var distance := point.y - front_position(t) - 8.0 * sin(point.x * 0.013) - 3.0 * sin(point.x * 0.043)
	var wake := smoothstep(-16.0, 23.0, distance) * smoothstep(0.0, 0.12, t)
	var strength := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.84, 1.0, t))
	var width := 17.0 if distance < 7.0 else 43.0
	var crest := exp(-pow((distance - 7.0) / width, 2.0)) * 21.0 * strength
	var waterline := lerpf(LOW_OFFSET, 0.0, wake) + crest
	return Island.SEA_Y + lerpf(waterline, 0.0, smoothstep(0.90, 1.0, t))

func set_phase(next: StringName, amount: float, reduced: bool) -> void:
	if next not in [SUNNY, TYPHOON, WAVE, AFTERMATH]:
		return
	var previous := phase
	phase = next
	progress = clampf(amount, 0.0, 1.0) if next == WAVE and is_finite(amount) else 0.0
	if previous != phase:
		var sunny := phase == SUNNY
		var sky := _day_sky if sunny else _storm_sky
		if _air.sky.sky_material != sky:
			_air.sky.sky_material = sky
		_world.atmosphere.visible = not sunny
		_light.light_color = Color("fff0cd") if sunny else _storm_light_colour
		_light.rotation = Basis.looking_at(-Vector3(-0.73, 0.19, -0.66), Vector3.UP).get_euler() if sunny else _storm_light_rotation
		_air.fog_light_color = Color("afd9e1") if sunny else _world.atmosphere.HORIZON_TINT
		_water.set_shader_parameter("sunlit", sunny)
		_water.set_shader_parameter("prologue_sea", phase != AFTERMATH)
		if phase == AFTERMATH:
			_island.set_harbour_waterline(0.0, 1.0)
			_last_scenery_level = INF
			_light.light_energy = 0.60
			_world.atmosphere.sample_world(_world.elapsed, _world.incident_stage, reduced)
			_air.fog_density = lerpf(_world.atmosphere.FOG_DENSITY, 0.0031, _world.atmosphere.snapshot().front)
			_world.maritime_signals.sample(_world.atmosphere.snapshot().weather_time, _world.atmosphere.wind_level(), reduced)
	if phase != AFTERMATH:
		sample_weather(_world.elapsed, reduced)

func sample_weather(clock: float, reduced: bool) -> void:
	var sunny := phase == SUNNY
	var t := progress if phase == WAVE else 0.0
	var cinematic_clock := 90.0 + (t * 12.0 if phase == WAVE else fmod(clock, 16.0))
	if sunny:
		_air.fog_density = 0.00032
		_light.light_energy = 1.65
		_water.set_shader_parameter("sun_clock", 0.0 if reduced else fmod(clock, TAU * 100.0))
	else:
		_world.atmosphere.sample_world(cinematic_clock, "intact", reduced)
		_air.fog_density = 0.00145
		_light.light_energy = 0.69
	_water.set_shader_parameter("wave_progress", t)
	_water.set_shader_parameter("wave_front_z", front_position(t))
	_water.set_shader_parameter("low_water_offset", LOW_OFFSET)
	var harbour_level := shell_height(Island.MARINA, t) - Island.SEA_Y
	var damage := smoothstep(0.48, 0.61, t)
	if not is_equal_approx(harbour_level, _last_scenery_level) or not is_equal_approx(damage, _last_damage):
		_island.set_harbour_waterline(harbour_level, damage)
		_last_scenery_level = harbour_level
		_last_damage = damage
	_world.maritime_signals.sample(clock if sunny else cinematic_clock, 0.12 if sunny else 0.84, reduced)
	for buoy: Node3D in _world.maritime_signals.buoys:
		buoy.position.y += shell_height(Vector2(buoy.position.x, buoy.position.z), t) - Island.SEA_Y

func snapshot() -> Dictionary:
	var t := progress if phase == WAVE else 0.0
	return {"phase": phase, "progress": progress, "front_z": front_position(t),
		"harbour_level": Island.SEA_Y if phase == AFTERMATH else shell_height(Island.MARINA, t)}

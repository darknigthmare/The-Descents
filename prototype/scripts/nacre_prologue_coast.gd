extends RefCounted
## Presentation of one coastline before, during and after the tsunami.
## Progress is absolute so a cut or a skipped sequence never needs to simulate the surge.
const Island = preload("res://scripts/nacre_island.gd")
const LOW_OFFSET := Island.ORDINARY_TIDE_OFFSET
# Maximum crest elevation relative to the water that covers the harbour before landfall.
const CREST_RISE := 96.0
const FRONT_WIDTH := 33.0
const BACK_WIDTH := 76.0
# Over the island shelf the swell stands up. Out at the ends it stays broad and lower.
const SHELF_EDGE := 225.0
const DEEP_WATER := 760.0
const OFF_SHELF_GAIN := 0.26
const OFFSHORE := 420.0
const INLAND := -228.0
const SunShafts := preload("res://scripts/sun_shafts.gd")
# Under thick cloud only a veil comes through the breaks.
const STORM_SCATTER := 0.012
const STORM_SHAFTS := 0.16
const FAIR_SHAFTS := 0.30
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
var _storm_light_colour: Color
var _storm_light_rotation: Vector3
var spray := preload("res://scripts/sea_spray.gd").new()
var shafts: MeshInstance3D
var _last_scenery_level := INF
var _last_damage := -1.0
var _last_wave_sample := -1.0

func bind(world: Node3D) -> void:
	_world = world
	_island = world.get_node("NacreSubmergedCity")
	_sea = world.get_node("water")
	_water = _sea.material_override
	_light = world.get_node("StormLight")
	_air = world.get_node("environment").environment
	_storm_light_rotation = _light.rotation
	_storm_light_colour = _light.light_color
	_air.fog_sun_scatter = STORM_SCATTER
	spray.build(_island)
	_world.add_child(spray)
	shafts = SunShafts.new(_light, STORM_SHAFTS)
	_world.add_child(shafts)
	# Vertex displacement reaches beyond the flat mesh's imported bounds.
	_sea.extra_cull_margin = CREST_RISE + 5.0
	_water.set_shader_parameter("surge_profile", Vector3(CREST_RISE, FRONT_WIDTH, BACK_WIDTH))
	_water.set_shader_parameter("shelf_profile", Vector3(SHELF_EDGE, DEEP_WATER, OFF_SHELF_GAIN))

static func front_position(amount: float) -> float:
	return lerpf(OFFSHORE, INLAND, clampf(amount, 0.0, 1.0))

static func shell_height(point: Vector2, amount: float) -> float:
	# The same chart-space profile as the water vertex shader, without small ripples.
	var t := clampf(amount, 0.0, 1.0)
	var distance := point.y - front_position(t) - 8.0 * sin(point.x * 0.013) - 3.0 * sin(point.x * 0.043)
	var wake := smoothstep(-16.0, 23.0, distance) * smoothstep(0.0, 0.12, t)
	var strength := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.84, 1.0, t))
	var width := FRONT_WIDTH if distance < 7.0 else BACK_WIDTH
	var shoaling := lerpf(1.0, OFF_SHELF_GAIN, smoothstep(SHELF_EDGE, DEEP_WATER, absf(point.x)))
	var crest := exp(-pow((distance - 7.0) / width, 2.0)) * strength * shoaling
	var waterline := lerpf(lerpf(LOW_OFFSET, 0.0, wake), LOW_OFFSET + CREST_RISE, crest)
	return Island.SEA_Y + lerpf(waterline, 0.0, smoothstep(0.90, 1.0, t))

func set_phase(next: StringName, amount: float, reduced: bool) -> void:
	if next not in [SUNNY, TYPHOON, WAVE, AFTERMATH]:
		return
	var previous := phase
	phase = next
	progress = clampf(amount, 0.0, 1.0) if next == WAVE and is_finite(amount) else 0.0
	if previous != phase:
		var sunny := phase == SUNNY
		_world.atmosphere.set_fair_weather(sunny)
		_light.light_color = Color("fff0cd") if sunny else _storm_light_colour
		_light.light_specular = 0.5 if sunny else 0.02
		_light.rotation = Basis.looking_at(-_world.atmosphere.FAIR_SUN, Vector3.UP).get_euler() if sunny else _storm_light_rotation
		_air.fog_sun_scatter = _world.atmosphere.FAIR_SCATTER if sunny else STORM_SCATTER
		shafts.strength = FAIR_SHAFTS if sunny else STORM_SHAFTS
		_water.set_shader_parameter("sunlit", sunny)
		_water.set_shader_parameter("prologue_sea", phase != AFTERMATH)
		if phase == AFTERMATH:
			_island.set_harbour_waterline(0.0, 1.0)
			_last_scenery_level = INF
			_last_wave_sample = -1.0
			_light.light_energy = 0.60
			_world.atmosphere.sample_world(_world.elapsed, _world.incident_stage, reduced)
			_air.fog_density = lerpf(_world.atmosphere.FOG_DENSITY, _world.atmosphere.SQUALL_FOG_DENSITY, _world.atmosphere.snapshot().front)
			_world.maritime_signals.sample(_world.atmosphere.snapshot().weather_time, _world.atmosphere.wind_level(), reduced)
	if phase != AFTERMATH:
		sample_weather(_world.elapsed, reduced)

func sample_weather(clock: float, reduced: bool) -> void:
	var sunny := phase == SUNNY
	spray.sample(sunny, true, 0.10 if sunny else 0.9, progress if phase == WAVE else -1.0, reduced)
	var t := progress if phase == WAVE else 0.0
	var cinematic_clock := 90.0 + (t * 12.0 if phase == WAVE else fmod(clock, 16.0))
	if sunny:
		_world.atmosphere.sample_fair_weather(clock, reduced)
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
	var moving_front := phase == WAVE and not is_equal_approx(t, _last_wave_sample)
	if moving_front or not is_equal_approx(harbour_level, _last_scenery_level) or not is_equal_approx(damage, _last_damage):
		var berth_level := _water_offset_at.bind(t) if phase == WAVE else Callable()
		_island.set_harbour_waterline(harbour_level, damage, berth_level)
		_last_wave_sample = t if phase == WAVE else -1.0
		_last_scenery_level = harbour_level
		_last_damage = damage
	_world.maritime_signals.sample(clock if sunny else cinematic_clock, 0.12 if sunny else 0.84, reduced)
	for buoy: Node3D in _world.maritime_signals.buoys:
		buoy.position.y += shell_height(Vector2(buoy.position.x, buoy.position.z), t) - Island.SEA_Y

func _water_offset_at(berth: Vector2, t: float) -> float:
	return shell_height(berth, t) - Island.SEA_Y

func snapshot() -> Dictionary:
	var t := progress if phase == WAVE else 0.0
	return {"phase": phase, "progress": progress, "front_z": front_position(t),
		"harbour_level": Island.SEA_Y if phase == AFTERMATH else shell_height(Island.MARINA, t)}

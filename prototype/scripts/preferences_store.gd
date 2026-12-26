extends RefCounted
class_name DescentPreferences

# Keep the legacy keys and file: existing installations migrate independently
# for every added setting, without touching a mission checkpoint.
const DEFAULTS: Dictionary = {
	"audio": true, "reduced_motion": false, "flashes": false, "startup_intro": true, "volumetric_clouds": true,
	"master_volume": 1.0, "mouse_sensitivity": 1.0, "field_of_view": 77.0, "invert_y": false, "difficulty": 1.0,
	"render_scale": 1.0,
	# The locker: indices into the lists of loadout.gd.
	"tool_fire_axe": 0.0, "tool_extinguisher": 0.0, "tool_halligan": 0.0, "tool_bolt_cutter": 0.0,
	"finish_fire_axe": 0.0, "finish_extinguisher": 0.0, "finish_halligan": 0.0, "finish_bolt_cutter": 0.0, "gloves": 0.0
}
const LEGACY_KEYS: Array[String] = ["audio", "reduced_motion", "flashes", "startup_intro"]
const LIMITS: Dictionary = {
	"master_volume": Vector2(0.0, 1.0),
	"mouse_sensitivity": Vector2(0.25, 2.5),
	"field_of_view": Vector2(65.0, 100.0),
	# Share of the window at which the 3D is drawn; the text stays sharp.
	"render_scale": Vector2(0.5, 1.0),
	"tool_fire_axe": Vector2(0, 2), "tool_extinguisher": Vector2(0, 2), "tool_halligan": Vector2(0, 2), "tool_bolt_cutter": Vector2(0, 2),
	"finish_fire_axe": Vector2(0, 12), "finish_extinguisher": Vector2(0, 12), "finish_halligan": Vector2(0, 12), "finish_bolt_cutter": Vector2(0, 12), "gloves": Vector2(0, 8),
	# Accompanied, reference, pressure: damage and warning times, never content.
	"difficulty": Vector2(0.0, 2.0)
}
const FILE: String = "user://preferences.cfg"

static func valid_value(setting: String, value: Variant) -> bool:
	if not DEFAULTS.has(setting):
		return false
	if typeof(DEFAULTS[setting]) == TYPE_BOOL:
		return typeof(value) == TYPE_BOOL
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return false
	var number: float = float(value)
	var limits: Vector2 = LIMITS[setting]
	return is_finite(number) and number >= limits.x and number <= limits.y

static func normalize(settings: Dictionary) -> Dictionary:
	var result: Dictionary = DEFAULTS.duplicate()
	for key: String in DEFAULTS:
		var value: Variant = settings.get(key, DEFAULTS[key])
		if typeof(DEFAULTS[key]) == TYPE_BOOL:
			if typeof(value) == TYPE_BOOL:
				result[key] = value
		elif typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
			var number: float = float(value)
			if is_finite(number):
				var limits: Vector2 = LIMITS[key]
				result[key] = clampf(number, limits.x, limits.y)
	return result

static func load_settings(path: String = FILE) -> Dictionary:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return DEFAULTS.duplicate()
	var settings: Dictionary = {}
	for key: String in DEFAULTS:
		settings[key] = config.get_value("comfort", key, DEFAULTS[key])
	return normalize(settings)

static func save_settings(settings: Dictionary, path: String = FILE) -> Error:
	# Accept complete v0.4/v0.5 callers; absent new keys acquire safe defaults.
	# Invalid supplied values never replace a previously valid file.
	for key: String in LEGACY_KEYS:
		if not settings.has(key) or not valid_value(key, settings[key]):
			return ERR_INVALID_DATA
	for key: String in DEFAULTS:
		if settings.has(key) and not valid_value(key, settings[key]):
			return ERR_INVALID_DATA
	var clean: Dictionary = normalize(settings)
	var config: ConfigFile = ConfigFile.new()
	for key: String in DEFAULTS:
		config.set_value("comfort", key, clean[key])
	var temp: String = path + ".tmp"
	var error: Error = config.save(temp)
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))

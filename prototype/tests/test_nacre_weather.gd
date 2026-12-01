extends SceneTree

const Atmosphere = preload("res://scripts/maritime_atmosphere.gd")
const WATER_SHADER = preload("res://shaders/water.gdshader")
var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: errors.append(description)

func _run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	scene.position = Vector3(12.0,48.0,0.0)
	var environment_node := WorldEnvironment.new()
	environment_node.name = "environment"
	environment_node.environment = Environment.new()
	environment_node.environment.sky = Sky.new()
	var sky := environment_node.environment.sky
	scene.add_child(environment_node)
	var water := MeshInstance3D.new()
	water.mesh = PlaneMesh.new()
	water.mesh.size = Vector2(6400.0,6400.0)
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	water.name = "water"
	water.position.y = preload("res://scripts/nacre_island.gd").SEA_Y
	scene.add_child(water)
	var weather := Atmosphere.new()
	scene.add_child(weather)
	weather.build(scene)
	var count := weather.get_child_count()
	_check(weather.sky_material.get_shader_parameter("has_panorama") == true and
		is_instance_valid(weather.sky_material.get_shader_parameter("panorama")), "The authored storm panorama must load in the running scene.")
	_check(weather.air.sky == sky, "The moving base must preserve the precomputed main sky.")
	_check(count == 11 and weather.has_node("PlafondDuGrain"), "Weather requires two rain batches, eight veils and one cloud sheet.")
	_check(weather.cloud_material.get_shader_parameter("weather_field") == Atmosphere.WEATHER_FIELD, "The low cloud texture is absent.")
	_check(material.get_shader_parameter("weather_field") == Atmosphere.WEATHER_FIELD, "Water lacks the shared foam field.")
	_check(material.get_shader_parameter("half_extent") == Vector2(3200.0,3200.0), "The ocean lost its original finite extent.")
	for t: float in [0.0,12.0,27.99]:
		weather.sample_world(t,"intact",false)
		_check(weather.snapshot().weather_label == "Accalmie sur Nacre" and weather.snapshot().front == 0.0, "Approach no longer has a clear weather window.")
	var clear_visibility := weather.air.fog_density
	var clear_wind := weather.wind_level()
	weather.sample_world(60.0,"intact",false)
	_check(weather.snapshot().weather_label == "Front en approche", "Cloud bank arrival has no intermediate state.")
	weather.sample_world(96.0,"intact",false)
	var peak := weather.snapshot()
	var peak_drift: Vector2 = weather.cloud_material.get_shader_parameter("drift")
	_check(peak.weather_label == "Grain sur la côte" and peak.front > 0.99, "The offshore squall never arrives.")
	_check(weather.wind_level() > clear_wind + 0.50 and weather.air.fog_density > clear_visibility, "Precipitation and visibility are unrelated to the front.")
	_check((material.get_shader_parameter("front") as float) > 0.99 and peak_drift.length() > 0.05, "Water or clouds ignore the squall.")
	_check((weather.rain_layers[0].material_override.get_shader_parameter("opacity") as float) > 0.4, "Near rain does not thicken.")
	weather.sample_world(165.0,"aftermath",false)
	_check(weather.snapshot().weather_label == "Éclaircie sur la rade", "The post-front clearing is absent.")
	weather.sample_world(96.0,"aftermath",false)
	_check(weather.snapshot() == peak, "A seismic stage changed the atmospheric clock.")
	weather.set_mission_offset(71.0)
	weather.sample_world(25.0,"aftermath",false)
	var resume := weather.snapshot()
	_check(resume.weather_time == 96.0 and resume.front == peak.front and resume.water_clock == peak.water_clock and weather.cloud_material.get_shader_parameter("drift") == peak_drift, "Checkpoint reload and chapter handoff must reproduce weather.")
	weather.sample_world(25.0,"aftermath",true)
	_check(weather.snapshot().weather_time == 96.0 and weather.snapshot().front == peak.front, "Comfort settings accidentally rewound the weather state.")
	_check(weather.cloud_material.get_shader_parameter("drift") == Vector2.ZERO and (material.get_shader_parameter("clock") as float) == 0.0 and not weather.rain_layers[0].visible, "Reduced motion still moves clouds, crests or rain.")
	weather.sample_world(55.0,"aftermath",true)
	_check(is_equal_approx(material.get_shader_parameter("front"),0.33) and is_equal_approx(weather.cloud_material.get_shader_parameter("geometry_front"),0.33) and weather.cloud_material.get_shader_parameter("drift") == Vector2.ZERO, "The static sea or cloud UVs move at reduced motion.")
	var columns_clear := true
	for band in range(2):
		for i in range(weather.rain_layers[band].multimesh.instance_count):
			var point := Atmosphere.rain_column(i,band)
			columns_clear = columns_clear and not Rect2(5.0,-21.5,56.5,31.0).has_point(Vector2(point.x,point.z))
			var shifted := scene.to_global(point)
			columns_clear = columns_clear and not Rect2(-24,-24,48,48).grow(1.0).has_point(Vector2(shifted.x,shifted.z))
	_check(columns_clear,"A rain column entered the translated floor or Hespérie’s swept envelope.")
	weather.set_mission_offset(0.0)
	weather.sample_world(96.0 + Atmosphere.CYCLE_SECONDS,"intact",false)
	_check(weather.get_child_count() == count and weather.snapshot().front == peak.front, "The repeating weather front accumulates scene nodes or loses its peak.")
	scene.free()
	for message in errors: push_error(message)
	print(("PASS" if errors.is_empty() else "FAIL") + " Nacre weather: %d checks; approach, offshore squall, clearing, pause-safe materials, restored clock, translated dry interiors and tilted tower." % checks)
	quit(0 if errors.is_empty() else 1)

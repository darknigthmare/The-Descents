extends SceneTree
## One sky drives clouds, shadows, wet surfaces and daylight. The rendering
## budget must never hide something the player can read or reach.
const World = preload("res://scripts/world_builder.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const Island = preload("res://scripts/nacre_island.gd")
const Budget = preload("res://scripts/detail_budget.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	world.build(271104, Generator.generate(271104), true, true, true)
	world.set_process(false)
	world.set_reduced_motion(false)
	var weather := world.atmosphere
	var island := world.get_node("NacreSubmergedCity")
	var surfaces: Array = island.weather_surfaces() + [weather.water_material, world.roof_surface]
	world.elapsed = 96.0
	world._process(0.0)
	var drift: Vector2 = weather.cloud_material.get_shader_parameter("drift")
	for surface: ShaderMaterial in surfaces:
		_check(surface.get_shader_parameter("cloud_drift") == drift and surface.get_shader_parameter("cloud_front") == weather.cloud_material.get_shader_parameter("geometry_front"), "A shadow left the cloud that casts it.")
		_check(is_equal_approx(surface.get_shader_parameter("wetness"), 1.0), "A surface stays dry under the squall.")
	_check(world.get_node("StormLight").light_energy < 0.45, "The squall does not dim daylight.")
	world.elapsed = 5.0
	world._process(0.0)
	_check(is_equal_approx(world.get_node("StormLight").light_energy, 0.60) and world.roof_surface.get_shader_parameter("wetness") < 0.3, "Daylight or dry ground does not return with the lull.")
	# The lightning setting reaches the cloud volume.
	world.elapsed = 24.45
	world.set_lightning_enabled(false)
	world._process(0.0)
	_check(float(weather._flash) == 0.0, "Clouds flash against the comfort setting.")
	world.set_lightning_enabled(true)
	world._process(0.0)
	_check(float(weather.cloud_material.get_shader_parameter("flash")) > 0.5, "Lightning does not light the clouds.")
	world.set_lightning_enabled(false)
	world._process(0.0)
	# Fair and storm skies exchange every shared parameter, in both directions.
	world.sample_prologue_coast(&"sunny")
	_check(weather.fair_deck.visible and world.roof_surface.get_shader_parameter("rain") == 0.0 and world.roof_surface.get_shader_parameter("wetness") == 0.0, "It rains under the summer sky.")
	_check(weather.water_material.get_shader_parameter("haze_tint") == weather.air.fog_light_color, "The sea and sky meet with different colours.")
	weather.set_volumetric_clouds(false)
	_check(not weather.fair_deck.visible and weather.fair_sky_material.get_shader_parameter("flat_clouds"), "The light option leaves an empty or costly sky.")
	weather.set_volumetric_clouds(true)
	world.sample_prologue_coast(&"aftermath")
	_check(not weather.fair_deck.visible and weather.visible and world.roof_surface.get_shader_parameter("wetness") > 0.0, "The storm sky is not restored.")
	_check(weather.water_material.get_shader_parameter("haze_tint") == weather.air.fog_light_color, "The storm sea keeps the summer haze.")
	# The sea reads its depth, wash and reflections from the same survey as the island.
	var water: ShaderMaterial = weather.water_material
	var area: Vector4 = water.get_shader_parameter("harbour_area")
	var chart: Image = island.harbour_chart.get_image()
	var texel := Vector2(area.z / chart.get_width(), area.w / chart.get_height())
	var worst := 0.0
	for place: Vector2 in [Vector2(-155, -80), Vector2(-60, 75), Vector2(0, 130), Vector2(170, 25), Vector2(-300, -225)]:
		var cell := Vector2i(((place - Vector2(area.x, area.y)) / texel).floor())
		var centre := Vector2(area.x, area.y) + (Vector2(cell) + Vector2.ONE * 0.5) * texel
		worst = maxf(worst, absf(chart.get_pixelv(cell).r - Island.ground_height(centre)))
	_check(worst < 0.3, "The sea bed differs from the relief by %.2f m." % worst)
	var quay := Vector2i(((Vector2(-48, 34) - Vector2(area.x, area.y)) / texel).floor())
	_check(chart.get_pixelv(quay).g > 0.0 and chart.get_pixelv(quay).g < 6.0, "Foam does not find the foot of the tower.")
	_check(chart.get_pixel(0, 0).g == Island.WALL_REACH, "Open water is marked as a wall.")
	var tops: PackedVector3Array = water.get_shader_parameter("tower_centre")
	var halves: PackedVector3Array = water.get_shader_parameter("tower_half")
	_check(tops.size() == 13 and is_equal_approx(tops[5].y + halves[5].y, Island.Dimensions.ROOF_Y), "The reflected towers do not match the survey.")
	# The reflected upper part must follow the drawn one after the lean.
	var first: int = water.get_shader_parameter("leaning_from")
	var crown := Vector3(tops[12].x, tops[12].y + halves[12].y, tops[12].z)
	var pose: Transform3D = water.get_shader_parameter("twin_pose")
	_check(first < 12 and (pose.affine_inverse() * crown).distance_to(world.twin_tower.transform * crown) < 0.05, "Hesperie's reflection does not lean with the tower.")
	_check(is_equal_approx(crown.y + Island.Dimensions.HESPERIE_HINGE.y, Island.Dimensions.ROOF_Y), "The reflected crown misses the roof line.")
	_check(water.render_priority > weather.cloud_material.render_priority and water.render_priority < 0, "The transparent sea is drawn in front of rain or behind the clouds.")
	# Fittings are grounded: one soft shadow batch per room, just above the floor.
	var fittings = load("res://scripts/fixture_batches.gd").new()
	var grounded := 0
	for batch: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		grounded += int(batch.material_override == fittings._contact)
	_check(grounded >= 40, "Only %d furnished areas have contact shadows." % grounded)
	var contacts: Array[Transform3D] = []
	fittings._ground(Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(3, 0.5, 4)), contacts)
	fittings._ground(Transform3D(Basis.from_scale(Vector3(2, 0.1, 1)), Vector3(3, 5.0, 4)), contacts)
	fittings._ground(Transform3D(Basis.from_scale(Vector3(2, 0.02, 1)), Vector3(3, 0.01, 4)), contacts)
	_check(contacts.size() == 1 and is_equal_approx(contacts[0].origin.y, 0.034) and is_equal_approx(contacts[0].basis.x.length(), 2.9), "Ceilings or rugs cast contact shadows, or furniture does not.")
	var cushion: ArrayMesh = fittings._rounded_cube(0.09)
	var points: PackedVector3Array = cushion.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = cushion.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var inward := 0
	for i in points.size():
		inward += int(points[i].dot(facing[i]) <= 0.0)
	_check(cushion.get_aabb().is_equal_approx(AABB(Vector3.ONE * -0.5, Vector3.ONE)) and inward == 0, "Upholstery no longer fills its collision box or is inside out.")
	# Plain finishes keep their colour within ten percent.
	var wear: Image = (world.materials.cream as StandardMaterial3D).albedo_texture.get_image()
	var darkest := 1.0
	for i in 256:
		darkest = minf(darkest, wear.get_pixel(i, (i * 37) % 256).r)
	_check(darkest > 0.89, "Wear repaints the plain finishes: %.2f." % darkest)
	# Level of detail: conservative distances, and occluders inside solid boxes.
	var ranged := 0
	var occluders := 0
	for node: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if node.visibility_range_end > 0.0:
			ranged += 1
			if node.visibility_range_end < Budget.NEAREST_CUTOFF:
				failures.append("Prop hidden within reach: " + str(world.get_path_to(node)))
	for node: OccluderInstance3D in world.find_children("*", "OccluderInstance3D", true, false):
		occluders += 1
		var wall: MeshInstance3D = node.get_parent()
		var inner: Vector3 = (node.occluder as BoxOccluder3D).size
		var outer: Vector3 = (wall.mesh as BoxMesh).size
		if inner.x > outer.x or inner.y > outer.y or inner.z > outer.z or world.twin_tower.is_ancestor_of(node):
			failures.append("Occluder outside a fixed solid: " + str(world.get_path_to(node)))
	var endless := 0
	for batch: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		if world.get_path_to(batch).get_name(0).begins_with("Floor") and batch.visibility_range_end == 0.0:
			endless += 1
	_check(endless == 0, "Furniture batches are still drawn from the approach flight: %d." % endless)
	_check(ranged > 3000, "Interior details have no distance budget.")
	_check(occluders > 60, "Storeys do not hide each other.")
	print("ranged=%d occluders=%d" % [ranged, occluders])
	world.free()
	for failure in failures:
		push_error(failure)
	print(("PASS" if failures.is_empty() else "FAIL") + " outdoor rendering: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

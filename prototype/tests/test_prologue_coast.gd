extends SceneTree

const World = preload("res://scripts/world_builder.gd")
const Coast = preload("res://scripts/nacre_prologue_coast.gd")
const Island = preload("res://scripts/nacre_island.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures.append(title)
		push_error(title)

func _run() -> void:
	_exercise()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	print(("PASS" if failures.is_empty() else "FAIL") + " prologue coast: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

func _exercise() -> void:
	var world := World.new()
	root.add_child(world)
	world.build(271104, [])
	world.set_process(false)
	var coast := world.prologue_coast
	var island := world.get_node("NacreSubmergedCity")
	var sea: ShaderMaterial = world.get_node("water").material_override
	var air: Environment = world.get_node("environment").environment
	var storm_sky := air.sky.sky_material
	var sun: DirectionalLight3D = world.get_node("StormLight")
	var restore_light := sun.rotation
	var presea := Island.SEA_Y + Coast.LOW_OFFSET
	check(coast.phase == &"aftermath", "Gameplay and restored missions start with the existing flood datum.")
	world.sample_prologue_coast(&"sunny")
	check(is_equal_approx(Coast.shell_height(Vector2(0,900),0.0),presea), "The water offshore starts at the same ordinary tide as the marina.")
	check(not world.atmosphere.visible and sun.light_energy > 1.5 and air.sky.sky_material != storm_sky, "The sunny sequence replaces the cloud bank and rain with daylight.")
	check(sea.get_shader_parameter("sunlit") == true and air.fog_density < 0.0005, "Clear marine light opens the far shore.")
	for point: Vector2 in [Vector2(-114,-13), Vector2(-72,-54), Vector2(35,-75),Vector2(115,-19), Vector2(142,53), Vector2(4,116)]:
		check(Island.ground_height(point) > presea, "The pre-disaster streets of this district stay above ordinary tide: "+str(point))
	for point: Vector2 in [Island.MARINA, Vector2(-19.2,89), Vector2(-98,78), Vector2(-69,92)]:
		check(Island.ground_height(point) < presea - 2.0, "Harbour draught before the flood: "+str(point))
	for buoy: Node3D in world.maritime_signals.buoys:
		check(absf(buoy.position.y - presea) < 0.8, "The channel marks follow the pre-disaster water.")
	check(island._tide_parts.size() > 25, "Floating pontoons, boats and their superstructures have both tide poses.")
	var terrace: Dictionary = {}
	var hull: Dictionary = {}
	for part: Dictionary in island._tide_parts:
		if part.group == "Maconnerie" and part.flooded.origin.is_equal_approx(Vector3(-46.2, Island.SEA_Y + 0.1, 40)):
			terrace = part
		if part.group == "Coques" and hull.is_empty():
			hull = part
	check(not terrace.is_empty() and terrace.fixed and terrace.low.basis.y.normalized().is_equal_approx(Vector3.UP) and is_equal_approx(terrace.low.origin.y, Island.SEA_Y + 2.1), "The intact promenade slab is level with its neighbours before impact.")
	check(not hull.is_empty() and not hull.fixed and hull.low.basis.y.normalized().is_equal_approx(Vector3.UP) and not hull.flooded.basis.y.normalized().is_equal_approx(Vector3.UP), "A moored boat rides level at ordinary tide and lists after the impact.")
	world.hide_roof_deployment()
	check(not world.helicopters[0].visible and not world.bravo_members[0].visible, "The island is seen before the rescuers arrive.")
	world.sample_prologue_coast(&"typhoon")
	check(world.atmosphere.visible and air.sky.sky_material == storm_sky and is_equal_approx(coast.snapshot().harbour_level, presea), "The typhoon darkens an island that has yet to flood.")
	var profile: Vector3 = sea.get_shader_parameter("surge_profile")
	check(is_equal_approx(profile.x, Coast.CREST_RISE) and is_equal_approx(profile.y, Coast.FRONT_WIDTH) and is_equal_approx(profile.z, Coast.BACK_WIDTH), "Rendered water and floating boats must use the same measured wave profile.")
	check(world.get_node("water").extra_cull_margin > Coast.CREST_RISE, "The enlarged travelling crest can leave the sea mesh bounds.")
	for t: float in [0.28, 0.47, 0.65]:
		for x: float in [-150.0, 0.0, 120.0]:
			var crest_z := Coast.front_position(t) + 8.0 * sin(x * 0.013) + 3.0 * sin(x * 0.043) + 7.0
			var elevation := Coast.shell_height(Vector2(x, crest_z),t)
			check(absf(elevation - presea - 96.0) < 0.01, "The incoming crest should rise 96 metres above the undisturbed sea at every cross-section.")
	var ocean_x := Coast.DEEP_WATER + 50.0
	var ocean_z := Coast.front_position(0.47) + 8.0 * sin(ocean_x * 0.013) + 3.0 * sin(ocean_x * 0.043) + 7.0
	check(Coast.shell_height(Vector2(ocean_x, ocean_z),0.47) - presea < 40.0, "The full-height breaking face belongs to the island shelf.")
	world.sample_prologue_coast(&"wave", 0.42)
	check(coast.snapshot().front_z > 120.0 and coast.snapshot().front_z < 170.0, "At landfall the front reaches the southern shore.")
	check(Coast.shell_height(Vector2(0, 150), 0.42) - Coast.shell_height(Vector2(0, 70), 0.42) > 15.0, "The advancing wave has a raised crest and unfilled streets ahead.")
	check(Coast.shell_height(Vector2(0, 230), 0.42) > Island.SEA_Y - 0.1, "Inundation remains behind the first crest.")
	world.sample_prologue_coast(&"wave", 0.56)
	var berths: Dictionary[Vector2, float] = {}
	for part: Dictionary in island._tide_parts:
		if part.fixed or berths.has(part.berth):
			continue
		var expected := Coast.shell_height(part.berth, 0.56) - Island.SEA_Y
		berths[part.berth] = expected
		var damage := smoothstep(0.48, 0.61, 0.56)
		var resting: Transform3D = part.low.interpolate_with(part.flooded,damage)
		var observed: Transform3D = part.batch.get_instance_transform(part.index)
		if DisplayServer.get_name() != "headless":
			check(absf(observed.origin.y - resting.origin.y - expected) < 0.01, "Each floating craft must follow the water height at its own berth.")
	var levels: Array = berths.values()
	check(berths.size() > 4 and float(levels.max()) - float(levels.min()) > 25.0, "The rising wall reaches separate berths at visibly different times.")
	world.sample_prologue_coast(&"wave", 0.72)
	var later: Dictionary = coast.snapshot()
	check(later.front_z < 0.0 and later.harbour_level > presea + 8.5, "The front now crosses the towers and the marina has flooded.")
	world.sample_prologue_coast(&"wave", 0.42)
	check(is_equal_approx(coast.snapshot().front_z, Coast.front_position(0.42)), "Seeking back in the cinematic reinstates the same coastal state.")
	world.set_reduced_motion(true)
	world.sample_prologue_coast(&"wave", 0.56)
	check(sea.get_shader_parameter("clock") == 0.0 and not world.atmosphere.rain_layers[0].visible, "Reduced motion keeps the narrative water rise and stills the decorative rain and chop.")
	world.sample_prologue_coast(&"wave", 1.0)
	check(is_equal_approx(coast.snapshot().harbour_level, Island.SEA_Y), "The surge recedes to mission sea level.")
	world.sample_prologue_coast(&"aftermath")
	world.restore_arrival_staging()
	check(coast.phase == &"aftermath" and not sea.get_shader_parameter("prologue_sea") and not sea.get_shader_parameter("sunlit"), "Hand-off releases the cinematic water material controls.")
	check(world.helicopters[0].visible and world.bravo_members[0].visible and sun.rotation.is_equal_approx(restore_light), "Both teams and normal lighting are restored.")
	world.sample_prologue_coast(&"sunny")
	world.sample_prologue_coast(&"aftermath")
	check(is_equal_approx(world.maritime_signals.buoys[0].position.y, Island.SEA_Y), "Skipping from an unplayed island restores the actual buoy transform.")
	_spray_and_shafts(world, coast, island, air, sun)
	check(world.incident_stage == "intact", "The later collapse of Hespérie remains untriggered.")
	world.free()

func _spray_and_shafts(world: Node3D, coast: RefCounted, island: Node3D, air: Environment, sun: DirectionalLight3D) -> void:
	var spray: Node3D = coast.spray
	for tide in 2:
		var level: float = Island.SEA_Y + [Island.ORDINARY_TIDE_OFFSET, 0.0][tide]
		var line: Array = spray.shoreline(island, level)
		check(line[0].size() > 60 and line[0].size() == line[1].size(), "Spray needs a shore at tide %d." % tide)
		for i in line[0].size():
			if line[0][i].y != level or line[1][i].y < 0.5 or not spray.shores[tide].visibility_aabb.has_point(line[0][i]):
				check(false, "Spray leaves the waterline at %s." % line[0][i])
				break
	world.set_reduced_motion(false)
	var on := func() -> Array: return [spray.shores[0].emitting, spray.shores[1].emitting, spray.crest.emitting]
	for state: Array in [[&"sunny", 0.0, [false, false, false]], [&"typhoon", 0.8, [true, false, false]], [&"wave", 0.5, [false, true, true]]]:
		world.sample_prologue_coast(state[0], state[1])
		if state[0] != &"wave":
			check(on.call() == state[2], "Spray in %s: %s." % [state[0], on.call()])
		else:
			check(spray.crest.emitting and not spray.shores[0].emitting and absf(spray.crest.position.z - Coast.front_position(0.5)) < 4.0, "The crest spray leaves the wave.")
	world.set_reduced_motion(true)
	world.sample_prologue_coast(&"wave", 0.5)
	check(on.call() == [false, false, false], "Reduced motion keeps the spray flying.")
	world.sample_prologue_coast(&"sunny")
	check(air.fog_sun_scatter > 0.0 and coast.shafts.strength > 0.0, "Sunlight no longer scatters in the air.")
	var eye := Camera3D.new()
	world.add_child(eye)
	eye.current = true
	for way in [1.0, -1.0]:
		eye.look_at_from_position(Vector3(900, 0, 900), Vector3(900, 0, 900) + sun.global_basis.z * way)
		coast.shafts._process(0.0)
		check(coast.shafts.visible == (way > 0.0), "Beams must be paid for only when facing the sun.")
		check(way < 0.0 or coast.shafts.global_position.is_equal_approx(eye.global_position), "The beams stay behind and the draw budget hides them.")
	eye.free()
	world.sample_prologue_coast(&"aftermath")

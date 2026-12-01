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
	world.sample_prologue_coast(&"wave", 0.42)
	check(coast.snapshot().front_z > 120.0 and coast.snapshot().front_z < 170.0, "At landfall the front reaches the southern shore.")
	check(Coast.shell_height(Vector2(0, 150), 0.42) - Coast.shell_height(Vector2(0, 70), 0.42) > 15.0, "The advancing wave has a raised crest and unfilled streets ahead.")
	check(Coast.shell_height(Vector2(0, 230), 0.42) > Island.SEA_Y - 0.1, "Inundation remains behind the first crest.")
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
	check(world.incident_stage == "intact", "The later collapse of Hespérie remains untriggered.")
	world.free()
	print(("PASS" if failures.is_empty() else "FAIL") + " prologue coast: %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

extends Node3D
class_name DescentWorld

const Presentation = preload("res://scripts/presentation_geometry.gd")
const Island = preload("res://scripts/nacre_island.gd")
const PrologueCoast = preload("res://scripts/nacre_prologue_coast.gd")
const TowerDamage = preload("res://scripts/tower_damage.gd")
var tsunami_damage: TowerDamage
const TowerExterior = preload("res://scripts/tower_exterior.gd")
const CoastalSignals = preload("res://scripts/coastal_signals.gd")
var maritime_signals: Node3D
var prologue_coast := PrologueCoast.new()
const Ocean = preload("res://scripts/nacre_water_surface.gd")
const Atmosphere = preload("res://scripts/maritime_atmosphere.gd")
const Belvedere = preload("res://scripts/belvedere.gd")
const FloorWing = preload("res://scripts/floor_wing.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const RoofDetails = preload("res://scripts/roof_details.gd")
const Routes = preload("res://scripts/route_catalog.gd")
const ContinuationPresentation = preload("res://scripts/continuation_presentation.gd")
const CommercePresentation = preload("res://scripts/commerce_presentation.gd")
const ResidentialPresentation = preload("res://scripts/residential_presentation.gd")
const DetailBudget = preload("res://scripts/detail_budget.gd")
const CinematicLighting = preload("res://scripts/cinematic_lighting.gd")
const SurfaceMaterials = preload("res://scripts/surface_materials.gd")
var lighting: Node
var surface_library: RefCounted = SurfaceMaterials.new()
var requested_lighting_profile: String = "auto"
var affected_practicals: Array[SpotLight3D] = []
var atmosphere: Node3D
var roof_surface: ShaderMaterial
var reduced_motion: bool = true
var continuation_enabled: bool = false
var continuation_visuals: Node3D
var continuation_access_cover: MeshInstance3D
var commerce_enabled: bool = false
var commerce_visuals: Node3D
var residential_enabled: bool = false
var residential_visuals: Node3D

## Self-contained, modular 3D greybox. Metres are the world unit.
## All gameplay corridors and interaction sockets remain outside prop jitter.

var materials: Dictionary = {}
var interactables: Array[Node3D] = []
var floor_heights: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var rain: MultiMeshInstance3D
var rain_origin: Vector3 = Vector3.ZERO
var elapsed: float = 0.0
var specs_by_floor: Dictionary = {}
var lightning_enabled: bool = false
# The incident is sampled from a persistent director, never advanced by a Tween.
var incident_stage: String = "intact"
var incident_player_position: Vector3 = Vector3.INF
var twin_tower: Node3D
var hesperie_sign: Label3D
var twin_origin: Vector3 = TowerExterior.Dimensions.HESPERIE_HINGE
var helicopters: Array[Node3D] = []
var rotors: Array[Node3D] = []
var helicopter_origins: Array[Vector3] = []
var alpha_roof_members: Array[Node3D] = []
var alpha_roof_origins: Array[Vector3] = []
var arrival_wash: Array[MeshInstance3D] = []
var incident_damage: Array[Node3D] = []
var breakable_glass: Array[MeshInstance3D] = []
var crack_group: Node3D
var impact_fragments: Array[MeshInstance3D] = []
var fragment_origins: Array[Vector3] = []
var dust_group: Node3D
# Cosmetic settling is independent of the stable persistent incident clock.
var aftermath_dust_elapsed: float = 10.0
const AFTERMATH_DUST_DURATION: float = 10.0
var emergency_group: Node3D
var broken_connection: Node3D
var bravo_gallery: Node3D
var bravo_members: Array[Node3D] = []
var bravo_member_origins: Array[Vector3] = []
var bravo_roof_team: Node3D
var bravo_roof_members: Array[Node3D] = []
var bravo_roof_origins: Array[Vector3] = []
var roof_rescued_people: Dictionary = {}
var roof_medical_group: Node3D
var roof_medical_sign: Label3D
var route_obstacle: MeshInstance3D
var route_obstacle_body: StaticBody3D
var route_obstacle_activated: bool = false
var route_markers: Node3D
var affected_lights: Array[OmniLight3D] = []
var observation_position: Vector3 = Vector3(9.8, 30.06, 0)
var twin_view_target: Vector3 = Vector3(34.1, 33.0, -2.5)
const FINAL_LEAN: float = 7.2
const FINAL_SETTLEMENT: Vector3 = Vector3(-0.8, -1.8, 0.2)

func build(seed_value: int, floor_specs: Array, enable_continuation: bool = false, enable_commerce: bool = false, enable_residential: bool = false) -> Dictionary:
	continuation_enabled = enable_continuation
	commerce_enabled = enable_commerce and enable_continuation
	residential_enabled = enable_residential and commerce_enabled
	rng.seed = seed_value
	_make_materials()
	_build_environment()
	_build_city()
	_build_twin_tower()
	TowerExterior.add_aube(self, 17 if residential_enabled else (20 if commerce_enabled else (23 if continuation_enabled else 25)))
	for item in floor_specs:
		if item is Dictionary:
			var number: int = int(item.get("number", item.get("floor", 0)))
			specs_by_floor[number] = item
	for number in [30, 29, 28, 27, 26, 25]:
		floor_heights[number] = float(number - 24) * 6.0
		_build_floor(number, specs_by_floor.get(number, {}))
	if continuation_enabled:
		for number: int in [24, 23]:
			floor_heights[number] = Routes.floor_height(number)
			specs_by_floor[number] = {"number": number, "name": "Centre de congrès" if number == 24 else "Exposition Histoire de Nacre", "hazard": "none", "survivor": false, "evidence": false, "supplies": false, "anomaly": "none"}
			_build_floor(number, specs_by_floor[number])
	if commerce_enabled:
		for number: int in [22, 21, 20]:
			floor_heights[number] = Routes.floor_height(number)
			specs_by_floor[number] = {"number": number, "name": {22: "Galerie des Alizés", 21: "Cuisines de service", 20: "Refuge des équipes"}[number], "hazard": "none"}
			_build_floor(number, specs_by_floor[number])
	if residential_enabled:
		for number: int in [19, 18, 17]:
			floor_heights[number] = Routes.floor_height(number)
			specs_by_floor[number] = {"number": number, "name": {19: "Résidences hautes", 18: "Duplex et services", 17: "Télécommunications"}[number], "hazard": "none"}
			_build_floor(number, specs_by_floor[number])
	var roof: Dictionary = _build_roof()
	_build_vertical_routes()
	if continuation_enabled:
		continuation_visuals = ContinuationPresentation.new()
		add_child(continuation_visuals)
		continuation_visuals.build(self)
		set_continuation_state({"phase": "dormant", "escort_state": "waiting"})
	if commerce_enabled:
		commerce_visuals = CommercePresentation.new()
		add_child(commerce_visuals)
		commerce_visuals.build(self)
	if residential_enabled:
		residential_visuals = ResidentialPresentation.new()
		add_child(residential_visuals)
		residential_visuals.build(self)
	_build_arrival_wash()
	_build_rain()
	maritime_signals = CoastalSignals.new()
	add_child(maritime_signals)
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.build(self)
	atmosphere.add_weather_surface(roof_surface)
	atmosphere.sample_world(elapsed, incident_stage, reduced_motion)
	prologue_coast.bind(self)
	_build_incident_effects()
	tsunami_damage = TowerDamage.new()
	add_child(tsunami_damage)
	tsunami_damage.build(self)
	_finalize_lighting_geometry()
	DetailBudget.apply(self)
	apply_incident("intact", 0.0)
	set_rescued_people([])
	return {
		"interactables": interactables,
		"helicopter": roof["helicopter"],
		"rotor": roof["rotor"],
		"helicopters": helicopters,
		"rotors": rotors,
		"helicopter_origins": helicopter_origins,
		"observation_position": observation_position,
		"twin_view_target": twin_view_target,
		"twin_tower": twin_tower,
		"route_obstacle": route_obstacle,
		"detour_waypoints": [Vector3(4.7, 24.06, -2), Vector3(4.7, 24.06, -5.2), Vector3(7, 24.06, -6)],
		"rope_top": Vector3(0, 45, 0),
		"roof_spawn": Vector3(7, 42.2, 7),
		"floor_y": floor_heights,
		"sea_level": Island.SEA_Y,
		"specs": specs_by_floor,
		"routes": Routes.all_routes(continuation_enabled, commerce_enabled, residential_enabled),
		"continuation_visuals": continuation_visuals,
		"commerce_visuals": commerce_visuals,
		"residential_visuals": residential_visuals
	}

## Quality selection changes supported effects, never the running graphics API.
## A Windows fallback launcher selects Compatibility before the engine starts.
func set_lighting_profile(profile: String = "auto") -> Dictionary:
	requested_lighting_profile = profile if profile in CinematicLighting.VALID_PROFILES else "auto"
	return lighting.set_profile(requested_lighting_profile) if is_instance_valid(lighting) else CinematicLighting.runtime_capabilities()

func lighting_snapshot() -> Dictionary:
	var result: Dictionary = lighting.snapshot() if is_instance_valid(lighting) else CinematicLighting.runtime_capabilities()
	result["geometry"] = CinematicLighting.geometry_inventory(self)
	result["materials"] = surface_library.snapshot()
	return result

func mark_dynamic_lighting_branch(branch: Node) -> void:
	CinematicLighting.mark_dynamic_branch(branch)
	if is_instance_valid(branch):
		surface_library.localize_moving_branch(branch)

func refresh_static_lighting(reason: String = "static_geometry_changed") -> bool:
	return lighting.invalidate_static_lighting(reason) if is_instance_valid(lighting) else false

func _finalize_lighting_geometry() -> void:
	# These objects move, appear/disappear, deform, or contain animated shaders.
	# They receive GI and cast direct shadows without becoming static voxels.
	var dynamic_roots: Array = [twin_tower, rain, atmosphere, maritime_signals, continuation_visuals,
		tsunami_damage, get_node("Floor30/AileOuest/TableService"), get_node("Floor30/AileOuest/BarSign"),
		continuation_access_cover, roof_medical_group, crack_group, dust_group,
		emergency_group, broken_connection, route_obstacle, route_markers, get_node_or_null("water"),
		get_node_or_null("NacreSubmergedCity"),get_node_or_null("AubeExterior")]
	dynamic_roots.append_array(helicopters)
	dynamic_roots.append_array(arrival_wash)
	dynamic_roots.append_array(incident_damage)
	dynamic_roots.append_array(breakable_glass)
	dynamic_roots.append_array(impact_fragments)
	for branch: Node in dynamic_roots:
		if is_instance_valid(branch):
			mark_dynamic_lighting_branch(branch)
	lighting.finalize_static_geometry(self)

func set_continuation_state(state: Dictionary) -> void:
	if not continuation_enabled:
		return
	var accessible: bool = str(state.get("phase", "dormant")) in ["active", "complete"]
	if is_instance_valid(continuation_access_cover):
		continuation_access_cover.visible = not accessible
		for child: Node in continuation_access_cover.get_children():
			if child is StaticBody3D:
				child.collision_layer = 0 if accessible else 1
				child.collision_mask = 0 if accessible else 1
	if is_instance_valid(continuation_visuals):
		continuation_visuals.set_escort_state(str(state.get("escort_state", "waiting")))
		continuation_visuals.chapter_active = accessible and str(state.get("phase", "")) == "active"

func sample_prologue_coast(phase: StringName, progress: float = 0.0) -> void:
	prologue_coast.set_phase(phase, progress, reduced_motion)
	# The front passes the base of Aube at z = 0. Seeking through the film,
	# skipping the briefing and returning to daylight all sample the same layer.
	var shore := prologue_coast
	var hit := shore.phase == PrologueCoast.WAVE and PrologueCoast.front_position(shore.progress) <= 0.0
	set_tsunami_damage(shore.phase == PrologueCoast.AFTERMATH or hit)

func set_tsunami_damage(enabled: bool) -> void:
	if tsunami_damage.visible == enabled:
		return
	tsunami_damage.set_damage(enabled)
	if is_instance_valid(continuation_visuals):
		continuation_visuals.set_tsunami_damage(enabled)
	if is_instance_valid(commerce_visuals):
		commerce_visuals.set_tsunami_damage(enabled)

func hide_roof_deployment() -> void:
	for group: Array in [helicopters, alpha_roof_members, bravo_roof_members, bravo_members, arrival_wash]:
		for object: Node3D in group:
			object.hide()

func rewind_preview_clock() -> void:
	# No mission or incident has run in a reusable preview. Rewind all weather
	# and beacon poses together, including rain placement and lightning.
	elapsed = 0.0
	atmosphere.set_mission_offset(0.0)
	_process(0.0)

func _process(delta: float) -> void:
	elapsed += delta
	if incident_stage == "aftermath" and aftermath_dust_elapsed < AFTERMATH_DUST_DURATION:
		aftermath_dust_elapsed = minf(AFTERMATH_DUST_DURATION, aftermath_dust_elapsed + maxf(delta, 0.0))
		_update_incident_dust("aftermath", 0.0)
	if is_instance_valid(rain):
		rain.position = rain_origin + Vector3(fmod(elapsed * 1.4, 1.0), -fmod(elapsed * 14.0, 18.0), 0)
	if prologue_coast.phase != PrologueCoast.AFTERMATH:
		prologue_coast.sample_weather(elapsed, reduced_motion)
		return
	var moon: DirectionalLight3D = get_node_or_null("StormLight")
	if is_instance_valid(moon):
		var phase: float = fmod(elapsed, 24.0)
		var pulse: float = sin(phase * PI / 0.9) * 0.8 if lightning_enabled and phase < 0.9 else 0.0
		if is_instance_valid(atmosphere):
			atmosphere.sample_world(elapsed, incident_stage, reduced_motion)
			atmosphere.set_flash(pulse, floori(elapsed / 24.0))
		moon.light_energy = 0.60 * (atmosphere.daylight() if is_instance_valid(atmosphere) else 1.0) + pulse
	if is_instance_valid(atmosphere):
		maritime_signals.sample(float(atmosphere.snapshot().weather_time),atmosphere.wind_level(),reduced_motion)

func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if prologue_coast.phase != PrologueCoast.AFTERMATH:
		prologue_coast.sample_weather(elapsed, reduced_motion)
		return
	if is_instance_valid(atmosphere):
		atmosphere.sample_world(elapsed, incident_stage, reduced_motion)
		maritime_signals.sample(float(atmosphere.snapshot().weather_time),atmosphere.wind_level(),reduced_motion)

func set_lightning_enabled(enabled: bool) -> void:
	lightning_enabled = enabled

func _make_materials() -> void:
	materials["concrete"] = surface_library.get_surface("salt_concrete", Color("a1abad"))
	materials["edge"] = surface_library.get_surface("salt_concrete", Color("c3ccce"))
	materials["dark"] = _mat(Color("121d25"), 0.75)
	materials["metal"] = surface_library.get_surface("brushed_steel", Color("a2b7c0"))
	materials["black_metal"] = surface_library.get_surface("black_rubber")
	materials["gold"] = _mat(Color("9c7650"), 0.4, 0.7)
	materials["cream"] = _mat(Color("b5b9aa"), 0.82)
	materials["wood"] = surface_library.get_surface("smoked_oak")
	var books := ShaderMaterial.new()
	books.shader = preload("res://shaders/book_spines.gdshader")
	materials["books"] = books
	materials["orange"] = _mat(Color("e08343"), 0.65)
	materials["yellow"] = _mat(Color("cfb85a"), 0.72)
	materials["red"] = surface_library.get_surface("rescue_red_paint")
	materials["stone"] = surface_library.get_surface("dark_stone")
	materials["carpet"] = surface_library.get_surface("teal_carpet")
	materials["tile"] = surface_library.get_surface("porcelain_tile")
	materials["commerce_terrazzo"] = surface_library.get_surface("ivory_terrazzo") if commerce_enabled else materials["stone"]
	materials["residential_linen"] = surface_library.get_surface("linen_wallpaper") if residential_enabled else materials["cream"]
	materials["residential_wood"] = surface_library.get_surface("smoked_oak") if residential_enabled else materials["concrete"]
	materials["telecom_floor"] = surface_library.get_surface("antistatic_floor") if residential_enabled else materials["concrete"]
	materials["commerce_tile"] = surface_library.get_surface("kitchen_sage_tile") if commerce_enabled else materials["tile"]
	materials["blue"] = _mat(Color("3d687e"), 0.8)
	materials["green"] = _mat(Color("476c5a"), 0.85)
	materials["skin"] = _mat(Color("ad8f7b"), 0.9)
	materials["white"] = _mat(Color("cad5cf"), 0.85)
	materials["lit_amber"] = _mat(Color("f6b76b"), 0.35, 0.0, 2.2)
	materials["lit_green"] = _mat(Color("68d8b5"), 0.35, 0.0, 1.6)
	materials["lit_blue"] = _mat(Color("84b7cd"), 0.4, 0.0, 1.0)
	materials["lit_red"] = _mat(Color("ef7959"), 0.35, 0.0, 2.0)
	materials["screen"] = _mat(Color("478f9c"), 0.4, 0.0, 0.7)
	materials["window"] = _mat(Color("233b48"), 0.18, 0.45)
	var clear_glass: StandardMaterial3D = _mat(Color(0.44, 0.65, 0.72, 0.11), 0.08, 0.12)
	clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials["clear_glass"] = clear_glass
	var dust_material: StandardMaterial3D = _mat(Color(0.63, 0.64, 0.60, 0.09), 1.0)
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials["dust"] = dust_material
	materials["pool"] = _mat(Color("1a6a78"), 0.15, 0.4)
	var haze: StandardMaterial3D = _mat(Color(0.48, 0.56, 0.59, 0.07), 1.0)
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials["haze"] = haze
	var rain_mat: StandardMaterial3D = _mat(Color(0.5, 0.65, 0.7, 0.16), 1.0)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materials["rain"] = rain_mat

func _mat(color: Color, roughness: float = 0.8, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	elif metallic < 0.3:
		surface_library.add_grain(material)
	return material

func _build_environment() -> void:
	var environment_node: WorldEnvironment = WorldEnvironment.new()
	environment_node.name = "environment"
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("0c1c2d")
	sky_material.sky_horizon_color = Color("3d5c67")
	sky_material.ground_bottom_color = Color("07141c")
	sky_material.ground_horizon_color = Color("3d5c67")
	sky_material.sky_curve = 0.22
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("88a0ac")
	environment.ambient_light_energy = 0.40
	environment.fog_enabled = true
	environment.fog_light_color = Color("3c5965")
	environment.fog_light_energy = 0.62
	environment.fog_density = 0.0026
	environment.fog_sky_affect = 0.4
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	add_child(environment_node)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "StormLight"
	moon.rotation_degrees = Vector3(-38, -28, 0)
	moon.light_color = Color("b9c8d5")
	moon.light_energy = 0.60
	# Light scattered by the storm leaves a broad sheen, never a sharp sun disc.
	moon.light_specular = 0.02
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	add_child(moon)
	lighting = CinematicLighting.new()
	lighting.name = "CinematicLighting"
	add_child(lighting)
	lighting.configure(self, environment, moon, requested_lighting_profile)
	Ocean.add_to(self)

func _build_city() -> void:
	var island := Island.new()
	island.name = "NacreSubmergedCity"
	add_child(island)
	island.build()
	# Persisted seeds continue the original sequence for indoor props and rescue scenes.
	for _draw in range(42 * 5):
		rng.randf()

func _build_twin_tower() -> void:
	twin_tower = Node3D.new()
	twin_tower.name = "HesperieTower"
	add_child(twin_tower)
	twin_tower.position = twin_origin
	# Full-height, upright facade at insertion. The visible contact is authored,
	# while the rescue shaft and all victims stay outside the moving geometry.
	TowerExterior.add_hesperie(twin_tower)
	# A helipad with a small service core leaves the two teams legible from Aube.
	_box(twin_tower, Vector3(6.5, 188, -6.5), Vector3(6.5, 4, 6.5), materials["dark"])
	for xx in [-7.2, -3.6]:
		_box(twin_tower, Vector3(xx, 186.04, 1.5), Vector3(0.23, 0.05, 4.5), materials["white"])
	_box(twin_tower, Vector3(-5.4, 186.04, 1.5), Vector3(3.8, 0.05, 0.23), materials["white"])
	hesperie_sign = _label(twin_tower, Vector3(-12.08, 177, 0), "HESPÉRIE", 86, Color("e4cc9c"), 0.019, true)
	bravo_roof_team = Node3D.new()
	bravo_roof_team.name = "BravoRoofTeam"
	twin_tower.add_child(bravo_roof_team)
	for origin in [Vector3(-8.5, 186, 7), Vector3(-6.5, 186, 8.5), Vector3(-3.5, 186, 8)]:
		var member: Node3D = _human(bravo_roof_team, origin, materials["orange"] if bravo_roof_members.size() < 2 else materials["blue"], true)
		member.name = "BravoRoofMember%d" % bravo_roof_members.size()
		bravo_roof_members.append(member)
		bravo_roof_origins.append(origin)
	_label(bravo_roof_team, Vector3(-7.5, 189.2, 7.5), "BRAVO / TOIT", 39, Color("f4c389"), 0.017)
	_light(bravo_roof_team, Vector3(-8, 190, 7), Color("ffca8d"), 1.8, 15)
	# A separate pair is already surveying the 29th-floor balcony as Alpha descends.
	bravo_gallery = Node3D.new()
	bravo_gallery.name = "BravoObservationGallery"
	twin_tower.add_child(bravo_gallery)
	bravo_gallery.position = Vector3(-12.9, 174, 2)
	_box(bravo_gallery, Vector3(-0.35, -0.12, 0), Vector3(2.5, 0.24, 7), materials["edge"])
	for zz in [-2.0, 2.0]:
		var member: Node3D = _human(bravo_gallery, Vector3(-0.4, 0, zz), materials["orange"], true)
		member.name = "BravoGalleryMember%d" % bravo_members.size()
		member.rotation.y = -PI / 2
		bravo_members.append(member)
		bravo_member_origins.append(member.position)
	# A visible doorway gives the retreat a readable destination. All parts are
	# cosmetic: the opposite tower is not a playable navigation surface.
	_box(bravo_gallery, Vector3(0.93, 1.35, 0), Vector3(0.08, 2.7, 2.2), materials["dark"])
	for zz in [-1.15, 1.15]:
		_box(bravo_gallery, Vector3(0.87, 1.4, zz), Vector3(0.12, 2.8, 0.12), materials["metal"])
	_box(bravo_gallery, Vector3(0.87, 2.8, 0), Vector3(0.12, 0.12, 2.4), materials["lit_green"])
	_box(bravo_gallery, Vector3(-1.5, 0.95, 0), Vector3(0.08, 0.1, 7), materials["metal"])
	_light(bravo_gallery, Vector3(-1.5, 3.5, 0), Color("9de9d6"), 1.7, 10)
	_label(bravo_gallery, Vector3(-1, 3.8, 0), "BRAVO / H29 · ÉTAGE %d" % FloorWing.Dimensions.physical_storey(29), 34, Color("a8e9d7"), 0.015)
	# The aircraft uses the world root, so a later tower transform cannot move it.
	var bravo_heli: Dictionary = _make_helicopter(self, twin_origin + Vector3(-5.4, 187.3, 1.5), "HelixBravo")
	helicopters.append(bravo_heli["helicopter"])
	rotors.append(bravo_heli["rotor"])
	helicopter_origins.append(bravo_heli["helicopter"].global_position)

func _floor_surface(parent: Node3D, y: float, floor_material: Material, enclosed: bool = true) -> void:
	# The east side of the core remains open for the rescue hoist. Authored
	# west-side landings below are separate from that continuous evacuation path.
	_box(parent, Vector3(-7.35, y - 0.3, 0), Vector3(9.3, 0.6, 24), floor_material, true)
	var number: int = roundi(y / 6.0) + 24
	if residential_enabled and number == 19:
		# Four real slabs surround the duplex void. No hidden collider closes it.
		_box(parent, Vector3(4.2, y - 0.3, 0), Vector3(3.0, 0.6, 24), floor_material, true)
		_box(parent, Vector3(11.15, y - 0.3, 0), Vector3(1.7, 0.6, 24), floor_material, true)
		for side: float in [-1.0, 1.0]:
			_box(parent, Vector3(8.0, y - 0.3, side * 7.05), Vector3(4.6, 0.6, 9.9), floor_material, true)
	else:
		_box(parent, Vector3(7.35, y - 0.3, 0), Vector3(9.3, 0.6, 24), floor_material, true)
	if (continuation_enabled and number == 25) or (commerce_enabled and number == 22) or (residential_enabled and number in [20, 18]):
		_box(parent, Vector3(0, y - 0.3, -4.25), Vector3(5.4, 0.6, 3.1), floor_material, true)
		_box(parent, Vector3(0, y - 0.3, -11.7), Vector3(5.4, 0.6, 0.6), floor_material, true)
		for side: float in [-2.6, 2.6]:
			_box(parent, Vector3(side, y - 0.3, -8.6), Vector3(0.2, 0.6, 5.6), floor_material, true)
	else:
		_box(parent, Vector3(0, y - 0.3, -7.35), Vector3(5.4, 0.6, 9.3), floor_material, true)
	if number in [30, 28, 26] or (commerce_enabled and number in [23, 21]) or (residential_enabled and number == 19):
		# A real 5 x 5.6 m cut-out admits the two flights. No solid full slab
		# remains hidden beneath the staircase presentation.
		_box(parent, Vector3(0, y - 0.3, 4.25), Vector3(5.4, 0.6, 3.1), floor_material, true)
		_box(parent, Vector3(0, y - 0.3, 11.7), Vector3(5.4, 0.6, 0.6), floor_material, true)
		for side: float in [-2.6, 2.6]:
			_box(parent, Vector3(side, y - 0.3, 8.6), Vector3(0.2, 0.6, 5.6), floor_material, true)
	else:
		_box(parent, Vector3(0, y - 0.3, 7.35), Vector3(5.4, 0.6, 9.3), floor_material, true)
	# A fixed amber strip identifies the entry lip; it remains clear of collisions.
	_box(parent, Vector3(2.76, y + 0.015, 0), Vector3(0.16, 0.025, 3.6), materials["lit_amber"])
	# Three contiguous extensions cover the outer footprint without filling the rescue core.
	var crown := FloorWing.FOOTPRINT
	var centre := crown.get_center()
	var west_extension := -12.0 - crown.position.x
	_box(parent, Vector3(-12.0 - 0.5 * west_extension, y - 0.3, 0), Vector3(west_extension, 0.6, 24), floor_material, true)
	var outside_depth := FloorWing.HALF_DEPTH - 12.0
	for side: float in [-1.0, 1.0]:
		var z := side * (12.0 + 0.5 * outside_depth)
		_box(parent, Vector3(centre.x, y - 0.3, z), Vector3(crown.size.x, 0.6, outside_depth), floor_material, true)
	for x: float in [FloorWing.WEST, FloorWing.EAST]:
		_box(parent, Vector3(x, y + 0.55, 0), Vector3(0.28, 1.1, crown.size.y), materials["concrete"], true)
	for z: float in [-FloorWing.HALF_DEPTH, FloorWing.HALF_DEPTH]:
		_box(parent, Vector3(centre.x, y + 0.55, z), Vector3(crown.size.x, 1.1, 0.28), materials["concrete"], true)
	if not enclosed:
		return
	# Keep the three breakable east bays aligned with the observation platform.
	for x: float in [FloorWing.WEST + 0.2, FloorWing.EAST - 0.2]:
		var outward := -1.0 if x < centre.x else 1.0
		var edges := PackedFloat32Array([-FloorWing.HALF_DEPTH, -24.0, -12.0, -4.0, 4.0, 12.0, 24.0, FloorWing.HALF_DEPTH])
		for index in edges.size():
			var edge := edges[index]
			_box(parent, Vector3(x, y + 2.8, edge), Vector3(0.42, 5.6, 0.42), materials["edge"], true)
			if index + 1 < edges.size():
				var next := edges[index + 1]
				var midpoint := (next + edge) * 0.5
				var pane := _glazed_pane(parent, Vector3(x + outward * 0.1, y + 3.2, midpoint), Vector3(0.06, 4.25, next - edge - 0.25), Vector3(outward, 0, 0))
				if outward > 0 and absf(midpoint) < 12.0 and number in [29, 28]:
					breakable_glass.append(pane)
	var bays := ceili(crown.size.x / 12.0)
	var span := crown.size.x / bays
	for z: float in [-FloorWing.HALF_DEPTH + 0.2, FloorWing.HALF_DEPTH - 0.2]:
		for index in bays:
			var edge := FloorWing.WEST + span * index
			if index > 0:
				_box(parent, Vector3(edge, y + 2.8, z), Vector3(0.42, 5.6, 0.42), materials["edge"], true)
			_glazed_pane(parent, Vector3(edge + span * 0.5, y + 3.2, z + signf(z) * 0.1), Vector3(span - 0.30, 4.25, 0.06), Vector3(0, 0, signf(z)))


func _glazed_pane(parent: Node3D, position_value: Vector3, size: Vector3, outward: Vector3) -> MeshInstance3D:
	var pane: MeshInstance3D = _box(parent, position_value, size, materials["clear_glass"])
	var exterior: MeshInstance3D = MeshInstance3D.new()
	exterior.name = "ExteriorGlazing"
	var surface: QuadMesh = QuadMesh.new()
	surface.size = Vector2(maxf(size.x, size.z), 4.4)
	exterior.mesh = surface
	exterior.material_override = materials["window"]
	exterior.position = outward * 0.04
	exterior.rotation.y = atan2(outward.x, outward.z)
	exterior.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.add_child(exterior)
	# The opaque outward coat exists to compose distant facades; it must not
	# become an opaque GI wall behind transparent interior glass.
	mark_dynamic_lighting_branch(pane)
	return pane

func _build_floor(number: int, spec: Dictionary) -> void:
	var floor_node: Node3D = Node3D.new()
	floor_node.name = "Floor%d" % number
	add_child(floor_node)
	var y: float = floor_heights[number]
	var floor_finish: Dictionary = {30: "stone", 29: "carpet", 28: "carpet", 27: "tile", 26: "tile", 25: "concrete", 24: "carpet", 23: "stone", 22: "commerce_terrazzo", 21: "commerce_tile", 20: "concrete", 19: "residential_wood", 18: "residential_wood", 17: "telecom_floor"}
	var floor_material: Material = materials[str(floor_finish[number])]
	_floor_surface(floor_node, y, floor_material)
	var wing: Node3D = Belvedere.new() if number == 30 else FloorWing.new()
	wing.name = "AileOuest"
	floor_node.add_child(wing)
	if number == 30:
		wing.build(self, y)
	else:
		wing.build(self, number, y)
	var default_names: Dictionary = {30:"RESTAURANT PANORAMIQUE", 29:"SUITES DE L'AUBE", 28:"BUREAUX PELAGOS", 27:"JARDIN DES ENFANTS", 26:"SPA ET BASSIN", 25:"REFUGE TECHNIQUE", 24:"CENTRE DE CONGRÈS", 23:"HISTOIRE DE NACRE",22:"GALERIE DES ALIZÉS",21:"CUISINES DE SERVICE",20:"REFUGE DES ÉQUIPES",19:"RÉSIDENCES HAUTES",18:"DUPLEX ET SERVICES",17:"TÉLÉCOMMUNICATIONS"}
	var title: String = str(spec.get("name", default_names[number])).to_upper()
	# A fixed placard on both rail faces keeps the view to the east unobstructed.
	for side: float in [-1,1]:
		var sign_pos := Vector3(-1.0, y + 0.66, side*2.83)
		_box(floor_node, sign_pos, Vector3(3.28,0.70,0.069), materials["dark"])
		_box(floor_node, sign_pos+Vector3(0,0.32,side*0.04), Vector3(3.12,0.028,0.02), materials["lit_amber"])
		var caption := FloorWing.Dimensions.wayfinding_label(number).to_upper()+"\n"+title.split(" — ")[0]
		var plaque := _label(floor_node, sign_pos+Vector3(0,0,side*0.045), caption, 48, Color("f6e2bb"), 0.0040, false)
		plaque.font = preload("res://assets/fonts/OpenSans-CondBold.ttf")
		plaque.double_sided = false
		plaque.rotation.y = PI if side < 0 else 0
	# Ceiling structural beams and soft indirect lights establish each volume.
	for zz in [-10.5, 10.5]:
		_box(floor_node, Vector3(0, y + 5.45, zz), Vector3(24, 0.3, 0.38), materials["metal"])
	for xx in [-7.3, 7.3]:
		_box(floor_node, Vector3(xx, y + 5.35, 0), Vector3(0.7, 0.12, 20), materials["dark"])
		_box(floor_node, Vector3(xx, y + 5.25, 0), Vector3(0.3, 0.08, 7), materials["lit_amber"] if number in [30,29] else materials["lit_blue"])
		var floor_light: OmniLight3D = _light(floor_node, Vector3(xx, y + 3.8, 0), Color("ecb778") if number in [30,29] else Color("6da1b3"), 0.95, 11)
		floor_light.name = "CeilingFillWest" if xx < 0 else "CeilingFillEast"
		var practical: SpotLight3D = _ceiling_practical(floor_node, Vector3(xx, y + 5.12, -2.8 if xx < 0 else 2.8), Color("ffd6a3") if number in [30, 29] else Color("c0dfe2"), xx > 0)
		if number in [29, 28]:
			affected_lights.append(floor_light)
			floor_light.light_bake_mode = Light3D.BAKE_DYNAMIC
			affected_practicals.append(practical)
			practical.light_bake_mode = Light3D.BAKE_DYNAMIC
	match number:
		30:
			_planter(floor_node, Vector3(10,y,-9))
			_planter(floor_node, Vector3(10,y,9))
		29: _hotel(floor_node, y)
		28: _offices(floor_node, y)
		27: _children(floor_node, y)
		26: _spa(floor_node, y)
		25: _maintenance(floor_node, y)
	# The two new floors are authored by the continuation presentation. No
	# fallback hoist, corpse, archive or procedural hazard is fabricated there.
	if number < 25:
		floor_node.set_meta("hazard", "none")
		return
	_variant_module(floor_node, y, int(spec.get("layout_variant", 0)))
	var damaged_dressing: Node3D = Node3D.new()
	damaged_dressing.name = "AfterImpactDressing"
	floor_node.add_child(damaged_dressing)
	incident_damage.append(damaged_dressing)
	var prop_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	prop_rng.seed = int(spec.get("prop_seed", rng.randi()))
	for index in range(12):
		# Debris is small and never occupies the central cross or a rescue socket.
		var xx: float = prop_rng.randf_range(-10.5, 10.5)
		var zz: float = prop_rng.randf_range(-10.5, 10.5)
		if abs(xx) < 4.3 or abs(zz) < 3.0 or (xx > 4.5 and abs(abs(zz) - 6.0) < 2.0):
			continue
		var debris: MeshInstance3D = _box(damaged_dressing, Vector3(xx, y + 0.09, zz), Vector3(prop_rng.randf_range(0.3, 0.9), 0.16, prop_rng.randf_range(0.2, 0.6)), materials["edge"])
		debris.rotation.y = prop_rng.randf_range(-PI, PI)
	var hazard: String = str(spec.get("hazard", "none"))
	floor_node.set_meta("hazard", hazard)
	if hazard == "smoke":
		for index in range(4):
			_sphere(damaged_dressing, Vector3(-7 + index * 2.5, y + 3.4, -7), Vector3(5.0, 1.2, 4.0), materials["haze"])
		_light(damaged_dressing, Vector3(-8, y + 1.4, -9), Color("ff8052"), 0.8, 5)
	if hazard == "water":
		_box(damaged_dressing, Vector3(7, y + 0.025, 5), Vector3(7, 0.015, 9), materials["pool"])
	_make_beacon(floor_node, number, y)
	if bool(spec.get("survivor", number in [30,28,26])):
		var survivor_name: String = str(spec.get("survivor_name", {30:"Ana Rios",28:"Samuel Breton",26:"Nora Haddad"}.get(number,"Rescapé")))
		var survivor: Node3D = _interaction(floor_node, Vector3(7, y, -6), "survivor", "survivor_%d" % number, number, survivor_name, "Personne isolée. Stabilisez-la puis conduisez-la à la balise de treuil.")
		_human(survivor, Vector3.ZERO, materials["blue"] if number == 28 else materials["cream"], false, {30: "ana", 28: "samuel", 26: "nora"}.get(number, ""))
		_label(survivor, Vector3(0, 2.25, 0), survivor_name, 30, Color("a9e5d6"), 0.008)
	if bool(spec.get("evidence", number in [29,27,26])):
		var evidence: Node3D = _interaction(floor_node, Vector3(7, y, 6), "evidence", "evidence_%d" % number, number, str(spec.get("evidence_title", "Archive SILLAGE")), str(spec.get("evidence_text", "Un enregistrement antérieur à la catastrophe mentionne des voix venant des fondations.")))
		_box(evidence, Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 0.7), materials["dark"], true)
		_box(evidence, Vector3(0, 1.05, 0), Vector3(0.7, 0.07, 0.48), materials["lit_blue"])
		_label(evidence, Vector3(0, 1.65, 0), "ARCHIVE", 26, Color("a6d2e4"), 0.008)
	if bool(spec.get("supplies", number in Generator.SUPPLY_FLOORS)):
		var location := Belvedere.CACHE + Vector3.UP*y if number == 30 else Vector3(-7, y, 6)
		var supply: Node3D = _interaction(floor_node, location, "supply", "supply_%d" % number, number, "Caisse de secours", "Réserve de balises, ancrages et bouteilles d'air.")
		_supply_crate(supply, Vector3.ZERO)
	if number == 29:
		var observation: Node3D = _interaction(floor_node, Vector3(9.8, y, 0), "observation", "observation_29", 29, "Baie Est — équipe Bravo", "Confirmer visuellement la position de Bravo dans la tour Hespérie.")
		_label(observation, Vector3(0, 2.8, 0), "BAIE EST
VISUEL BRAVO", 30, Color("a8e9d7"), 0.010)
		for xx in [5.4, 6.6, 7.8, 9.0]:
			_box(floor_node, Vector3(xx, y + 0.02, 0), Vector3(0.55, 0.035, 0.14), materials["lit_green"])
	if number == 25:
		var refuge: Node3D = _interaction(floor_node, Vector3(7, y, 6), "refuge", "refuge_25", number, "Refuge 25", "Liaison sécurisée avec le toit. Sauvegarde et fin de la tranche de prototype.")
		_box(refuge, Vector3(0, 0.85, 0), Vector3(1.7, 1.7, 0.9), materials["metal"], true)
		_box(refuge, Vector3(0, 1.2, 0.49), Vector3(1.25, 0.55, 0.05), materials["lit_green"])
		_label(refuge, Vector3(0, 2.5, 0), "REFUGE 25\nLIAISON SÉCURISÉE", 36, Color("98efc9"), 0.01)
		_light(refuge, Vector3(0, 2.7, 0), Color("6eddb3"), 1.4, 9)

func _build_vertical_routes() -> void:
	var network: Node3D = Node3D.new()
	network.name = "TraversalNetwork"
	add_child(network)
	# The west half stops on the arrival floors; the east hoist envelope around
	# x=1.8 stays clear from every rescued person to the roof docking manoeuvre.
	var landing_numbers: Array[int] = [30, 28, 26, 25]
	if continuation_enabled:
		landing_numbers.append(23)
	if commerce_enabled:
		landing_numbers.append_array([21, 20])
	if residential_enabled: landing_numbers.append_array([19, 18, 17])
	for number: int in landing_numbers:
		var cap: MeshInstance3D = _box(network, Vector3(-1.0, Routes.floor_height(number) - 0.3, 0), Vector3(3.4, 0.6, 5.4), materials["concrete"], true)
		cap.name = "RappelLanding%d" % number
		cap.set_meta("floor", number)
	var guard_numbers: Array[int] = [31, 30, 29, 28, 27, 26, 25]
	if continuation_enabled:
		guard_numbers.append_array([24, 23])
	if commerce_enabled:
		guard_numbers.append_array([22, 21, 20])
	if residential_enabled: guard_numbers.append_array([19, 18, 17])
	for number: int in guard_numbers:
		_build_core_guards(network, number)
	for route: Dictionary in Routes.all_routes(continuation_enabled, commerce_enabled, residential_enabled):
		if route["kind"] == "rope":
			_build_rappel_link(network, route)
		else:
			_build_local_stair(network, route)
	if continuation_enabled:
		continuation_access_cover = _box(network, Vector3(0, 5.85, -8.6), Vector3(5.4, 0.30, 5.6), materials["black_metal"], true)
		continuation_access_cover.name = "ContinuationAccessCover"
		continuation_access_cover.set_meta("purpose", "physical_chapter_gate")


func _build_core_guards(parent: Node3D, number: int) -> void:
	var y: float = Routes.floor_height(number)
	var guards: Node3D = Node3D.new()
	guards.name = "CoreGuards%d" % number
	parent.add_child(guards)
	# The personal rappel exit crosses the west edge at z=0. This 2.2 m gap
	# deliberately stays free of beams, posts and invisible collision panels.
	for side: float in [-1.0, 1.0]:
		var a: Vector3 = Vector3(-2.76, y, side * 1.15)
		var b: Vector3 = Vector3(-2.76, y, side * 2.76)
		_traversal_rail(guards, a, b, materials["orange"])
		_traversal_rail(guards, Vector3(-2.76, y, side * 2.76), Vector3(0.72, y, side * 2.76), materials["orange"])
	_traversal_rail(guards, Vector3(0.72, y, -2.76), Vector3(0.72, y, 2.76), materials["metal"])
	# The hoist is not a pedestrian descent opening. On the roof its north-east
	# docking arc remains open for the arriving harness and medical reception.
	_traversal_rail(guards, Vector3(2.76, y, 0.8 if number == 31 else -2.76), Vector3(2.76, y, 2.76), materials["metal"])


func _build_rappel_link(parent: Node3D, route: Dictionary) -> void:
	var link: Node3D = Node3D.new()
	link.name = str(route["id"])
	link.set_meta("route_id", route["id"])
	parent.add_child(link)
	var top_y: float = Routes.floor_height(int(route["upper"]))
	var anchor: Vector3 = route["anchor"]
	var anchor_x: float = anchor.x
	var post_x: float = anchor_x - 1.75
	# A cantilever attached beside the opening leaves the approach at z=0 clear.
	# Its rear offset also preserves the inspected sightline into the suites.
	_box(link, Vector3(post_x, top_y + 1.3, -2.1), Vector3(0.16, 2.6, 0.16), materials["metal"], true)
	_traversal_beam(link, Vector3(post_x, top_y + 2.6, -2.1), Vector3(anchor_x, top_y + 2.6, -2.1), 0.16, materials["metal"], true)
	_traversal_beam(link, Vector3(anchor_x, top_y + 2.6, -2.1), anchor, 0.16, materials["metal"], true)
	_sphere(link, anchor + Vector3(0, -0.12, 0), Vector3(0.12, 0.15, 0.12), materials["gold"])
	for number: int in [int(route["upper"]), int(route["lower"])]:
		var entry: Vector3 = route["top_entry"] if number == int(route["upper"]) else route["bottom_entry"]
		var station: Node3D = _interaction(link, Vector3(entry.x, Routes.floor_height(number), entry.z), "rappel", "%s_%d" % [str(route["id"]), number], number, str(route["title"]), "Ligne personnelle vers le palier adjacent. Le treuil orange reste réservé à l’évacuation des rescapés.")
		station.set_meta("route_id", route["id"])
		station.set_meta("endpoint", "upper" if number == int(route["upper"]) else "lower")
		# Flat identification paint cannot catch a capsule or a carried person.
		_box(station, Vector3(0, 0.016, 0), Vector3(1.1, 0.025, 1.1), materials["blue"])
		_box(station, Vector3(0, 0.032, 0), Vector3(0.72, 0.018, 0.09), materials["lit_blue"])
		_label(station, Vector3(0, 2.35, -0.8), "%s\nLIGNE PERSONNELLE" % str(route["title"]).to_upper(), 29, Color("a8d6e3"), 0.0065, true)
		for xx: float in [entry.x + 0.45, entry.x + 0.9]:
			_box(link, Vector3(xx, Routes.floor_height(number) + 0.02, 0), Vector3(0.22, 0.025, 0.12), materials["lit_blue"])


func _build_local_stair(parent: Node3D, route: Dictionary) -> void:
	var stairs: Node3D = Node3D.new()
	stairs.name = str(route["id"])
	stairs.set_meta("route_id", route["id"])
	parent.add_child(stairs)
	var top_y: float = Routes.floor_height(int(route["upper"]))
	var bottom_y: float = Routes.floor_height(int(route["lower"]))
	_stair_flight(stairs, "UpperFlight", -Routes.STAIR_SIDE, top_y, bottom_y + 3.0)
	_stair_flight(stairs, "LowerFlight", Routes.STAIR_SIDE, bottom_y, bottom_y + 3.0)
	var landing: MeshInstance3D = _box(stairs, Vector3(0, bottom_y + 2.85, 10.8), Vector3(5.0, 0.3, 1.2), materials["edge"], true)
	landing.name = "HalfLanding"
	# Rails on the half landing and on the upper slab leave exactly the upper
	# left and lower right entries open. There is no continuation below the pair.
	_traversal_rail(stairs, Vector3(-2.45, bottom_y + 3.0, 10.2), Vector3(-2.45, bottom_y + 3.0, 11.4), materials["metal"])
	_traversal_rail(stairs, Vector3(2.45, bottom_y + 3.0, 10.2), Vector3(2.45, bottom_y + 3.0, 11.4), materials["metal"])
	_traversal_rail(stairs, Vector3(-2.45, bottom_y + 3.0, 11.4), Vector3(2.45, bottom_y + 3.0, 11.4), materials["metal"])
	for side: float in [-2.53, 2.53]:
		_traversal_rail(stairs, Vector3(side, top_y, 5.8), Vector3(side, top_y, 11.4), materials["green"])
	_traversal_rail(stairs, Vector3(-2.53, top_y, 11.4), Vector3(2.53, top_y, 11.4), materials["green"])
	_traversal_rail(stairs, Vector3(0.0, top_y, 5.8), Vector3(2.53, top_y, 5.8), materials["green"])
	for end: String in ["top_entry", "bottom_entry"]:
		var p: Vector3 = route[end]
		if bool(route.get("north", false)):
			p = Vector3(-p.x, p.y, -p.z)
		_label(stairs, p + Vector3(0, 2.3, 0.1), "%s\nACCÈS LOCAL" % str(route["title"]).to_upper(), 30, Color("b4e0ce"), 0.0065, true)
		for zz: float in [4.6, 5.0, 5.4]:
			_box(stairs, Vector3(p.x, p.y - 0.035, zz), Vector3(0.65, 0.025, 0.09), materials["lit_green"])
	_light(stairs, Vector3(0, bottom_y + 5.3, 10.8), Color("b4cece"), 0.75, 7.5)
	if bool(route.get("north", false)):
		stairs.rotation.y = PI


func _stair_flight(parent: Node3D, flight_name: String, x: float, start_y: float, end_y: float) -> void:
	var flight: Node3D = Node3D.new()
	flight.name = flight_name
	parent.add_child(flight)
	var start_z: float = Routes.STAIR_FRONT
	var end_z: float = Routes.STAIR_BACK
	var base_y: float = minf(start_y, end_y) - 0.24
	# Twenty visible 15 cm risers per flight. A continuous, equally bounded
	# 34.3 degree collision slope lets CharacterBody3D walk without jump spam.
	for index in range(20):
		var t0: float = float(index) / 20.0
		var t1: float = float(index + 1) / 20.0
		var tread_y: float = maxf(lerpf(start_y, end_y, t0), lerpf(start_y, end_y, t1))
		var tread: MeshInstance3D = _box(flight, Vector3(x, (base_y + tread_y) * 0.5, lerpf(start_z, end_z, (t0 + t1) * 0.5)), Vector3(2.2, tread_y - base_y, (end_z - start_z) / 20.0), materials["edge"])
		tread.name = "Tread%02d" % index
		_box(flight, Vector3(x, tread_y + 0.012, lerpf(start_z, end_z, t0 if start_y < end_y else t1)), Vector3(2.12, 0.02, 0.035), materials["yellow"])
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "WalkableFlight"
	var collider: CollisionShape3D = CollisionShape3D.new()
	var prism: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var points: PackedVector3Array = PackedVector3Array()
	for side: float in [x - 1.1, x + 1.1]:
		points.append(Vector3(side, base_y, start_z))
		points.append(Vector3(side, base_y, end_z))
		points.append(Vector3(side, start_y, start_z))
		points.append(Vector3(side, end_y, end_z))
	prism.points = points
	collider.shape = prism
	body.add_child(collider)
	flight.add_child(body)
	for side: float in [x - 1.13, x + 1.13]:
		_traversal_rail(flight, Vector3(side, start_y, start_z), Vector3(side, end_y, end_z), materials["metal"])


func _traversal_rail(parent: Node3D, a: Vector3, b: Vector3, material: Material) -> void:
	for lift: float in [0.55, 1.12]:
		_traversal_beam(parent, a + Vector3.UP * lift, b + Vector3.UP * lift, 0.075, material, true)
	var intervals: int = maxi(1, ceili(a.distance_to(b) / 1.5))
	for index in range(intervals + 1):
		var p: Vector3 = a.lerp(b, float(index) / float(intervals))
		_box(parent, p + Vector3(0, 0.56, 0), Vector3(0.07, 1.12, 0.07), material, true)


func _traversal_beam(parent: Node3D, a: Vector3, b: Vector3, width: float, material: Material, solid: bool) -> MeshInstance3D:
	var direction: Vector3 = b - a
	var beam: MeshInstance3D = _box(parent, (a + b) * 0.5, Vector3(width, direction.length(), width), material, solid)
	beam.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return beam


func _hotel(parent: Node3D, y: float) -> void:
	for pos in [Vector3(-7,y,-7),Vector3(8,y,-8)]:
		_box(parent, pos + Vector3(0,0.35,0), Vector3(3.2,0.7,3.9), materials["wood"], true)
		_box(parent, pos + Vector3(0,0.8,0), Vector3(3.1,0.28,3.8), materials["cream"])
		_box(parent, pos + Vector3(0,1.0,-1.3), Vector3(2.5,0.22,0.6), materials["white"])
		_box(parent, pos + Vector3(0,1.15,0.7), Vector3(3.2,0.1,1.4), materials["blue"])
		_box(parent, pos + Vector3(0,1.2,-2), Vector3(3.4,1.8,0.25), materials["wood"], true)
	_box(parent, Vector3(-4.2,y+1.8,-7.5), Vector3(0.25,3.6,7), materials["wood"], true)
	# Two partition pieces leave a two-metre doorway to the west supply room.
	_box(parent, Vector3(-9.5,y+1.8,3.7), Vector3(3,3.6,0.25), materials["wood"], true)
	_box(parent, Vector3(-5,y+1.8,3.7), Vector3(2,3.6,0.25), materials["wood"], true)
	_label(parent, Vector3(6,y+3.0,-10.8), "SUITE 2908", 48, Color("d3bc91"), 0.01, false)
	_box(parent, Vector3(10,y+0.35,4), Vector3(1.1,0.7,0.8), materials["red"], true)

func _offices(parent: Node3D, y: float) -> void:
	for pos in [Vector3(-8,y,-8),Vector3(-5,y,-8),Vector3(-8,y,7),Vector3(8,y,8)]:
		_box(parent, pos + Vector3(0,0.83,0), Vector3(2.3,0.15,1.5), materials["wood"], true)
		for offset in [-0.9,0.9]:
			_box(parent, pos + Vector3(offset,0.4,0), Vector3(0.12,0.8,1.2), materials["metal"])
		_box(parent, pos + Vector3(0,1.3,-0.35), Vector3(1.0,0.65,0.08), materials["dark"])
		_box(parent, pos + Vector3(0,1.3,-0.29), Vector3(0.9,0.55,0.04), materials["screen"])
		_chair(parent, pos + Vector3(0,0,1.3), 0, materials["dark"])
	for xx in [-10.7,-9.4,-8.1]:
		_box(parent, Vector3(xx,y+1.3,10.6), Vector3(1.15,2.6,0.8), materials["metal"], true)
		for yy in [0.5,1.2,1.9]:
			_box(parent, Vector3(xx,y+yy,11.03), Vector3(0.8,0.05,0.06), materials["gold"])
	_label(parent, Vector3(4.2,y+3.4,-10.8), "PELAGOS\nDivision des fondations", 48, Color("b5d2d4"), 0.012, false)

func _children(parent: Node3D, y: float) -> void:
	for index in range(6):
		var xx: float = -10.1 + index * 1.05
		var color_mat: Material = [materials["red"],materials["yellow"],materials["blue"]][index % 3]
		_box(parent, Vector3(xx,y+0.8,-10), Vector3(0.95,1.6,0.7), color_mat, true)
		_box(parent, Vector3(xx,y+1.1,-9.6), Vector3(0.65,0.55,0.06), materials["dark"])
	for pos in [Vector3(-7,y,-6),Vector3(-7,y,7)]:
		_cylinder(parent, pos + Vector3(0,0.55,0), 1.3, 0.15, materials["yellow"], true)
		for offset in [Vector3(1.6,0,0),Vector3(-1.6,0,0)]:
			_box(parent, pos + offset + Vector3(0,0.3,0), Vector3(0.7,0.6,0.7), materials["blue"], true)
	for index in range(7):
		var toy: MeshInstance3D = _box(parent, Vector3(8 + rng.randf_range(-1,1),y+0.2,-8 + rng.randf_range(-1,1)), Vector3(0.4,0.4,0.4), materials["red"] if index % 2 else materials["blue"])
		toy.rotation.y = rng.randf_range(0,PI)
	_label(parent, Vector3(-7,y+3.3,-11.4), "LE JARDIN DES MARÉES", 50, Color("dcc88d"), 0.012, false)
	_box(parent, Vector3(10.9,y+2.0,6), Vector3(0.05,1.6,3.6), materials["cream"])
	# Child-made drawn towers as code-native geometry on the notice board.
	for zz in [5.4,6.4]:
		_box(parent, Vector3(10.86,y+2.0,zz), Vector3(0.04,1.2,0.45), materials["blue"])

func _spa(parent: Node3D, y: float) -> void:
	_box(parent, Vector3(-7,y+0.15,-6.8), Vector3(7,0.3,6.5), materials["edge"], true)
	_box(parent, Vector3(-7,y+0.32,-6.8), Vector3(6.6,0.04,6.1), materials["pool"])
	for pos in [Vector3(-8,y,7),Vector3(-5,y,7),Vector3(9,y,-9)]:
		_box(parent, pos + Vector3(0,0.45,0), Vector3(1.6,0.3,3.4), materials["cream"], true)
		var back: MeshInstance3D = _box(parent, pos + Vector3(0,0.9,-1.3), Vector3(1.6,1.2,0.22), materials["wood"])
		back.rotation.x = -0.3
	for xx in [-10.8,-10.1]:
		_cylinder(parent, Vector3(xx,y+2.4,2), 0.15, 4.8, materials["metal"])
	_label(parent, Vector3(-7,y+3.6,-11.5), "LES BAINS SUSPENDUS", 62, Color("a5d8d6"), 0.015, false)
	_light(parent, Vector3(-7,y+0.8,-6.8), Color("28a7a6"), 1.6, 7)

func _maintenance(parent: Node3D, y: float) -> void:
	for xx in [-10.7,-9.6,-8.5]:
		_box(parent, Vector3(xx,y+1.2,-9.5), Vector3(0.85,2.4,1.4), materials["metal"], true)
		_box(parent, Vector3(xx,y+1.7,-8.76), Vector3(0.4,0.4,0.05), materials["screen"])
	for xx in [-9,-7,-5]:
		_cylinder(parent, Vector3(xx,y+0.9,8), 0.25, 1.7, materials["orange"])
	_box(parent, Vector3(8,y+0.45,-8), Vector3(4.4,0.35,1.7), materials["green"], true)
	_box(parent, Vector3(8,y+0.72,-8), Vector3(4.2,0.2,1.5), materials["cream"])
	for zz in [-10.7,10.7]:
		var pipe: MeshInstance3D = _cylinder(parent, Vector3(0,y+4.6,zz), 0.19, 23, materials["yellow"])
		pipe.rotation.z = PI * 0.5
	_label(parent, Vector3(0,y+3.5,-11.5), "REFUGE 25\nSECTEUR SÉCURISÉ", 66, Color("b1e6c4"), 0.016, false)
	_human(parent, Vector3(9,y,2.5), materials["orange"], true)
	for xx in range(-11,12):
		_box(parent, Vector3(xx,y+0.015,3.3), Vector3(0.45,0.03,0.12), materials["yellow"])

func _make_beacon(parent: Node3D, number: int, y: float) -> void:
	var beacon: Node3D = _interaction(parent, Vector3(3.6,y,0), "beacon", "beacon_%d" % number, number, "Balise de treuil", "Point orange d’évacuation des rescapés vers le toit. Le rappel personnel utilise les stations bleues à l’ouest du noyau.")
	_cylinder(beacon, Vector3(0,0.18,0), 0.34, 0.36, materials["metal"])
	_cylinder(beacon, Vector3(0,0.9,0), 0.06, 1.3, materials["orange"])
	_sphere(beacon, Vector3(0,1.6,0), Vector3(0.18,0.18,0.18), materials["lit_green"])
	_label(beacon, Vector3(0,2.2,0), "TREUIL", 26, Color("99e6cc"), 0.007)

func _variant_module(parent: Node3D, y: float, variant: int) -> void:
	# A bounded west-side pocket changes layout without moving protected sockets.
	var module: Node3D = Node3D.new()
	module.name = "LayoutVariant%d" % variant
	parent.add_child(module)
	module.position = Vector3(-10.3,y,0)
	match variant:
		0:
			_box(module,Vector3(0,0.45,0),Vector3(1.0,0.9,2.7),materials["wood"],true)
			_box(module,Vector3(-0.4,1.05,0),Vector3(0.2,1.1,2.7),materials["cream"],true)
		1:
			for zz in [-1.0,1.0]:
				_cylinder(module,Vector3(0,0.75,zz),0.45,1.5,materials["edge"],true)
				_sphere(module,Vector3(0,1.8,zz),Vector3(0.4,0.5,0.4),materials["gold"])
		2:
			var panel: MeshInstance3D = _box(module,Vector3(0,0.4,0),Vector3(1.0,0.2,2.4),materials["metal"],true)
			panel.rotation_degrees.z = 0.0
			_box(module,Vector3(0,1.5,-1.5),Vector3(0.25,3.0,0.3),materials["metal"])

func _build_roof() -> Dictionary:
	var roof: Node3D = Node3D.new()
	roof.name = "RoofCommandPost"
	add_child(roof)
	_floor_surface(roof,42,materials["concrete"],false)
	# Heliport markings are physical painted strips, not a flat menu background.
	for xx in [-7.8,-4.2]:
		_box(roof,Vector3(xx,42.025,-6),Vector3(0.25,0.03,4.5),materials["white"])
	_box(roof,Vector3(-6,42.025,-6),Vector3(3.7,0.03,0.25),materials["white"])
	for xx in [-10.4,-1.6]:
		_box(roof,Vector3(xx,42.03,-6),Vector3(0.12,0.04,9.0),materials["yellow"])
	for zz in [-10.4,-1.6]:
		_box(roof,Vector3(-6,42.03,zz),Vector3(9.0,0.04,0.12),materials["yellow"])
	var aircraft: Dictionary = _make_helicopter(self, Vector3(-6,43.35,-6), "HelixAlpha")
	var helicopter: Node3D = aircraft["helicopter"]
	var rotor: Node3D = aircraft["rotor"]
	# Alpha occupies index 0 for callers that retain the original single-heli key.
	helicopters.push_front(helicopter)
	rotors.push_front(rotor)
	helicopter_origins.push_front(helicopter.global_position)
	for origin in [Vector3(6.6,42,-7), Vector3(9,42,-6), Vector3(7,42,4.7)]:
		var member: Node3D = _human(roof, origin, materials["blue"] if alpha_roof_members.size() == 1 else materials["orange"], true)
		member.name = "AlphaRoofMember%d" % alpha_roof_members.size()
		alpha_roof_members.append(member)
		alpha_roof_origins.append(origin)
	_build_roof_reception(roof)
	_label(roof,Vector3(7,44.3,4.7),"CPT. VARGA",30,Color("eab686"),0.004)
	_supply_crate(roof,Vector3(-7,42,7))
	_supply_crate(roof,Vector3(-9,42,7))
	_box(roof,Vector3(8,42.9,8.7),Vector3(4,1.8,1.8),materials["metal"],true)
	_box(roof,Vector3(8,43.9,8.7),Vector3(4.3,0.16,2.1),materials["dark"])
	_cylinder(roof,Vector3(10,45,10),0.08,6,materials["metal"])
	_box(roof,Vector3(10,47.4,10),Vector3(2.0,0.12,0.12),materials["metal"])
	_sphere(roof,Vector3(10,48.1,10),Vector3(0.15,0.15,0.15),materials["lit_red"])
	# The rope anchor crosses the opening 3 m above the roof.
	_box(roof,Vector3(0,45,0),Vector3(7.0,0.22,0.22),materials["metal"])
	for xx in [-3.4,3.4]:
		_box(roof,Vector3(xx,43.5,0),Vector3(0.18,3,0.18),materials["orange"])
	_make_beacon(roof,31,42)
	_label(roof,Vector3(4.2,44.6,-2.8),"AUBE / TOIT · A31\nTREUIL DE SECOURS",45,Color("efd4ab"),0.010,true)
	var roof_sign: Label3D = _label(roof,Vector3(0,44.0,11.3),"ORPHÉE\nPOSTE DE SECOURS",66,Color("cedbd6"),0.014,false)
	# Keep its exterior-facing orientation for the approach, with no mirrored back.
	roof_sign.double_sided = false
	for pos in [Vector3(8,45,-6),Vector3(-7,45,7)]:
		_light(roof,pos,Color("eabb83"),1.6,13)
	Presentation.roof_dressing(self, roof)
	# Condenser batteries occupy the new west service deck. A clear central lane
	# connects the landing, the lookout ramp and both perimeter walks.
	for x: float in [-51.0,-42.0]:
		for z: float in [-18.0,-8.0]:
			_box(roof, Vector3(x,42.72,z), Vector3(4.8,1.44,5.8), materials["metal"], true)
			for offset: float in [-1.30,1.30]:
				_cylinder(roof, Vector3(x,43.49,z+offset), 1.16,0.15,materials["dark"])
				for stripe: int in range(-2,3):
					_box(roof, Vector3(x+stripe*0.32,43.59,z+offset), Vector3(0.07,0.04,1.52),materials["metal"])
	for x: float in [-52.0,-42.0,-32.0,-22.0]:
		_box(roof,Vector3(x,42.022,2.20),Vector3(4.6,0.024,0.10),materials["yellow"])
	_build_coastal_lookout(roof)
	RoofDetails.build(self, roof)
	return {"helicopter":helicopter,"rotor":rotor}

func _build_coastal_lookout(roof: Node3D) -> void:
	var deck := Node3D.new()
	deck.name = "BelvedereSud"
	roof.add_child(deck)
	deck.position = Vector3(-27.5, 42.0, FloorWing.HALF_DEPTH - 8.0)
	# The ramp is flush at both ends so a rescuer can walk onto the watch
	# platform. A short overhang clears the tower cornice below the binoculars.
	var rise := 1.5
	var run := 6.0
	var pitch := -atan(rise / run)
	var ramp_length := Vector2(run, rise).length()
	var ramp := _box(deck, Vector3(0, rise * 0.5 - 0.10, run * 0.5), Vector3(3.0, 0.20, ramp_length), materials["metal"], true)
	ramp.rotation.x = pitch
	ramp.get_child(0).add_to_group(&"coastal_lookout_deck")
	var landing := _box(deck, Vector3(0, rise - 0.11, 7.25), Vector3(3.0, 0.22, 2.50), materials["metal"], true)
	landing.get_child(0).add_to_group(&"coastal_lookout_deck")
	var glass := _box(deck, Vector3(0, rise - 0.06, 9.55), Vector3(2.76, 0.12, 2.10), materials["clear_glass"], true)
	glass.name = "VerriereDuBelvedere"
	glass.get_child(0).add_to_group(&"coastal_lookout_deck")
	glass.get_child(0).add_to_group(&"nacre_optical_glass")
	for side: float in [-1.0, 1.0]:
		var frame := _box(deck, Vector3(side * 1.44, rise - 0.11, 9.55), Vector3(0.12, 0.22, 2.10), materials["metal"], true)
		frame.get_child(0).add_to_group(&"coastal_lookout_deck")
	for side: float in [-1.0, 1.0]:
		var x := side * 1.5
		var handrail := _box(deck, Vector3(x, rise * 0.5 + 1.0, run * 0.5), Vector3(0.10, 0.10, ramp_length), materials["yellow"], true)
		handrail.rotation.x = pitch
		_box(deck, Vector3(x, rise + 1.0, 8.3), Vector3(0.10, 0.10, 4.64), materials["yellow"], true)
		for height_and_z: Vector2 in [Vector2(0.0, 0.0), Vector2(rise * 0.5, 3.0), Vector2(rise, 6.0), Vector2(rise, 10.58)]:
			_box(deck, Vector3(x, height_and_z.x + 0.5, height_and_z.y), Vector3(0.10, 1.05, 0.10), materials["metal"], true)
		_box(deck, Vector3(x, rise + 0.15, 8.3), Vector3(0.10, 0.3, 4.64), materials["metal"], true)
	_box(deck, Vector3(0, rise + 0.09, 10.55), Vector3(3.05, 0.18, 0.08), materials["metal"], true)
	_box(deck, Vector3(0, rise + 1.0, 10.60), Vector3(3.1, 0.10, 0.10), materials["yellow"], true)
	var sign := _box(deck, Vector3(-1.5, 1.35, 0.1), Vector3(1.45, 0.62, 0.09), materials["dark"])
	var inscription := _label(sign, Vector3(0, 0, -0.05), "VEILLE CÔTIÈRE\nGARE MARITIME", 44, Color("f1e5c6"), 0.003, false)
	inscription.rotation.y = PI

func _build_roof_reception(roof: Node3D) -> void:
	roof_medical_group = Node3D.new()
	roof_medical_group.name = "RoofMedicalReception"
	roof.add_child(roof_medical_group)
	var roster: Array = [
		["survivor_30", "ANA RIOS", Vector3(6.4, 42, -9.1)],
		["survivor_28", "SAMUEL BRETON", Vector3(8, 42, -9.3)],
		["survivor_26", "NORA HADDAD", Vector3(10, 42, -9.3)]
	]
	for index in range(roster.size()):
		var record: Array = roster[index]
		var reception: Node3D = Node3D.new()
		reception.name = "Reception_" + str(record[0])
		reception.set_meta("rescued_id", record[0])
		reception.position = record[2]
		roof_medical_group.add_child(reception)
		if index == 0:
			_box(reception, Vector3(0, 0.58, 0), Vector3(0.95, 0.13, 2.25), materials["green"])
			for xx in [-0.52, 0.52]:
				_box(reception, Vector3(xx, 0.55, 0), Vector3(0.07, 0.08, 2.6), materials["metal"])
			var patient: Node3D = _human(reception, Vector3(0, 0.79, -0.88), materials["cream"], false, "ana")
			patient.name = "Patient"
			patient.rotation.x = PI / 2
			for wheel_x: float in [-0.41, 0.41]:
				for wheel_z: float in [-0.82, 0.82]:
					_box(reception, Vector3(wheel_x, 0.30, wheel_z), Vector3(0.045, 0.48, 0.045), materials["metal"])
					var wheel: MeshInstance3D = _cylinder(reception, Vector3(wheel_x, 0.13, wheel_z), 0.12, 0.06, materials["black_metal"])
					wheel.rotation.z = PI / 2
			_box(reception, Vector3(0, 0.9, -0.16), Vector3(0.69, 0.13, 1.12), materials["white"])
		else:
			var patient: Node3D = _human(reception, Vector3.ZERO, materials["blue"] if index == 1 else materials["cream"], false, "samuel" if index == 1 else "nora")
			patient.name = "Patient"
			if index == 2:
				patient.scale.y = 0.78
				_box(reception, Vector3(0, 0.34, 0.09), Vector3(0.85, 0.12, 0.7), materials["green"])
			_box(reception, Vector3(0, 0.88 if index == 1 else 0.68, 0.02), Vector3(0.78, 0.78, 0.43), materials["yellow"] if index == 1 else materials["white"])
		_label(reception, Vector3(0, 2.42, 0), "%s\nÀ L’ABRI" % str(record[1]), 25, Color("a8e9d7"), 0.007)
		roof_rescued_people[str(record[0])] = reception
	roof_medical_sign = _label(roof_medical_group, Vector3(8, 45.5, -9.6), "MÉDICAL\n0 SUR 3 À L’ABRI", 37, Color("a8e9d7"), 0.010)

func set_rescued_people(rescued: Array) -> void:
	# Projection of the saved registry, not another source of mission truth.
	# Prebuilt figures make repeat calls, restores and new-game resets idempotent.
	var confirmed: int = 0
	for id_value in roof_rescued_people:
		var person: Node3D = roof_rescued_people[id_value]
		person.visible = rescued.has(id_value)
		if person.visible:
			confirmed += 1
	if is_instance_valid(roof_medical_sign):
		roof_medical_sign.text = "MÉDICAL\n%d SUR 3 À L’ABRI" % confirmed

func _make_helicopter(parent: Node3D, pos: Vector3, aircraft_name: String) -> Dictionary:
	var aircraft: Dictionary = Presentation.aircraft(self, parent, pos, aircraft_name)
	mark_dynamic_lighting_branch(aircraft["helicopter"])
	return aircraft

func _build_arrival_wash() -> void:
	for index in range(helicopter_origins.size()):
		var wash: MeshInstance3D = MeshInstance3D.new()
		wash.name = "RotorWashAlpha" if index == 0 else "RotorWashBravo"
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(14, 14)
		wash.mesh = plane
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = load("res://shaders/rotor_wash.gdshader")
		wash.material_override = material
		wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wash)
		wash.global_position = Vector3(helicopter_origins[index].x, 42.075, helicopter_origins[index].z)
		wash.visible = false
		arrival_wash.append(wash)

func apply_arrival_staging(sample: Dictionary) -> void:
	# Pure presentation of the director's clock. Absolute samples also support
	# scrubbing, skipping and resuming without adding a second mission state.
	if incident_stage != "intact":
		return
	var aircraft_samples: Array = sample.get("aircraft", [])
	var clock: float = float(sample.get("time", 0.0))
	for index in range(mini(helicopters.size(), aircraft_samples.size())):
		var pose: Dictionary = aircraft_samples[index]
		var helicopter: Node3D = helicopters[index]
		helicopter.global_position = helicopter_origins[index] + (pose.get("offset", Vector3.ZERO) as Vector3)
		helicopter.rotation = pose.get("rotation", Vector3.ZERO)
		helicopter.visible = true
		_set_aircraft_door(helicopter, clampf(float(pose.get("door", 0.0)), 0.0, 1.0))
		var strength: float = clampf(float(pose.get("wash", 0.0)), 0.0, 1.0)
		var wash: MeshInstance3D = arrival_wash[index]
		wash.visible = strength > 0.001
		(wash.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
		(wash.material_override as ShaderMaterial).set_shader_parameter("clock", clock)
	var crew: float = clampf(float(sample.get("crew", 0.0)), 0.0, 1.0)
	for index in range(alpha_roof_members.size()):
		_pose_arrival_member(alpha_roof_members[index], alpha_roof_origins[index], 0, index, crew)
	for index in range(bravo_roof_members.size()):
		_pose_arrival_member(bravo_roof_members[index], bravo_roof_origins[index], 1, index, crew)
	# The already assigned gallery pair is revealed at handoff, independently of
	# the three roof members disembarking here. No figures are duplicated.
	for member: Node3D in bravo_members:
		member.visible = false

func restore_arrival_staging() -> void:
	for helicopter: Node3D in helicopters:
		_set_aircraft_door(helicopter, 0.0)
	for wash: MeshInstance3D in arrival_wash:
		wash.visible = false
		(wash.material_override as ShaderMaterial).set_shader_parameter("strength", 0.0)
		(wash.material_override as ShaderMaterial).set_shader_parameter("clock", 0.0)
	# A late call must never resurrect a sheltered Bravo or rewind a departure.
	if incident_stage != "intact":
		return
	for index in range(helicopters.size()):
		helicopters[index].global_position = helicopter_origins[index]
		helicopters[index].rotation = Vector3.ZERO
		helicopters[index].visible = true
	for index in range(alpha_roof_members.size()):
		var member: Node3D = alpha_roof_members[index]
		member.position = alpha_roof_origins[index]
		member.rotation = Vector3.ZERO
		member.visible = true
		_pose_human_walk(member, 0.0, 0.0)
	_sample_bravo_retreat("intact", 0.0)

func sample_aircraft_rotors(time: float) -> void:
	for index in range(helicopters.size()):
		rotors[index].rotation = Vector3(0, fposmod(time * 28.0 + index * 0.75, TAU), 0)
		var tail: Node3D = helicopters[index].get_node("TailRotor")
		tail.rotation = Vector3(fposmod(time * 41.0 + index * 0.5, TAU), 0, 0)

func _set_aircraft_door(helicopter: Node3D, openness: float) -> void:
	for name_value in ["DoorLeft", "DoorRight"]:
		var door: Node3D = helicopter.get_node(name_value)
		door.position = (door.get_meta("closed_position") as Vector3) + Vector3(0, 0, openness * 1.84)
		door.rotation = Vector3.ZERO

func _pose_arrival_member(member: Node3D, origin: Vector3, aircraft_index: int, member_index: int, crew: float) -> void:
	var phase: float = clampf((crew - member_index * 0.075) / (1.0 - member_index * 0.075), 0.0, 1.0)
	member.visible = phase > 0.0
	if phase >= 1.0:
		member.position = origin
		member.rotation = Vector3.ZERO
		_pose_human_walk(member, 0.0, 0.0)
		return
	var parent: Node3D = member.get_parent() as Node3D
	var helicopter: Node3D = helicopters[aircraft_index]
	var cabin: Vector3 = helicopter.to_global(Vector3(1.52, 0.09, 0.35))
	var step: Vector3 = helicopter.to_global(Vector3(1.62, -0.57, 0.35))
	var ground: Vector3 = helicopter_origins[aircraft_index] + Vector3(2.15, 0, 0.35)
	ground.y = 42.0
	var finish: Vector3 = parent.to_global(origin)
	# Alpha walks along the north edge before turning east of the shaft. The
	# route never cuts across the open descent hole or medical beds.
	var bend: Vector3 = Vector3(5.9, 42.0, -5.4) if aircraft_index == 0 else ground.lerp(finish, 0.48)
	var points: Array[Vector3] = [cabin, step, ground, bend, finish]
	var boundaries: Array[float] = [0.0, 0.08, 0.18, 0.68, 1.0]
	var segment: int = 0
	while segment < 3 and phase > boundaries[segment + 1]:
		segment += 1
	var fraction: float = inverse_lerp(boundaries[segment], boundaries[segment + 1], phase)
	var position_world: Vector3 = points[segment].lerp(points[segment + 1], fraction)
	var distance_walked: float = points[segment].distance_to(points[segment + 1]) * fraction
	for previous in range(segment):
		distance_walked += points[previous].distance_to(points[previous + 1])
	var stride_clock: float = distance_walked * TAU / 1.4 + member_index * 0.65
	var movement: float = smoothstep(0.0, 0.035, phase) * (1.0 - smoothstep(0.93, 1.0, phase))
	position_world.y += absf(sin(stride_clock)) * 0.027 * movement
	member.position = parent.to_local(position_world)
	var direction: Vector3 = parent.to_local(points[segment + 1]) - parent.to_local(points[segment])
	var yaw: float = atan2(-direction.x, -direction.z)
	if segment < 3:
		var next_direction: Vector3 = parent.to_local(points[segment + 2]) - parent.to_local(points[segment + 1])
		yaw = lerp_angle(yaw, atan2(-next_direction.x, -next_direction.z), smoothstep(0.72, 1.0, fraction))
	member.rotation = Vector3(0, lerp_angle(yaw, 0.0, smoothstep(0.91, 1.0, phase)), 0)
	_pose_human_walk(member, stride_clock, movement)

func _pose_human_walk(member: Node3D, clock: float, movement: float) -> void:
	var swing: float = sin(clock) * clampf(movement, 0.0, 1.0)
	var left_leg: Node3D = member.get_node("LeftLeg")
	var right_leg: Node3D = member.get_node("RightLeg")
	var left_arm: Node3D = member.get_node("LeftArm")
	var right_arm: Node3D = member.get_node("RightArm")
	left_leg.rotation = Vector3(swing * 0.58, 0, 0)
	right_leg.rotation = Vector3(-swing * 0.58, 0, 0)
	left_arm.rotation = (left_arm.get_meta("rest_rotation") as Vector3) + Vector3(-swing * 0.43, 0, 0)
	right_arm.rotation = (right_arm.get_meta("rest_rotation") as Vector3) + Vector3(swing * 0.43, 0, 0)

func _build_incident_effects() -> void:
	crack_group = Node3D.new()
	crack_group.name = "WindowStressCracks"
	add_child(crack_group)
	for index in range(8):
		var crack: MeshInstance3D = _box(crack_group, Vector3(11.85, 32.0 + sin(index * 1.1) * 1.2, -3.0 + index * 0.8), Vector3(0.035, 0.025, 1.1), materials["white"])
		crack.rotation.x = -0.65 + index * 0.18
	broken_connection = Node3D.new()
	broken_connection.name = "ImpactRupture"
	add_child(broken_connection)
	for index in range(9):
		var beam: MeshInstance3D = _box(broken_connection, Vector3(13.0 + index * 0.5, 27.0 - index * 0.45, -4.0 + index * 0.4), Vector3(0.25, 6.0, 0.3), materials["metal"])
		beam.rotation_degrees = Vector3(index * 5, 0, -28 + index * 8)
	for index in range(12):
		var chip: MeshInstance3D = _box(broken_connection, Vector3(11.25, 30.08, -3.1 + index * 0.5), Vector3(0.3, 0.08, 0.22), materials["clear_glass"])
		chip.rotation.y = index * 0.91
	dust_group = Node3D.new()
	dust_group.name = "ImpactDust"
	add_child(dust_group)
	dust_group.position = Vector3(13.8, 31.0, -2.0)
	for index in range(5):
		_sphere(dust_group, Vector3(index * 1.3, sin(index) * 2.0, index * 2.1 - 3.5), Vector3(2.5, 3.2, 2.6), materials["dust"])
	for index in range(30):
		var pos: Vector3 = Vector3(12.15 + (index % 3) * 0.25, 31.0 + (index % 5) * 0.7, -4.0 + (index % 11) * 0.7)
		var piece: MeshInstance3D = _box(self, pos, Vector3(0.05, 0.16 + (index % 3) * 0.12, 0.24 + (index % 4) * 0.08), materials["clear_glass"] if index % 3 else materials["edge"])
		piece.name = "ImpactFragment%02d" % index
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		impact_fragments.append(piece)
		fragment_origins.append(pos)
	emergency_group = Node3D.new()
	emergency_group.name = "AfterImpactEmergencyLights"
	add_child(emergency_group)
	for yy in [24.0, 30.0]:
		for zz in [-3.0, 3.0]:
			_box(emergency_group, Vector3(4.7, yy + 4.7, zz), Vector3(0.65, 0.12, 0.18), materials["lit_red"])
			_light(emergency_group, Vector3(5.8, yy + 3.8, zz), Color("ff9d66"), 0.6, 9)
	# This short east corridor is genuinely rerouted, but the central rescue
	# cross, survivor socket and observation bay are never obstructed.
	route_obstacle = _box(self, Vector3(8.55, 29.1, -3.7), Vector3(5.3, 2.8, 0.8), materials["edge"], true)
	route_obstacle.name = "FallenArchiveCeiling"
	route_obstacle_body = route_obstacle.get_child(0) as StaticBody3D
	route_obstacle_body.collision_layer = 0
	route_obstacle_body.collision_mask = 0
	route_markers = Node3D.new()
	route_markers.name = "ArchiveDetourMarkers"
	add_child(route_markers)
	_label(route_markers, Vector3(7.8, 26.8, -2.9), "PASSAGE EST COUPÉ
CONTOURNER PAR LE NOYAU ←", 29, Color("f4c389"), 0.008)
	for zz in [-2.2, -3.2, -4.2, -5.2]:
		_box(route_markers, Vector3(4.7, 24.025, zz), Vector3(0.15, 0.035, 0.5), materials["lit_green"])
	for xx in [5.6, 6.4]:
		_box(route_markers, Vector3(xx, 24.025, -5.2), Vector3(0.5, 0.035, 0.15), materials["lit_green"])

func set_incident_player_position(player_position: Vector3) -> void:
	incident_player_position = player_position

func apply_incident(stage: String, stage_time: float) -> void:
	# Sampling any state twice yields the same geometry; rewind/restore is safe.
	# Only a witnessed impact starts the cosmetic settling tail. A direct load
	# into the stable aftermath restores an already settled dust state.
	var previous_stage: String = incident_stage
	if stage == "aftermath" and incident_stage != "aftermath":
		aftermath_dust_elapsed = 0.0 if incident_stage == "impact" else AFTERMATH_DUST_DURATION
	elif stage == "intact":
		aftermath_dust_elapsed = AFTERMATH_DUST_DURATION
	incident_stage = stage
	var t: float = maxf(stage_time, 0.0)
	var after_contact: bool = stage == "impact" or stage == "aftermath"
	if is_instance_valid(hesperie_sign):
		# The sign is torn away at contact; it must not intrude into Aube's rooms.
		hesperie_sign.visible = not after_contact
	var collapse_fraction: float = 0.0
	if stage == "collapse":
		collapse_fraction = smoothstep(0.0, 7.0, t)
	elif after_contact:
		collapse_fraction = 1.0
	var quake_sway: float = 0.0
	if stage == "quake":
		# A bounded, slow structural oscillation remains readable without flashes.
		quake_sway = sin(t * 4.7) * sin(minf(t / 6.0, 1.0) * PI) * 0.18
	elif stage == "impact":
		quake_sway = sin(t * 9.0) * exp(-t * 1.8) * 0.12
	if is_instance_valid(twin_tower):
		twin_tower.position = twin_origin + FINAL_SETTLEMENT * collapse_fraction
		twin_tower.rotation_degrees = Vector3(0, 0, FINAL_LEAN * collapse_fraction + quake_sway)
		if is_instance_valid(atmosphere) and is_instance_valid(atmosphere.water_material):
			atmosphere.water_material.set_shader_parameter("twin_pose", twin_tower.transform.affine_inverse())
	_sample_bravo_retreat(stage, t)
	for damage: Node3D in incident_damage:
		damage.visible = after_contact
	for pane: MeshInstance3D in breakable_glass:
		pane.visible = not after_contact
	if is_instance_valid(crack_group):
		crack_group.visible = stage == "quake" or stage == "collapse"
	if is_instance_valid(broken_connection):
		broken_connection.visible = after_contact
	if is_instance_valid(emergency_group):
		emergency_group.visible = after_contact
	for light: OmniLight3D in affected_lights:
		light.light_energy = 0.28 if after_contact else 0.95
	for practical: SpotLight3D in affected_practicals:
		practical.light_energy = 0.48 if after_contact else 1.35
	_update_incident_dust(stage, t)
	for index in range(impact_fragments.size()):
		var piece: MeshInstance3D = impact_fragments[index]
		var age: float = maxf(0, t - float(index % 6) * 0.055)
		piece.visible = stage == "impact" and age < 2.7
		# Fragments are cosmetic and fall outwards, not through the rescue path.
		piece.position = fragment_origins[index] + Vector3(0.4 + index % 4 * 0.35, 1.0 + index % 3 * 0.4, sin(index * 2.0) * 1.7) * age + Vector3(0, -4.8 * age * age, 0)
		piece.rotation = Vector3(age * (index % 3 + 1), age * 1.4, age * (index % 4 + 1))
	if is_instance_valid(route_obstacle):
		if stage == "intact":
			route_obstacle_activated = false
		var occupied: bool = _route_has_occupant()
		var fall_progress: float = clampf(t / 1.6, 0, 1) if stage == "impact" else 1.0
		route_obstacle.position.y = lerpf(29.1, 25.4, fall_progress * fall_progress)
		route_markers.visible = after_contact
		# The safety check applies only to the first landing. Once the barrier
		# has settled, approaching it must not make its collision disappear.
		if after_contact and fall_progress >= 1.0 and not occupied:
			route_obstacle_activated = true
		# Hide the opaque visual as well until an occupant leaves its envelope.
		route_obstacle.visible = after_contact and (route_obstacle_activated or not occupied)
		var should_block: bool = after_contact and fall_progress >= 1.0 and route_obstacle_activated
		var new_layer: int = 1 if should_block else 0
		if route_obstacle_body.collision_layer != new_layer:
			route_obstacle_body.set_deferred("collision_layer", new_layer)
			route_obstacle_body.set_deferred("collision_mask", new_layer)
	if previous_stage != stage and stage in ["aftermath", "intact"]:
		# Movers are excluded throughout the collapse. One bounded refresh also
		# reconciles the stable lighting after a direct save restore or rewind.
		refresh_static_lighting("incident_" + stage)

func _sample_bravo_retreat(stage: String, sample_time: float) -> void:
	# A single continuous prepared action follows the incident clock. Loading a
	# phase directly yields the same pose; no Tween, pathfinding or collider is used.
	var retreat: float = 0.0
	var clock: float = 0.0
	match stage:
		"warning":
			clock = clampf(sample_time, 0.0, 8.0)
			retreat = smoothstep(1.0, 8.0, clock) * 0.08
		"quake":
			clock = 8.0 + clampf(sample_time, 0.0, 6.0)
			retreat = 0.08 + smoothstep(0.0, 6.0, sample_time) * 0.76
		"collapse":
			clock = 14.0 + clampf(sample_time, 0.0, 2.2)
			retreat = 0.84 + smoothstep(0.0, 2.2, sample_time) * 0.16
		"impact", "aftermath":
			clock = 16.2
			retreat = 1.0
	var turn: float = smoothstep(1.0, 4.0, clock)
	if is_instance_valid(bravo_gallery):
		bravo_gallery.visible = stage != "impact" and stage != "aftermath"
		for index in range(bravo_members.size()):
			_pose_retreat_member(bravo_members[index], bravo_member_origins[index], Vector3(3.2, 0, -0.35 + index * 0.7), -PI / 2, retreat, turn, clock, index)
	if is_instance_valid(bravo_roof_team):
		bravo_roof_team.visible = stage != "impact" and stage != "aftermath"
		for index in range(bravo_roof_members.size()):
			_pose_retreat_member(bravo_roof_members[index], bravo_roof_origins[index], Vector3(5.0 + index * 0.6, 186, -5.8), 0.0, retreat, turn, clock, index + 2)

func _pose_retreat_member(member: Node3D, origin: Vector3, shelter: Vector3, initial_yaw: float, retreat: float, turn: float, clock: float, index: int) -> void:
	var direction: Vector3 = shelter - origin
	var stride: float = sin(clock * 8.5 + index) * 0.025 * sin(retreat * PI)
	member.position = origin.lerp(shelter, retreat) + Vector3(0, absf(stride), 0)
	member.rotation = Vector3(0, lerp_angle(initial_yaw, atan2(-direction.x, -direction.z), turn), stride)
	# Disappearance happens inside the authored shelter and says nothing about fate.
	member.visible = retreat < 0.985
	_pose_human_walk(member, clock * 8.5 + index, sin(retreat * PI))

func _update_incident_dust(stage: String, sample_time: float) -> void:
	if not is_instance_valid(dust_group):
		return
	if stage == "impact":
		dust_group.visible = true
		dust_group.scale = Vector3.ONE * clampf(0.25 + sample_time * 0.35, 0.25, 1.15)
	elif stage == "aftermath":
		dust_group.visible = aftermath_dust_elapsed < AFTERMATH_DUST_DURATION
		dust_group.scale = Vector3.ONE * clampf(1.15 - aftermath_dust_elapsed * 0.09, 0.25, 1.15)
	else:
		dust_group.visible = false
		dust_group.scale = Vector3.ONE * 0.25

func _route_has_occupant() -> bool:
	var blocked_volume: AABB = AABB(Vector3(5.35, 22.0, -4.65), Vector3(6.4, 6.0, 1.9))
	return blocked_volume.has_point(incident_player_position)

func _build_rain() -> void:
	rain = MultiMeshInstance3D.new()
	rain.name = "Rain"
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.012,0.55,0.012)
	mesh.material = materials["rain"]
	multi.mesh = mesh
	multi.instance_count = 420
	for index in range(420):
		var transform: Transform3D = Transform3D(Basis(Vector3.FORWARD,0.18),Vector3(rng.randf_range(-36,36),rng.randf_range(0,62),rng.randf_range(-36,36)))
		multi.set_instance_transform(index,transform)
	rain.multimesh = multi
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	rain_origin = Vector3(0,12,0)
	rain.position = rain_origin

func _interaction(parent: Node3D, pos: Vector3, kind: String, id_value: String, number: int, title: String, description: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = id_value
	parent.add_child(node)
	node.position = pos
	node.set_meta("kind",kind)
	node.set_meta("id",id_value)
	node.set_meta("floor",number)
	node.set_meta("title",title)
	node.set_meta("description",description)
	interactables.append(node)
	return node

func _human(parent: Node3D, pos: Vector3, clothing: Material, helmet: bool, identity := "") -> Node3D:
	var person: Node3D = Presentation.human(self, parent, pos, clothing, helmet, identity)
	mark_dynamic_lighting_branch(person)
	return person

func _supply_crate(parent: Node3D, pos: Vector3) -> void:
	_box(parent,pos+Vector3(0,0.38,0),Vector3(1.5,0.76,1.0),materials["orange"],true)
	_box(parent,pos+Vector3(0,0.81,0),Vector3(1.6,0.1,1.1),materials["dark"])
	for side: float in [-1.0, 1.0]:
		_box(parent,pos+Vector3(side*0.56,0.39,0),Vector3(0.074,0.78,1.02),materials["black_metal"])
		_box(parent,pos+Vector3(side*0.56,0.67,0.53),Vector3(0.15,0.22,0.064),materials["metal"])
		_box(parent,pos+Vector3(side*0.56,0.69,0.57),Vector3(0.08,0.10,0.026),materials["dark"])
		_box(parent,pos+Vector3(side*0.76,0.51,0),Vector3(0.065,0.09,0.48),materials["black_metal"])
	_box(parent,pos+Vector3(0,0.05,0),Vector3(1.56,0.10,1.06),materials["dark"])
	_box(parent,pos+Vector3(0,0.43,0.515),Vector3(0.12,0.43,0.02),materials["white"])
	_box(parent,pos+Vector3(0,0.43,0.52),Vector3(0.43,0.12,0.02),materials["white"])
	_label(parent,pos+Vector3(0,1.5,0),"SECOURS",26,Color("f3c184"),0.008)

func _chair(parent: Node3D, pos: Vector3, yaw: float, mat: Material) -> void:
	var chair: Node3D = Node3D.new()
	parent.add_child(chair)
	chair.position = pos
	chair.rotation.y = yaw
	_box(chair,Vector3(0,0.5,0),Vector3(0.75,0.15,0.8),mat,true)
	_box(chair,Vector3(0,0.95,0.34),Vector3(0.75,0.8,0.15),mat,true)
	for xx in [-0.27,0.27]:
		for zz in [-0.27,0.27]:
			_box(chair,Vector3(xx,0.25,zz),Vector3(0.07,0.5,0.07),materials["metal"])

func _planter(parent: Node3D, pos: Vector3) -> void:
	_cylinder(parent,pos+Vector3(0,0.35,0),0.5,0.7,materials["wood"],true)
	_cylinder(parent,pos+Vector3(0,1.2,0),0.08,1.6,materials["wood"])
	_sphere(parent,pos+Vector3(0,1.9,0),Vector3(0.85,1.0,0.85),materials["green"])

func _box(parent: Node3D, pos: Vector3, size_value: Vector3, material: Material, solid: bool = false) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size_value
	node.mesh = mesh
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.material_override = surface_library.local_variant(material) if CinematicLighting.branch_is_dynamic(parent) else material
	parent.add_child(node)
	node.position = pos
	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		var collider: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size_value
		collider.shape = shape
		body.add_child(collider)
		node.add_child(body)
	return node

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, solid: bool = false) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	node.mesh = mesh
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.material_override = surface_library.local_variant(material) if CinematicLighting.branch_is_dynamic(parent) else material
	parent.add_child(node)
	node.position = pos
	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		var collider: CollisionShape3D = CollisionShape3D.new()
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		collider.shape = shape
		body.add_child(collider)
		node.add_child(body)
	return node

func _sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	node.mesh = mesh
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.material_override = surface_library.local_variant(material) if CinematicLighting.branch_is_dynamic(parent) else material
	parent.add_child(node)
	node.position = pos
	node.scale = scale_value
	return node

func _label(parent: Node3D, pos: Vector3, text_value: String, font_size: int, color: Color, pixel_size: float = 0.01, billboard: bool = true) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text_value
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = Color("0c1c24")
	label.outline_size = 6
	label.no_depth_test = false
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# Gameplay annotations stay visible to the player, but never overlay
		# the diegetic backgrounds used by the menu and cinematic camera.
		label.layers = 2
	parent.add_child(label)
	label.position = pos
	return label

func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED if CinematicLighting.branch_is_dynamic(parent) else Light3D.BAKE_STATIC
	light.light_indirect_energy = 0.0 if light.light_bake_mode == Light3D.BAKE_DISABLED else 0.55
	light.light_volumetric_fog_energy = 0.15
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	parent.add_child(light)
	light.position = pos
	return light

func _ceiling_practical(parent: Node3D, pos: Vector3, color: Color, portable_shadow: bool) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.name = "PracticalEast" if portable_shadow else "PracticalWest"
	light.position = pos
	light.rotation_degrees.x = -90.0
	light.light_color = color
	light.light_energy = 1.35
	light.light_indirect_energy = 0.55
	light.light_volumetric_fog_energy = 0.35
	light.light_bake_mode = Light3D.BAKE_STATIC
	light.spot_range = 12.0
	light.spot_angle = 63.0
	light.spot_angle_attenuation = 0.6
	light.spot_attenuation = 1.2
	light.shadow_enabled = portable_shadow
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 0.65
	light.distance_fade_enabled = true
	light.distance_fade_begin = 24.0
	light.distance_fade_shadow = 17.0
	light.distance_fade_length = 8.0
	light.set_meta(CinematicLighting.PRACTICAL_SHADOW, portable_shadow)
	parent.add_child(light)
	return light

extends SceneTree
## Exercise real HUD input, navigation across decks and the live rescue handoff.
const Main = preload("res://scenes/main.tscn")
const Routes = preload("res://scripts/route_catalog.gd")

var checks := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame

func _run() -> void:
	var game := Main.instantiate()
	var save := "user://qa_plan_%d.json" % Time.get_ticks_usec()
	game.save_path = save
	game.preferences_path = save + ".cfg"
	root.add_child(game)
	var chart: Control = game.hud.rescue_map
	await _key(KEY_M)
	_check(not chart.enabled, "La carte doit rester fermée au menu.")
	game._start_new(271104)
	await _key(KEY_M)
	_check(not chart.enabled, "Le prologue garde la priorité.")
	await _key(KEY_E)
	for i in 12: await physics_frame
	var saved := FileAccess.get_file_as_bytes(save)
	await _key(KEY_M)
	_check(chart.visible and game.player.active and not game.paused, "Le plan s’ouvre pendant la marche.")
	_check(chart.target_id == "R31_30" and chart.sector == 31, "La première liaison part du toit.")
	var entry: Vector3 = Routes.for_id("R31_30").top_entry
	_check(chart.target_position.is_equal_approx(Vector2(entry.x, entry.z)), "La cible doit coïncider avec la station bleue.")
	_check(is_equal_approx(chart.distance, Vector2(game.player.position.x, game.player.position.z).distance_to(chart.target_position)), "La distance est horizontale.")
	_check(chart.get_global_rect().end.y < game.hud.health_bar.get_global_rect().position.y, "Le plan reste au-dessus des constantes vitales.")
	await _key(KEY_ESCAPE)
	_check(not chart.visible and not game.paused, "Échap range le plan sans ouvrir la pause.")
	await _key(KEY_M)
	await _key(KEY_B)
	_check(not chart.enabled and game.coastal_scope.visible, "Les jumelles remplacent le plan.")
	await _key(KEY_ESCAPE)
	await _key(KEY_M)
	await _key(KEY_J)
	_check(not chart.enabled and game.hud.journal_panel.visible, "Le journal reste seul à l’écran.")
	game._resume()
	_check(FileAccess.get_file_as_bytes(save) == saved, "La consultation du plan ne modifie pas le point sûr.")
	game.player.teleport_to_floor(30)
	game.player.rotation.y = -PI / 2
	await _key(KEY_M)
	_check(chart.heading == 90 and chart.sector == 30, "Le cap est mesuré depuis le nord géographique.")
	_check(chart.target_id == "survivor_30" and chart.target_position == Vector2(7,-6), "Ana est prioritaire au restaurant.")
	_check(chart.supplies.has(Vector2(-36, -4.5)), "La réserve ouest reste un repère facultatif.")
	var ana: Node3D = game.world.get_node("Floor30/survivor_30")
	game.player.position = ana.position + Vector3(0, 0.06, 1.65)
	game.player.rotation.y = 0.0
	for i in 5: await physics_frame
	game._interact_node(ana)
	game._update_hud()
	_check(game.carried == ana and chart.target_id == "beacon_30", "Le harnais redirige vers le treuil du même étage.")
	game.player.position = Vector3(3.9,36.06,0.8)
	for i in 5: await physics_frame
	game._interact_node(game.world.get_node("Floor30/beacon_30"))
	game._update_hud()
	_check(game.hoisting == ana and chart.target_id.is_empty(), "Aucune descente pendant le treuillage.")
	game._process_hoist(8.0)
	game._update_hud()
	_check(chart.target_id == "S30_29", "Après réception le plan indique l’escalier.")
	game.player.teleport_to_floor(29)
	game._update_hud()
	_check(chart.target_id == "observation_29", "Bravo attend à la baie Est.")
	game._pause()
	_check(not chart.enabled, "La pause ferme le plan.")
	_check_duplex(game, chart)
	game.free()
	for path in [save, save + ".cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await process_frame
	OS.delay_msec(180)
	await process_frame
	print(("PASS" if failed == 0 else "FAIL") + " rescue map: %d checks." % checks)
	quit(0 if failed == 0 else 1)

func _check_duplex(game: Node3D, chart: Control) -> void:
	var fixture: Dictionary = game.Residential.dormant_state()
	fixture["phase"] = "active"
	fixture["actions"] = ["care"]
	_check(game.residential.restore(fixture), "État avant le déverrouillage du duplex.")
	game.continuation.state.phase = "complete"
	game.commerce.state.phase = "complete"
	game._build_world(271104)
	game.player.teleport_to_floor(19)
	chart.sample(game.world, game.world_data.routes, game.player, 19, game._map_destination())
	_check(chart.target_id == "R19_18", "L’escalier fermé impose le rappel du duplex.")
	fixture["actions"].append("service_access")
	_check(game.residential.restore(fixture), "État après le déverrouillage du duplex.")
	game.residential_visuals.apply_state(game.residential.snapshot())
	chart.sample(game.world, game.world_data.routes, game.player, 19, "residential_person_marc")
	_check(chart.target_id == "S19_18", "L’ouverture sur place actualise le plan.")
	_check(game.residential.toggle_person("marc"), "Marc peut maintenant suivre.")
	game.residential_visuals.apply_state(game.residential.snapshot())
	var marc: Node3D = game.residential_visuals.people["marc"]
	game.player.teleport_to_floor(18)
	chart.sample(game.world, game.world_data.routes, game.player, 18, game._map_destination())
	_check(chart.target_id == "regroup_marc" and chart.target_position == Vector2(marc.position.x, marc.position.z), "Au-delà de cinq mètres, le plan ramène Alex à Marc.")
	game.player.position = marc.position + Vector3(0, 0, 4)
	chart.sample(game.world, game.world_data.routes, game.player, 18, game._map_destination())
	_check(chart.target_id == "S19_18", "L’escorte remonte par l’escalier.")
	game.player.teleport_to_floor(20)
	chart.sample(game.world, game.world_data.routes, game.player, 20, game._map_destination())
	_check(chart.target_id == "S20_19" and "Marc attend" in chart.target_name, "Un changement d’étage ne doit pas abandonner Marc.")
	marc.position = game.player.position + Vector3.RIGHT
	chart.sample(game.world, game.world_data.routes, game.player, 20, game._map_destination())
	_check(chart.target_id == "intake_marc" and chart.target_position.is_equal_approx(Vector2(-7.4, 7.2)), "La réception utilise le repère personnel de Marc.")
	var duo: Node3D = game.world.continuation_visuals
	game.player.teleport_to_floor(24)
	duo.arrived[0] = true
	duo.people[1].position = game.player.position + 6 * Vector3.RIGHT
	chart.sample(game.world, game.world_data.routes, game.player, 24, "intake_duo")
	_check(chart.target_id == "regroup_duo_1" and "Idris" in chart.target_name, "Idris reste localisable après l’arrivée de Léa.")
	duo.people[1].position = game.player.position + 5 * Vector3.RIGHT
	chart.sample(game.world, game.world_data.routes, game.player, 24, "intake_duo")
	_check(chart.target_id == "S25_24", "À cinq mètres exactement, le groupe peut avancer.")

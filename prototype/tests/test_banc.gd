extends SceneTree
## The smoothness bench: its arithmetic, its advice, a whole short run from the
## menu, and the menu given back exactly as it was. Also what the storeys hide.
const Bench = preload("res://scripts/banc.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", message)

func _run() -> void:
	var frames: PackedFloat32Array = []
	for i in 95: frames.append(10.0)
	for i in 5: frames.append(40.0)
	var one := Bench.summary("Essai", frames)
	_check(is_equal_approx(one.mean, 11.5) and is_equal_approx(one.slow, 40.0) and one.frames == 100, "Résumé : %s" % one)
	var fine: Array[Dictionary] = [{"title": "A", "slow": 15.0}]
	var heavy: Array[Dictionary] = [{"title": "A", "slow": 15.0}, {"title": "B", "slow": 50.0}]
	_check(Bench.advice(fine, true, 1.0).begins_with("Tout tient"), "Conseil sur une machine à l’aise.")
	var said := Bench.advice(heavy, true, 1.0)
	_check(said.contains("B") and said.contains("nuages") and said.contains("75 %"), "Conseil : " + said)
	_check(Bench.advice(heavy, false, 0.5).contains("déjà au plus léger"), "Conseil sans réglage restant.")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.preferences_path = "user://qa_banc_%d.cfg" % Time.get_ticks_usec()
	main.save_path = "user://qa_banc_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	await process_frame
	var menu: Control = main.hud.menu
	_check(menu.bench_button.visible, "Le banc manque dans les options.")
	main._open_bench()
	var bench: Control = main.comparison
	bench.span = 0.05
	bench.warm = 0.02
	_check(not menu.visible, "Le menu reste devant le banc.")
	for i in 900:
		await process_frame
		if not bench._running: break
	_check(bench.results.size() == Bench.STOREYS.size() + Bench.BELOW.size(), "%d vues mesurées." % bench.results.size())
	_check(bench.report().split("\n", false).size() == 3 + bench.results.size(), "Rapport incomplet : " + bench.report())
	_check(FileAccess.file_exists(Bench.REPORT), "Rapport non écrit.")
	_check(not root.disable_3d and main.menu_camera.current, "Le banc ne rend pas l’image du menu.")
	bench._close()
	await process_frame
	_check(menu.visible and not is_instance_valid(main.comparison), "Le menu ne revient pas.")
	# Mountain Hole opens over the menu and gives it back, record untouched.
	main._open_mountain()
	await process_frame
	var overlay: Node = root.get_node_or_null("ChapitreSportsA16")
	_check(overlay != null and overlay.chapter.campaign_key == "mountain_hole" and overlay.chapter.state.place.begins_with("M0"), "Mountain Hole ne s’ouvre pas depuis le menu.")
	_check(root.disable_3d and not main.hud.visible, "La tour reste dessinée derrière le chapitre.")
	overlay._on_return()
	for i in 3: await process_frame
	_check(not root.disable_3d and main.hud.visible and menu.is_visible_in_tree() and not root.has_node("ChapitreSportsA16"), "Le menu ne revient pas de Mountain Hole.")
	# Storeys out of sight leave the picture and nothing else.
	var world: Node3D = main.world
	world.show_floors_near(29)
	var state := func(number: int) -> Array:
		var group: Node3D = world.get_node("Floor%d/CoreFurniture" % number)
		var pieces := group.find_children("*", "GeometryInstance3D", true, false)
		return [group.is_visible_in_tree(), pieces.any(func(p: GeometryInstance3D) -> bool: return p.layers != 0)]
	_check(state.call(29) == [true, true] and state.call(28) == [true, true], "L’étage du joueur perd son mobilier.")
	_check(state.call(25) == [true, false], "Le mobilier du 25 est encore dessiné depuis le 29.")
	world.show_floors_near(0)
	_check(state.call(25) == [true, true], "Le mobilier du 25 ne revient pas.")
	var lots := world.find_children("Lot*", "MultiMeshInstance3D", true, false)
	_check(lots.size() > 20, "%d lots." % lots.size())
	var solid := 0
	for body: StaticBody3D in world.get_node("TraversalNetwork").find_children("*", "StaticBody3D", true, false):
		solid += int(body.is_inside_tree() and body.collision_layer != 0)
	_check(solid > 100, "Le regroupement a retiré des collisions : %d." % solid)
	DirAccess.remove_absolute(main.preferences_path)
	main.free()
	for i in 4:
		OS.delay_msec(40)
		await process_frame
	print("PASS banc: %d checks" % checks if failures == 0 else "%d failures" % failures)
	quit(mini(failures, 1))

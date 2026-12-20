extends SceneTree
## The surge reaches Aube before the later structural incident. Seeking the
## prologue and toggling a visit must both reconstruct the same two states.
const World = preload("res://scripts/world_builder.gd")
const Generator = preload("res://scripts/floor_generator.gd")
const Coast = preload("res://scripts/nacre_prologue_coast.gd")
const SEED := 271104
var world := World.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _restaurant() -> Dictionary:
	var room := world.get_node("Floor30/AileOuest")
	var energies := {}
	for lamp: Light3D in room.find_children("*", "Light3D", true, false):
		energies[lamp] = lamp.light_energy
	return {
		"sign": room.get_node("BarSign").transform,
		"service": room.get_node("TableService").is_visible_in_tree(),
		"opal": room.get_node("opalBoxMesh").material_override,
		"overlay": room.get_node("woodBoxMesh").material_overlay,
		"energies": energies,
	}

func _verify(damaged: bool, snapshot: Dictionary, context: String) -> void:
	_check(world.tsunami_damage.is_visible_in_tree() == damaged, context + " · état des débris")
	var kitchen: Node3D = world.commerce_visuals
	_check(kitchen._scorch.visible == damaged, context + " · suie sur les carreaux")
	_check(kitchen.fire_group.visible == damaged and kitchen.smoke_group.visible == damaged and kitchen.fire_light.visible == damaged, context + " · foyer des cuisines")
	var statue: Node3D = world.continuation_visuals.sculpture
	var shape := statue.find_children("*", "CollisionShape3D", true, false).front() as CollisionShape3D
	var size: Vector3 = shape.shape.size
	var bounds: AABB = shape.global_transform * AABB(-size * 0.5, size)
	_check(is_equal_approx(bounds.position.y, -6.0) and is_equal_approx(bounds.size.y, 1.1 if damaged else 4.1), context + " · socle au contact de la dalle de l’exposition")
	_check(_restaurant() == snapshot, context + " · enseigne, service, revêtements et circuits du restaurant")
	for branch in ["UnplayableLowerTowerFacade", "HesperieLowerShaft", "HesperieTower/HesperieExterior"]:
		var panes := world.get_node(branch).find_children("CurtainWall*", "MeshInstance3D", true, false)
		var correct := not panes.is_empty()
		for pane: MeshInstance3D in panes:
			var glass := pane.material_override as ShaderMaterial
			correct = correct and glass != null and glass.shader == world.TowerExterior.GLASS and glass.get_shader_parameter("storm_damage") == damaged
		_check(correct, context + " · vitrage de " + branch)

func _run() -> void:
	root.add_child(world)
	world.build(SEED, Generator.generate(SEED), true, true, true)
	world.set_process(false)
	var layer := world.get_node("TsunamiDamage")
	var initial_nodes := world.find_children("*", "", true, false)
	var initial_state := world.rng.state
	var targets := world.interactables.duplicate()
	_check(layer.get_child_count() == 15, "Une seule couche par palier du toit au A17.")
	for n in range(31, 16, -1):
		var deck := layer.get_node_or_null("A%d" % n) as Node3D
		_check(deck != null and is_equal_approx(deck.global_position.y, world.Routes.floor_height(n)), "Altitude A%d" % n)
		_check(deck != null and not deck.find_children("*", "MultiMeshInstance3D", true, false).is_empty(), "Débris A%d" % n)
	_check(layer.find_children("*", "CollisionObject3D", true, false).is_empty(), "Les dégâts restent sans collision.")
	var wrecked := _restaurant()
	_verify(true, wrecked, "Reprise après la vague")
	world.sample_prologue_coast(&"sunny")
	var clean := _restaurant()
	_verify(false, clean, "Nacre au soleil")
	_check(clean.service and not wrecked.service and clean.sign.origin.y > wrecked.sign.origin.y and clean.sign.basis != wrecked.sign.basis, "Service rangé et enseigne suspendue après le choc.")
	_check(clean.opal != wrecked.opal and clean.overlay == null and wrecked.overlay != null, "Opalines éteintes et dépôts de la tempête.")
	var dimmed := 0
	var protected := 0
	for lamp: Light3D in clean.energies:
		if lamp.position.x > 0 or lamp.position.distance_to(Vector3(-36,2,-3.6)) < 2:
			protected += 1
			_check(wrecked.energies[lamp] == clean.energies[lamp] and lamp.light_energy > 0, "Les secours et la baie restent éclairés.")
		elif wrecked.energies[lamp] < clean.energies[lamp]:
			dimmed += 1
	_check(dimmed > 0 and protected > 0, "Les circuits du restaurant sont indépendants.")
	var hit := inverse_lerp(Coast.OFFSHORE, Coast.INLAND, 0.0)
	for sample in [[&"typhoon", 0.0, false], [&"wave", hit - 0.001, false], [&"wave", hit + 0.001, true],
			[&"wave", 1.0, true], [&"wave", 0.0, false], [&"aftermath", 0.0, true], [&"sunny", 0.0, false]]:
		world.sample_prologue_coast(sample[0], sample[1])
		_verify(sample[2], wrecked if sample[2] else clean, "%s %.3f" % [sample[0], sample[1]])
		_check(world.incident_stage == "intact" and not world.route_obstacle_activated, "La vague ne provoque pas la réplique.")
	world.sample_prologue_coast(&"aftermath")
	for stage in ["quake", "collapse", "impact", "aftermath", "intact"]:
		world.apply_incident(stage, 3.0)
		_verify(true, wrecked, stage)
		var pose := world.twin_tower.transform
		var obstacle := world.route_obstacle_body.collision_layer
		for enabled in [false, false, true, true]:
			world.set_tsunami_damage(enabled)
			_verify(enabled, wrecked if enabled else clean, stage)
			_check(world.incident_stage == stage and world.twin_tower.transform == pose and world.route_obstacle_body.collision_layer == obstacle, "La visite conserve Hespérie et le passage A28 pendant " + stage)
	_check(initial_nodes == world.find_children("*", "", true, false), "Aucun nœud créé, remplacé ou supprimé par les transitions.")
	_check(targets == world.interactables, "Les cibles de la mission restent identiques.")
	_check(world.rng.seed == SEED and world.rng.state == initial_state, "Les transitions préservent la graine et le flux aléatoire du monde.")
	var kitchen: Node3D = world.commerce_visuals
	kitchen.apply_state({"phase":"active","actions":["blanket"]})
	world.set_tsunami_damage(false)
	_check(not kitchen.blanket_mesh.visible and not kitchen.smoke_exposure(Vector3(6,-18,2)), "La visite intacte conserve une cuisine froide.")
	world.set_tsunami_damage(true)
	_check(not kitchen.fire_group.visible and kitchen.blanket_mesh.visible, "Retour sans rallumer le feu éteint par le joueur.")
	world.free()
	print(("PASS" if failures == 0 else "FAIL") + " tsunami damage: %d checks." % checks)
	quit(0 if failures == 0 else 1)

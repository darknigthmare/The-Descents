extends Node3D
## What the wave did to the way down. Each floor stays a straight walk while the
## tower is intact; afterwards collapsed slabs cut that line and the crew has to
## go round through the galleries and rooms, crawl, or open a way with the axe.
## All cuts are axis-aligned, so the same table feeds collisions, plan and tests.
const Routes = preload("res://scripts/route_catalog.gd")
const Kit = preload("res://scripts/damage_kit.gd")
const Batches = preload("res://scripts/fixture_batches.gd")

var height := 5.4
const THICKNESS := 1.0
const CRAWL := Vector2(1.5, 1.22) # Clear width and height, body 0.68 × 1.10 m.
const GATE := Vector2(1.6, 2.25)
const BREACH := Vector2(1.9, 2.35)
const NEAR_STOREYS := 10.0
const DEEP := 2.6 # Length of a crawl under the slabs.

## Cuts: [from, to] seals; [from, to, "crawl"|"axe", metres along, id, open side].
## Open side is the only side the axe can reach, zero for both.
const CUTS := {
	# First lesson: the bar side is cut, crawl to Ana, then cut a way to the stairs.
	30: [
		[Vector2(-2.7, 3.2), Vector2(-16, 3.2)], [Vector2(-16, 3.2), Vector2(-16, 30)],
		[Vector2(-2.7, -3.2), Vector2(-16, -3.2)], [Vector2(-16, -3.2), Vector2(-16, -30), "crawl", 13.6],
		[Vector2(2.7, 3.2), Vector2(12, 3.2), "axe", 2.0, "ruin_30_stairs", Vector2.ZERO]],
	# Suite to suite: 12905 is jammed, so enter through 12906.
	29: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2)], [Vector2(-2.7, -3.2), Vector2(-18, -3.2)],
		[Vector2(2.7, -3.2), Vector2(12, -3.2)], [Vector2(-23, 10), Vector2(-18, 10)],
		[Vector2(-23.4, 13.4), Vector2(-23.4, 16.6)]],
	28: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2)], [Vector2(2.7, 3.2), Vector2(12, 3.2), "axe", 2.0, "ruin_28_return", Vector2.DOWN],
		[Vector2(-23, 8), Vector2(-18, 8)], [Vector2(-12, 3.7), Vector2(-12, 30), "crawl", 20.6]],
	# Breathing space: one barricade, whichever way you come.
	27: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2), "axe", 8.0, "ruin_27_garden", Vector2.ZERO]],
	26: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2)], [Vector2(2.7, 3.2), Vector2(12, 3.2), "axe", 2.0, "ruin_26_return", Vector2.DOWN],
		[Vector2(-23, 8), Vector2(-18, 8)], [Vector2(-12, 3.7), Vector2(-12, 30), "axe", 12.3, "ruin_26_lockers", Vector2.ZERO],
		[Vector2(-26.2, 0), Vector2(-26.2, 30), "crawl", 21.5]],
	24: [
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2)], [Vector2(2.7, 3.2), Vector2(12, 3.2)],
		[Vector2(-23, -8), Vector2(-18, -8), "crawl", 2.5]],
	# A ring of three different obstacles around the core.
	23: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2)], [Vector2(-2.7, -3.2), Vector2(-18, -3.2), "crawl", 9.0],
		[Vector2(2.7, -3.2), Vector2(12, -3.2), "axe", 2.0, "ruin_23_ring", Vector2.ZERO],
		[Vector2(2.7, 3.2), Vector2(12, 3.2), "crawl", 2.0],
		[Vector2(-23, 8), Vector2(-18, 8)], [Vector2(-23, -8), Vector2(-18, -8)]],
	22: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2)], [Vector2(2.7, 3.2), Vector2(12, 3.2)],
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2)], [Vector2(-23, 12), Vector2(-18, 12)],
		[Vector2(-26.2, 0), Vector2(-26.2, 15), "crawl", 3.4]],
	21: [
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2), "axe", 1.7, "ruin_21_service", Vector2.DOWN],
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2), "axe", 1.7, "ruin_21_kitchen", Vector2.ZERO],
		[Vector2(2.7, 3.2), Vector2(12, 3.2)], [Vector2(-23, -8), Vector2(-18, -8)],
		[Vector2(-26.2, -30), Vector2(-26.2, -10), "axe", 4.2, "ruin_21_stock", Vector2.ZERO]],
	20: [
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2), "axe", 1.7, "ruin_20_service", Vector2.ZERO]],
	19: [
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2), "axe", 1.7, "ruin_19_library", Vector2.DOWN],
		[Vector2(2.7, -3.2), Vector2(12, -3.2)], [Vector2(-23, -8), Vector2(-18, -8)],
		[Vector2(-26.2, -30), Vector2(-26.2, -10), "crawl", 4.2]],
	18: [
		[Vector2(-2.7, 3.2), Vector2(-18, 3.2), "axe", 1.7, "ruin_18_salon", Vector2.UP],
		[Vector2(2.7, 3.2), Vector2(12, 3.2)], [Vector2(-23, 8), Vector2(-18, 8)],
		[Vector2(-26.2, -30), Vector2(-26.2, 0), "crawl", 8.0]],
	17: [
		[Vector2(-2.7, -3.2), Vector2(-18, -3.2), "axe", 1.7, "ruin_17_relay", Vector2.DOWN],
		[Vector2(2.7, -3.2), Vector2(12, -3.2)], [Vector2(-23, -8), Vector2(-18, -8)],
		[Vector2(-26.2, -10), Vector2(-26.2, 10), "axe", 16.0, "ruin_17_racks", Vector2.ZERO]]
}
## Room partitions knocked through: x of the hole, z of the partition.
const BREACHES := {
	29: [Vector2(-40.3, 20), Vector2(-26.0, 10)], 28: [Vector2(-57.4, 10)], 26: [Vector2(-57.4, 0)],
	24: [Vector2(-57.4, 0)], 22: [Vector2(-57.4, 15)], 21: [Vector2(-57.4, -10)],
	19: [Vector2(-57.4, -10)], 18: [Vector2(-57.4, 0)], 17: [Vector2(-57.4, -10)]
}
## Beams across the crushed lift shaft: height above the lower deck, blocked side.
const CHOKES := {
	"R31_30": [[3.2, -1]], "R29_28": [[4.3, 1], [2.0, -1]], "R27_26": [[4.3, -1], [2.0, 1]],
	"R24_23": [[4.3, 1], [2.0, -1]], "R22_21": [[4.3, -1], [2.0, 1]]
}
## Crawls that come down behind the crew. The same shock frees the barricade
## named here from both sides, so either end of the floor keeps a way out.
const FALLS := {28: "ruin_28_return", 26: "ruin_26_return", 19: "ruin_19_library", 18: "ruin_18_salon"}
const TITLES := {
	"ruin_30_stairs": "Dégager l’accès à l’escalier", "ruin_28_return": "Rouvrir le raccourci vers le treuil",
	"ruin_27_garden": "Dégager l’allée du jardin", "ruin_26_return": "Rouvrir le raccourci vers le treuil",
	"ruin_26_lockers": "Dégager le passage des vestiaires", "ruin_23_ring": "Ouvrir la salle d’exposition",
	"ruin_21_service": "Rouvrir le passage de service", "ruin_21_kitchen": "Dégager l’accès aux fourneaux",
	"ruin_21_stock": "Dégager la réserve", "ruin_17_racks": "Dégager la salle des baies",
	"ruin_20_service": "Rouvrir la galerie du refuge", "ruin_19_library": "Rouvrir le passage de la bibliothèque",
	"ruin_18_salon": "Rouvrir le passage du salon", "ruin_17_relay": "Rouvrir le passage du relais"
}

## Five blocks come first, then the broken plates of flooring.
const PLATES := 6
static var _chunk_mesh: Array[ArrayMesh] = []
var gates := {}
var falls := {}
var targets: Array[Node3D] = []
var revision := 0
var active := false
var _world: Node3D
var _roots: Array[Node3D] = []
var _bodies: Array[StaticBody3D] = []
var _panels: Array[MeshInstance3D] = []
var _cleared: Array = []
var _finishes := {}
var _rng := RandomNumberGenerator.new()
var _heaps := []

static func actions() -> Dictionary:
	var result := {}
	for floor_number: int in CUTS:
		for cut: Array in CUTS[floor_number]:
			if cut.size() > 4:
				result[cut[4]] = {"floor": floor_number, "tool": "fire_axe", "duration": 3.2, "title": TITLES[cut[4]], "reward": "none", "after_impact": false,
					"message": "Passage dégagé. Il reste ouvert dans les deux sens."}
	return result

## Centre and axes of the way through a cut, in deck coordinates.
static func passage(cut: Array) -> Dictionary:
	if cut.size() < 4:
		return {}
	var along: Vector2 = (cut[1] - cut[0]).normalized()
	return {"at": cut[0] + along * cut[3], "along": along, "across": Vector2(absf(along.y), absf(along.x)), "kind": cut[2],
		"id": cut[4] if cut.size() > 4 else "", "side": cut[5] if cut.size() > 5 else Vector2.ZERO}

func build(world: Node3D) -> void:
	name = "Ruins"
	_world = world
	_prepare(world.surface_library)
	_finishes["tape"] = world.materials["yellow"]
	_finishes["stick"] = world.materials["lit_green"]
	for number: int in CUTS:
		if world.floor_heights.has(number):
			_floor(number)
	for route: Dictionary in Routes.all_routes(world.continuation_enabled, world.commerce_enabled, world.residential_enabled):
		if CHOKES.has(route.id):
			_shaft(route)
	for wing: Node in world.find_children("AileOuest", "Node3D", true, false):
		for panel: Node in wing.get_children():
			if panel.has_meta("breach"):
				_panels.append(panel)
	_apply()

## The same collapses for a chapter that owns its floor: plain cuts, local origin.
func wall_off(library: RefCounted, cuts: Array, seed_value: int, ceiling: float) -> void:
	name = "Ruins"
	height = ceiling
	_prepare(library)
	_rng.seed = 77003 + seed_value
	var site := _root(self, "Effondrements", global_position.y)
	for cut: Array in cuts:
		# An optional third value leaves that much clearance under the slabs.
		_mass(site, cut[0], cut[1], cut[2] if cut.size() > 2 else 0.0, THICKNESS)
	_flush(site)
	_apply()

func _prepare(library: RefCounted) -> void:
	_finishes = Kit.palette()
	for entry: Array in [["concrete", "a9a49b"], ["core", "8b857b"], ["plaster", "c3b8a4"]]:
		var stone := ShaderMaterial.new()
		stone.shader = preload("res://shaders/rubble.gdshader")
		stone.set_shader_parameter("surface", library.get_surface("salt_concrete").albedo_texture)
		stone.set_shader_parameter("tint", Color(entry[1]))
		_finishes[entry[0]] = stone
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("1d1b19")
	dark.roughness = 1.0
	_finishes["void"] = dark
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color("5b3524")
	rust.roughness = 0.85
	_finishes["rust"] = rust
	_finishes["wood"] = library.get_surface("smoked_oak", Color("a88468"))
	if _chunk_mesh.is_empty():
		for i in 5:
			_chunk_mesh.append(_chunk(911 + i))
		for i in PLATES:
			_chunk_mesh.append(_plate(4021 + i))

func dynamic_roots() -> Array:
	return _roots + _panels

func is_ancestor(node: Node) -> bool:
	return _roots.any(func(root: Node3D) -> bool: return root.is_ancestor_of(node))

func set_damage(enabled: bool) -> void:
	if active != enabled:
		active = enabled
		_apply()

## Cleared barricades and fallen crawls come from the checkpoint ledger.
func sync(done: Array) -> void:
	var cleared := done.filter(func(id: Variant) -> bool: return gates.has(id) or falls.has(id))
	if cleared != _cleared:
		_cleared = cleared
		_apply()

func can_reach(id: String, point: Vector3) -> bool:
	if not gates.has(id):
		return true
	var side := open_side(id)
	return side == Vector2.ZERO or Vector2(point.x - gates[id].node.global_position.x, point.z - gates[id].node.global_position.z).dot(side) > 0.0

## The only face the axe can work from, zero once an aftershock shook it loose.
func open_side(id: String) -> Vector2:
	return Vector2.ZERO if falls.values().any(func(fall: Dictionary) -> bool: return fall.gate == id and has_fallen(fall.id)) else gates[id].side

func has_fallen(id: String) -> bool:
	return id in _cleared

## Two storeys away the slabs hide everything: only draw the nearest collapses.
func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if active and camera:
		for root in _roots:
			root.visible = absf(camera.global_position.y - root.global_position.y - 3.0) < NEAR_STOREYS

func _apply() -> void:
	revision += 1
	for root in _roots:
		root.visible = active
	for body in _bodies:
		body.collision_layer = 1 if active else 0
	for panel in _panels:
		panel.visible = not active
		panel.get_child(0).collision_layer = 0 if active else 1
	for id: String in falls:
		var down := has_fallen(id)
		falls[id].body.collision_layer = 1 if active and down else 0
		falls[id].plug.visible = down
	for id: String in gates:
		var done := id in _cleared
		var gate: Dictionary = gates[id]
		gate.body.collision_layer = 1 if active and not done else 0
		gate.stack.visible = not done
		gate.waste.visible = done
		gate.node.set_meta("used", done or not active)

func _root(parent: Node3D, title: String, y: float) -> Dictionary:
	var root := Node3D.new()
	root.name = title
	parent.add_child(root)
	root.global_position = Vector3(0, y, 0)
	var body := StaticBody3D.new()
	body.name = "Collapse"
	root.add_child(body)
	_roots.append(root)
	_bodies.append(body)
	_heaps = []
	for mesh in _chunk_mesh:
		_heaps.append({})
	return {"root": root, "body": body, "kit": Kit.new(roundi(y) + 400)}

func _floor(number: int) -> void:
	_rng.seed = 77003 + number
	var site := _root(_world.get_node("Floor%d" % number), "Ruins", Routes.floor_height(number))
	for cut: Array in CUTS[number]:
		_cut(site, number, cut)
	for hole: Vector2 in BREACHES.get(number, []):
		_ragged_hole(site, hole)
	_flush(site)
	if FALLS.has(number):
		_fall(number)

## The plug of a crawl, built once and kept out of the way until it drops.
func _fall(number: int) -> void:
	var way := {}
	for cut: Array in CUTS[number]:
		var found := passage(cut)
		if found.get("kind", "") == "crawl":
			way = found
	var site := _root(_world.get_node("Floor%d" % number), "Fall", Routes.floor_height(number))
	var across := Vector3(way.across.x, 0, way.across.y)
	var along := Vector3(absf(way.along.x), 0, absf(way.along.y))
	var at := Vector3(way.at.x, 0, way.at.y)
	_collide(site.body, at + Vector3.UP * CRAWL.y * 0.5, along * CRAWL.x + across * DEEP + Vector3.UP * CRAWL.y)
	for i in 42:
		var size := _rng.randf_range(0.42, 0.85)
		var p := at + along * _rng.randf_range(-0.62, 0.62) + across * _rng.randf_range(-1.35, 1.35) + Vector3.UP * (0.14 + 0.33 * (i % 4))
		_lump("concrete" if i % 4 else "plaster", p, Vector3(size, size * 0.62, size * 0.8), _tumble(0.5), -1, _rng.randf_range(0.6, 1.0))
	for side: float in [-1.0, 1.0]:
		for i in 14:
			var size := _rng.randf_range(0.12, 0.34)
			_lump("core", at + along * _rng.randf_range(-0.9, 0.9) + across * side * (DEEP * 0.5 + absf(_rng.randfn(0.1, 0.3))) + Vector3.UP * size * 0.3, Vector3(size, size * 0.7, size), _tumble(0.6))
	var plug := Node3D.new()
	plug.name = "Plug"
	site.root.add_child(plug)
	var floor_root: Node3D = site.root
	site.root = plug
	_flush(site)
	# Fresh cracks fan out from both mouths before anything moves.
	var warning := Kit.new(number + 900)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var start := at + across * side * (DEEP * 0.5 - 0.2) + along * (i - 2) * 0.3
			warning.crack(start, start + across * side * _rng.randf_range(1.2, 2.6) + along * (i - 2) * _rng.randf_range(0.3, 0.8), 0.05)
	warning.flush(floor_root, _finishes)
	var id := "fall_%d" % number
	falls[id] = {"id": id, "floor": number, "at": at + Vector3.UP * Routes.floor_height(number), "across": way.across, "along": way.along.abs(), "gate": FALLS[number], "body": site.body, "plug": plug}

func _flush(site: Dictionary) -> void:
	site.kit.flush(site.root, _finishes)
	for i in _heaps.size():
		for finish: String in _heaps[i]:
			var poses: Array = _heaps[i][finish]
			var geometry := MultiMesh.new()
			geometry.transform_format = MultiMesh.TRANSFORM_3D
			geometry.use_colors = true
			geometry.mesh = _chunk_mesh[i]
			geometry.instance_count = poses.size()
			for n in poses.size():
				geometry.set_instance_transform(n, poses[n][0])
				geometry.set_instance_color(n, poses[n][1])
			var batch := MultiMeshInstance3D.new()
			batch.name = "Rubble_%s_%d" % [finish, i]
			batch.multimesh = geometry
			batch.material_override = _finishes[finish]
			site.root.add_child(batch)

func _collide(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	body.add_child(shape)

func _cut(site: Dictionary, number: int, cut: Array) -> void:
	var from: Vector2 = cut[0]
	var to: Vector2 = cut[1]
	var way := passage(cut)
	if way.is_empty():
		_mass(site, from, to, 0.0, THICKNESS)
		return
	var half: float = (CRAWL.x if way.kind == "crawl" else GATE.x) * 0.5
	_mass(site, from, way.at - way.along * half, 0.0, THICKNESS)
	_mass(site, way.at + way.along * half, to, 0.0, THICKNESS)
	if way.kind == "crawl":
		_crawl(site, way)
	else:
		_barricade(site, number, way)

## Everything below fills the collider exactly, with a low skirt of rubble beside it.
func _mass(site: Dictionary, from: Vector2, to: Vector2, base: float, thick: float) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var along := (to - from) / length
	var across := Vector2(absf(along.y), absf(along.x))
	var middle := (from + to) * 0.5
	var size := Vector3(absf(along.x) * length + across.x * thick, height - base, absf(along.y) * length + across.y * thick)
	_collide(site.body, Vector3(middle.x, base + size.y * 0.5, middle.y), size)
	var yaw := atan2(-along.y, along.x)
	var frame := Basis(Vector3.UP, yaw)
	var origin := Vector3(from.x, 0, from.y)
	# A dark heart, then the floors above lying in torn plates, one on the other.
	site.kit.box("void", Vector3(middle.x, base + size.y * 0.5 + 0.02, middle.y), Vector3(length - 0.06, size.y - 0.04, thick * 0.34), frame)
	var columns := maxi(1, roundi(length / 1.55))
	var shelf := 0.44
	for column in columns:
		for row in ceili((height - base) / shelf):
			for side: float in [-1.0, 1.0]:
				if _rng.randf() < 0.07 and row > 1:
					continue
				var y := base + (row + 0.42) * shelf
				var reach := lerpf(0.30, 0.10, y / height) if base == 0.0 else 0.10
				var local := Vector3((column + 0.5 + (0.5 if row % 2 else 0.0) * side + _rng.randf_range(-0.2, 0.2)) * length / columns, y, side * thick * 0.25 + side * _rng.randf_range(-0.08, 0.6) * reach)
				var extent := Vector3(minf(_rng.randf_range(1.0, 2.1), length), _rng.randf_range(0.20, 0.36), thick * _rng.randf_range(0.55, 0.85))
				local.x = clampf(local.x, extent.x * 0.47, maxf(length - extent.x * 0.47, extent.x * 0.47))
				var sag := side * _rng.randf_range(-0.12, 0.62) if base == 0.0 or row > 0 else 0.0
				var pose := frame * Basis.from_euler(Vector3(sag, _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.2)))
				_lump("plaster" if _rng.randf() < 0.16 else "concrete", origin + frame * local, extent, pose, -1, _rng.randf_range(0.62, 1.0))
				var edge := origin + frame * local + pose * Vector3(_rng.randf_range(-0.4, 0.4), 0, side * extent.z * 0.46)
				if row % 3 == 0:
					for bar in 3:
						var tie := edge + pose.x * (bar - 1) * 0.19
						site.kit.beam("rust", tie, tie + pose * Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.22, 0.08), side * _rng.randf_range(0.12, 0.34)), 0.018, 0.018)
				# Blocks and boards caught between two plates.
				if _rng.randf() < 0.55:
					var s := _rng.randf_range(0.22, 0.52)
					_lump("core", origin + frame * (local + Vector3(_rng.randf_range(-0.6, 0.6), shelf * 0.5, side * 0.10)), Vector3(s, s * 0.8, s * 0.9), _tumble(0.7), -1, _rng.randf_range(0.55, 0.9))
				if _rng.randf() < 0.14:
					site.kit.box("wood", edge + Vector3.UP * 0.1, Vector3(_rng.randf_range(0.7, 1.5), 0.035, 0.16), pose * Basis.from_euler(Vector3(0.3 * side, _rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.5, 0.5))))
	# The storey above lies folded into the gap: long slabs, bars and torn ducts.
	var slabs := ceili(length / 2.7)
	for i in slabs:
		var side := -1.0 if (i + roundi(from.x)) % 2 else 1.0
		var x := (i + 0.5) * length / slabs
		var width := minf(length / slabs * 0.94, 2.5)
		var low := maxf(base + 0.12, 0.1)
		var foot := origin + frame * Vector3(x, low, side * (thick * 0.5 + 0.02))
		var head := origin + frame * Vector3(x + _rng.randf_range(-0.4, 0.4), height - 0.1, -side * thick * 0.42)
		var axis := (head - foot).normalized()
		var normal := (frame.x).cross(axis).normalized()
		var pose := Basis(axis.cross(normal), axis, normal) * Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05))
		_lump("concrete" if i % 3 else "plaster", (foot + head) * 0.5, Vector3(width, foot.distance_to(head) * _rng.randf_range(0.72, 0.98), 0.24), pose)
		for bar in 4:
			var root := foot.lerp(head, 0.97) + pose.x * (bar - 1.5) * width * 0.22
			site.kit.beam("iron", root, root - axis * _rng.randf_range(0.4, 0.9) + normal * side * _rng.randf_range(0.25, 0.6), 0.022, 0.022)
		if i % 2 == 0:
			var a := origin + frame * Vector3(x - 0.9, 4.9, side * thick * 0.55)
			site.kit.beam("iron", a, a + frame * Vector3(1.9, -1.7, side * 0.12), 0.24, 0.16)
			site.kit.cable(a + Vector3.UP * 0.45, a + frame * Vector3(2.1, 0.4, 0), 1.3)
	if base > 0.0:
		return
	for i in roundi(length * 4.0):
		var side := -1.0 if i % 2 else 1.0
		var reach := absf(_rng.randfn(0.0, 0.26))
		var s := _rng.randf_range(0.16, 0.46) * (1.0 - minf(reach, 0.7) * 0.8)
		var p := origin + frame * Vector3(_rng.randf() * length, s * 0.28, side * (thick * 0.5 + reach))
		_lump("concrete" if i % 3 else "core", p, Vector3(s, s * 0.7, s * 0.85), _tumble(0.6))

func _lump(finish: String, at: Vector3, size: Vector3, pose: Basis, form := -1, shade := 0.9) -> void:
	var draw := _rng.randi()
	if form < 0:
		form = draw % 5
		if size.z < size.y * 0.5: # A slab on edge lies along its thin side.
			pose = pose * Basis(Vector3.RIGHT, PI * 0.5)
			size = Vector3(size.x, size.z, size.y)
		if size.y < maxf(size.x, size.z) * 0.5:
			form = 5 + draw % PLATES
	var group: Dictionary = _heaps[form]
	if not group.has(finish):
		group[finish] = []
	group[finish].append([Transform3D(pose.scaled_local(size), at), Color(shade, shade * 0.985, shade * 0.96)])

func _tumble(amount: float) -> Basis:
	return Basis.from_euler(Vector3(_rng.randf_range(-amount, amount), _rng.randf_range(-PI, PI) * minf(1.0, amount), _rng.randf_range(-amount, amount)))

func _crawl(site: Dictionary, way: Dictionary) -> void:
	var across := Vector3(way.across.x, 0, way.across.y)
	var along := Vector3(absf(way.along.x), 0, absf(way.along.y))
	var at := Vector3(way.at.x, 0, way.at.y)
	# Slabs over the passage and two banks: nothing to stand up in before the end.
	_mass(site, way.at - way.along * CRAWL.x * 0.5, way.at + way.along * CRAWL.x * 0.5, CRAWL.y, DEEP)
	for side: float in [-1.0, 1.0]:
		var center := at + along * side * (CRAWL.x * 0.5 + 0.35)
		_collide(site.body, center + Vector3.UP * 1.1, along * 0.7 + across * DEEP + Vector3.UP * 2.2)
		for i in 27:
			var level := floori(i / 3.0)
			var plate := along * _rng.randf_range(0.72, 1.0) + across * _rng.randf_range(0.8, 1.3) + Vector3.UP * _rng.randf_range(0.20, 0.32)
			_lump("plaster" if i % 7 == 0 else "concrete", center + along * side * 0.08 + across * ((i % 3) - 1) * _rng.randf_range(0.70, 0.95) + Vector3.UP * (0.13 + level * 0.255), plate, _tumble(0.10), -1, _rng.randf_range(0.6, 1.0))
	var lid := along * (CRAWL.x + 0.9) + across * (DEEP + 0.3) + Vector3.UP * 0.26
	_lump("concrete", at + Vector3.UP * (CRAWL.y + 0.15), lid, Basis.IDENTITY, 1)
	for side: float in [-1.0, 1.0]:
		var mouth := at + across * side * (DEEP * 0.5 + 0.12)
		site.kit.beam("stick", mouth - along * 0.55 + Vector3.UP * 0.05, mouth - along * 0.25 + Vector3.UP * 0.05, 0.035, 0.035)
		site.kit.beam("iron", mouth - along * 0.7 + Vector3.UP * 1.2, mouth + along * 0.7 + Vector3.UP * 1.28, 0.10, 0.16)
		for end: float in [-1.0, 1.0]:
			var hook := mouth + along * end * 0.56 + across * side * 0.1 + Vector3.UP * 1.18
			site.kit.beam("stick", hook, hook + Vector3(0, -0.24, 0) + along * end * 0.03, 0.035, 0.035)
		site.kit.scatter(mouth + across * side * 0.5, Vector2(0.8, 0.8), 7, "concrete")
	_guide(site.root, at + Vector3.UP * 0.55, Color("76e8b0"), 0.8)

func _barricade(site: Dictionary, number: int, way: Dictionary) -> void:
	var across := Vector3(way.across.x, 0, way.across.y)
	var along := Vector3(absf(way.along.x), 0, absf(way.along.y))
	var at := Vector3(way.at.x, 0, way.at.y)
	_mass(site, way.at - way.along * GATE.x * 0.5, way.at + way.along * GATE.x * 0.5, GATE.y, THICKNESS)
	for side: float in [-1.0, 1.0]:
		site.kit.beam("iron", at + along * side * 0.84, at + along * side * 0.84 + Vector3.UP * GATE.y, 0.16, 0.5)
	site.kit.beam("iron", at - along * 0.9 + Vector3.UP * GATE.y, at + along * 0.9 + Vector3.UP * GATE.y, 0.52, 0.16)
	var node := Node3D.new()
	node.name = way.id
	site.root.add_child(node)
	node.position = at
	for entry: Array in [["kind", "equipment"], ["id", way.id], ["floor", number], ["title", TITLES[way.id]], ["focus_offset", Vector3(0, 1.1, 0)], ["used", false]]:
		node.set_meta(entry[0], entry[1])
	var body := StaticBody3D.new()
	node.add_child(body)
	_collide(body, Vector3.UP * GATE.y * 0.5, along * GATE.x + across * 0.5 + Vector3.UP * GATE.y)
	var stack := Node3D.new()
	stack.name = "Barricade"
	node.add_child(stack)
	var pile := Kit.new(number * 7 + 5)
	# A door and a dresser wedged upright, planks jammed across both faces.
	var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	pile.box("wood", Vector3(0, 1.02, 0) - along * 0.22, Vector3(0.98, 2.04, 0.07), turn * Basis(Vector3.BACK, 0.11))
	pile.box("cloth", Vector3(0, 0.45, 0) + along * 0.36, Vector3(0.72, 0.9, 0.42), turn * Basis(Vector3.BACK, -0.07))
	pile.box("wood", Vector3(0, 1.36, 0) + along * 0.34, Vector3(0.76, 0.86, 0.38), turn * Basis(Vector3.BACK, 0.2))
	for face: float in [-1.0, 1.0]:
		for i in 5:
			var y := 0.28 + i * 0.42
			var lean := (0.18 if i % 2 else -0.24) * face + 0.04 * i
			pile.box("wood", across * face * (0.23 + 0.03 * (i % 2)) + Vector3.UP * y, Vector3(1.66, 0.17, 0.045), turn * Basis(Vector3.BACK, lean))
		pile.box("tape", across * face * 0.31 + Vector3.UP * 1.24, Vector3(1.62, 0.09, 0.008), turn * Basis(Vector3.BACK, 0.05 * face))
	pile.flush(stack, _finishes)
	var waste := Node3D.new()
	waste.name = "Cleared"
	node.add_child(waste)
	var litter := Kit.new(number * 13)
	for i in 9:
		var p := along * (0.62 if i % 2 else -0.62) + across * (-0.8 + i * 0.2) + Vector3.UP * (0.03 + 0.03 * (i % 3))
		litter.box("wood", p, Vector3(0.24 + 0.09 * (i % 4), 0.045, 0.15), Basis(Vector3.UP, i * 1.7))
	litter.scatter(Vector3.ZERO, Vector2(0.75, 0.75), 12, "wood")
	litter.flush(waste, _finishes)
	gates[way.id] = {"node": node, "body": body, "stack": stack, "waste": waste, "side": way.side, "floor": number}
	targets.append(node)
	_guide(node, across * 0.9 + Vector3.UP * 1.9, Color("ffb868"), 0.7)

func _guide(parent: Node3D, at: Vector3, tint: Color, energy: float) -> void:
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = tint
	glow.light_energy = energy
	glow.omni_range = 4.2
	glow.light_bake_mode = Light3D.BAKE_DISABLED
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 22
	glow.distance_fade_length = 6
	parent.add_child(glow)

func _ragged_hole(site: Dictionary, hole: Vector2) -> void:
	var at := Vector3(hole.x, 0, hole.y)
	# Torn plasterboard and block ends round an opening nobody designed.
	for i in 46:
		var t := i / 45.0 * (BREACH.y * 2.0 + BREACH.x)
		var rim := at + Vector3(-BREACH.x * 0.5, t, 0)
		if t > BREACH.y + BREACH.x:
			rim = at + Vector3(BREACH.x * 0.5, BREACH.y * 2.0 + BREACH.x - t, 0)
		elif t > BREACH.y:
			rim = at + Vector3(t - BREACH.y - BREACH.x * 0.5, BREACH.y, 0)
		var s := _rng.randf_range(0.10, 0.34)
		_lump("plaster" if i % 3 else "core", rim, Vector3(s * 1.3, s, _rng.randf_range(0.14, 0.26)), Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-PI, PI))), -1, _rng.randf_range(0.7, 1.0))
		if i % 5 == 1:
			var inward := (at + Vector3.UP * 1.3 - rim).normalized()
			site.kit.beam("rust", rim, rim + inward * _rng.randf_range(0.15, 0.38) + Vector3(0, 0, _rng.randf_range(-0.2, 0.2)), 0.014, 0.014)
	for i in 26:
		var side := -1.0 if i % 2 else 1.0
		var s := _rng.randf_range(0.10, 0.34)
		_lump("plaster" if i % 3 else "core", at + Vector3(side * _rng.randf_range(0.62, 1.25), s * 0.3, _rng.randfn(0.0, 0.5)), Vector3(s, s * 0.6, s * 0.8), _tumble(0.5))
	site.kit.scatter(at, Vector2(1.0, 1.4), 24)
	_guide(site.root, at + Vector3.UP * 1.7, Color("76e8b0"), 0.6)

## The old lift shaft, crushed round the personal line. The hoist keeps its own bay.
func _shaft(route: Dictionary) -> void:
	_rng.seed = 5101 + int(route.lower)
	var y := Routes.floor_height(route.lower)
	var site := _root(_world, "Shaft_" + str(route.id), y)
	var roof := 6.0
	for side: float in [-1.0, 1.0]:
		_collide(site.body, Vector3(-0.95, roof * 0.5 + 0.6, side * 1.4), Vector3(3.8, roof + 1.2, 0.24))
		for level in 6:
			for i in 3:
				_lump("core" if (level + i) % 3 else "concrete", Vector3(-2.2 + i * 1.25, 0.55 + level * 1.2, side * 1.42), Vector3(1.34, 1.28, 0.36), _tumble(0.05), (level + i) % 5)
			site.kit.beam("iron", Vector3(-2.82, 1.1 + level * 1.2, side * 1.2), Vector3(0.9, 1.1 + level * 1.2, side * 1.2), 0.09, 0.12)
	_collide(site.body, Vector3(1.02, 3.6, 0), Vector3(0.16, 7.2, 2.7))
	_collide(site.body, Vector3(-2.86, 4.25, 0), Vector3(0.24, 3.4, 2.7))
	for level in 6:
		_lump("concrete" if level % 2 else "core", Vector3(1.02, 0.6 + level * 1.2, 0), Vector3(0.22, 1.27, 2.7), Basis.IDENTITY, level % 5)
		if level > 1:
			_lump("core", Vector3(-2.86, 0.6 + level * 1.0 + 0.6, 0), Vector3(0.3, 1.1, 2.7), Basis.IDENTITY, level % 5)
	for choke: Array in CHOKES[route.id]:
		var height: float = choke[0]
		var side: float = choke[1]
		# Stops short of the line on one side: swing to the other before lowering.
		_collide(site.body, Vector3(-0.92, height, side * 0.66), Vector3(3.6, 0.3, 1.26))
		site.kit.beam("iron", Vector3(-2.7, height, side * 0.08), Vector3(0.9, height + 0.02, side * 0.08), 0.12, 0.28)
		for i in 5:
			_lump("concrete" if i % 2 else "plaster", Vector3(-2.35 + i * 0.72, height, side * 0.72), Vector3(0.92, 0.34, 1.16), _tumble(0.06), i % 5)
		for i in 4:
			var p := Vector3(-2.2 + i * 0.7, height - 0.12, side * 0.2)
			site.kit.beam("iron", p, p + Vector3(0.05, -0.42, side * -0.02), 0.02, 0.02)
		site.kit.box("tape", Vector3(-0.92, height, side * 0.075 - side * 0.065), Vector3(3.3, 0.1, 0.012))
		_guide(site.root, Vector3(-0.2, height + 0.7, -side * 0.7), Color("ffb868"), 0.7)
	site.kit.cable(Vector3(0.6, 6.9, 1.0), Vector3(0.5, 2.9, 1.05), 0.2)
	_flush(site)

## Angular broken block: a gridded cube pulled about and shaded flat.
static func _chunk(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := {}
	for x in 3:
		for y in 3:
			for z in 3:
				var p := Vector3(x, y, z) * 0.5 - Vector3.ONE * 0.5
				var edges := int(x != 1) + int(y != 1) + int(z != 1)
				var pull := [0.0, 0.03, 0.09, 0.15][edges] as float
				points[Vector3i(x, y, z)] = p * (1.0 - rng.randf() * pull) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * pull * 0.42
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for axis in 3:
		for face: int in [0, 2]:
			for i in 2:
				for j in 2:
					var quad: Array[Vector3] = []
					for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var key := Vector3i.ZERO
						key[axis] = face
						key[(axis + 1) % 3] = i + corner.x
						key[(axis + 2) % 3] = j + corner.y
						quad.append(points[key])
					if face == 2:
						quad.reverse()
					for index: int in [0, 1, 2, 0, 2, 3]:
						surface.add_vertex(quad[index])
	surface.generate_normals()
	return surface.commit()

## A torn piece of floor: two flat cast faces, a ragged rim between them.
static func _plate(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	const RIM := 13
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in RIM:
		var turn := (i + rng.randf_range(-0.3, 0.3)) * TAU / RIM
		var out := Vector2(cos(turn), sin(turn))
		out *= 0.5 / maxf(absf(out.x), absf(out.y)) * rng.randf_range(0.80, 1.0)
		for level in 3:
			var pull := rng.randf_range(0.86, 1.0) if level != 1 else rng.randf_range(0.94, 1.0)
			rings[level].append(Vector3(out.x * pull, 0.5 - level * 0.5 + (rng.randf_range(-0.2, 0.2) if level == 1 else 0.0), out.y * pull))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in RIM:
		var j := (i + 1) % RIM
		for point: Vector3 in [Vector3.UP * 0.5, rings[0][i], rings[0][j], Vector3.DOWN * 0.5, rings[2][j], rings[2][i]]:
			surface.add_vertex(point)
		for level in 2:
			for point: Vector3 in [rings[level][i], rings[level + 1][i], rings[level + 1][j], rings[level][i], rings[level + 1][j], rings[level][j]]:
				surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()

extends Node3D
## The surge reaches the harbour long before Hespérie collapses. Keep these
## changes on their own reversible layer, independent of the quake timeline.
const Kit = preload("res://scripts/damage_kit.gd")
const Roof = preload("res://scripts/roof_damage.gd")
const Wing = preload("res://scripts/wing_damage.gd")
const Core = preload("res://scripts/core_damage.gd")
const Restaurant = preload("res://scripts/restaurant_damage.gd")
const Routes = preload("res://scripts/route_catalog.gd")

var _glazing: Array[ShaderMaterial] = []
var _circuits: Array[Light3D] = []
var _working: Array[float] = []
var _surfaces: Array[GeometryInstance3D] = []
var _residue := ShaderMaterial.new()
var _lamps: Array[MultiMeshInstance3D] = []
var _lit: Array[Material] = []
var _unlit := StandardMaterial3D.new()
var _salvage: Node3D
var _sign: Node3D
var _at_rest: Transform3D
var reservation: Label3D
var plate: Node3D

func build(world: Node3D) -> void:
	name = "TsunamiDamage"
	var finishes := Kit.palette()
	_residue.shader = preload("res://shaders/storm_residue.gdshader")
	_residue.set_shader_parameter("field", world.Atmosphere.WEATHER_FIELD)
	_unlit.albedo_color = Color("9b7450")
	_unlit.roughness = 0.54
	for pane in world.find_children("CurtainWall*", "MeshInstance3D", true, false):
		var glass := pane.material_override as ShaderMaterial
		if glass and glass.shader == world.TowerExterior.GLASS:
			_glazing.append(glass)
	var restaurant := world.get_node("Floor30/AileOuest")
	_salvage = restaurant.get_node("TableService")
	_sign = restaurant.get_node("BarSign")
	_at_rest = _sign.transform
	for n: int in [31] + world.floor_heights.keys():
		var deck := Node3D.new()
		deck.name = "A%d" % n
		deck.position.y = Routes.floor_height(n)
		add_child(deck)
		var kit := Kit.new(n)
		match n:
			31: Roof.dress(kit)
			30: Restaurant.dress(kit)
			_:
				Wing.dress(kit, n)
				Core.dress(kit, n)
		kit.flush(deck, finishes)
		if n == 31:
			continue
		var floor_node := world.get_node("Floor%d" % n)
		var wing := floor_node.get_node("AileOuest")
		for slab in floor_node.get_children():
			if slab is MeshInstance3D and slab.mesh is BoxMesh and is_equal_approx(slab.position.y, deck.position.y - 0.3):
				_surfaces.append(slab)
		for batch in wing.get_children():
			if not batch is MultiMeshInstance3D:
				continue
			if batch.material_override in [world.materials.cream, world.materials.residential_linen, world.materials.carpet, world.materials.wood]:
				_surfaces.append(batch)
			elif batch.material_override == world.materials.lit_amber or batch.name == &"opalBoxMesh":
				_lamps.append(batch)
				_lit.append(batch.material_override)
		# Separate circuits in the dining room and galleries. Keep all mission
		# sockets and the lights driven by the later impact on their own supply.
		for lamp: Light3D in wing.find_children("*", "Light3D", true, false):
			if n == 30 and (lamp.position.x > 0 or lamp.position.distance_to(Vector3(-36,2,-3.6)) < 2):
				continue
			if (roundi(lamp.position.z * 1.4) + roundi(lamp.position.x) + n) % 4 == 0:
				continue
			_circuits.append(lamp)
			_working.append(lamp.light_energy)
			lamp.light_bake_mode = Light3D.BAKE_DYNAMIC
		var beacon := OmniLight3D.new()
		beacon.position = Vector3(-7.3, 2.45, -9.1) if n == 30 else Vector3(-20.95, 2.94, -4.5 if n % 2 else 4.5)
		beacon.light_color = Color("ff7339")
		beacon.light_energy = 2.25
		beacon.omni_range = 6.8
		beacon.light_bake_mode = Light3D.BAKE_DISABLED
		beacon.distance_fade_enabled = true
		beacon.distance_fade_begin = 20
		beacon.distance_fade_length = 4
		deck.add_child(beacon)
	reservation = get_node("A30/Reservation")
	plate = restaurant.make_extra_setting()
	get_node("A30").add_child(plate)
	visible = false
	set_damage(true)

func set_guest(present: bool) -> void:
	if plate.visible == present:
		return
	plate.visible = present
	reservation.text = "TABLE 04\n13 COUVERTS" if present else "TABLE 04\n12 COUVERTS"

func set_damage(enabled: bool) -> void:
	if visible == enabled:
		return
	visible = enabled
	_salvage.visible = not enabled
	_sign.transform = _at_rest
	if enabled:
		_sign.rotate_z(-0.094)
		_sign.position.y -= 0.30
	for piece in _surfaces:
		piece.material_overlay = _residue if enabled else null
	for i in _lamps.size():
		_lamps[i].material_override = _unlit if enabled else _lit[i]
	for i in _circuits.size():
		_circuits[i].light_energy = _working[i] * (0.075 if enabled else 1.0)
	for glass in _glazing:
		glass.set_shader_parameter("storm_damage", enabled)

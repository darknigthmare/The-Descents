extends Node3D
## Exterior fittings in metres. Facade boxes use grouped draw calls, while
## each hotel retains its own footprint and can move as a single building.

const GLASS = preload("res://shaders/hotel_glass.gdshader")
const HOTEL_FONT = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const Coast = preload("res://scripts/nacre_prologue_coast.gd")
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const ROOF := Dimensions.ROOF_Y
const HINGE := Dimensions.HESPERIE_HINGE

var _batches: Dictionary = {}
var _materials: Dictionary = {}

static func add_hesperie(tower: Node3D) -> Node3D:
	# The collapse occurs at the damaged transfer structure. The lower occupied
	# shaft remains seated on its foundations while the upper fragment moves.
	var lower := new()
	lower.name = "HesperieLowerShaft"
	tower.get_parent().add_child(lower)
	lower._palette()
	lower._shaft(&"hesperie", Dimensions.BASE_Y, HINGE.y, Vector3.ZERO, true)
	lower._finish()

	var facade := new()
	facade.name = "HesperieExterior"
	tower.add_child(facade)
	facade._palette()
	facade._shaft(&"hesperie", HINGE.y, ROOF, HINGE, true)
	facade._hesperie_crown()
	facade._finish()
	return facade

static func add_aube(world: Node3D, lowest_sector: int, isolated_floor := false) -> Node3D:
	add_aube_shell(world, lowest_sector, isolated_floor)
	var facade := new()
	facade.name = "AubeExterior"
	world.add_child(facade)
	facade._palette()
	# The inhabited rescue sector has its own transparent outward glazing.
	facade._shaft(&"aube", Dimensions.BASE_Y, ROOF, Vector3.ZERO, false)
	facade._aube_crown()
	facade._finish()
	return facade

static func add_aube_shell(world: Node3D, lowest_sector: int, isolated_floor := false) -> Node3D:
	var shell := new()
	shell.name = "UnplayableLowerTowerFacade"
	world.add_child(shell)
	var floor_number := Dimensions.physical_storey(lowest_sector)
	var cutoff := Dimensions.floor_y(floor_number)
	shell._glazing(&"aube", Dimensions.BASE_Y, cutoff, Vector3.ZERO)
	if isolated_floor:
		shell._glazing(&"aube", Dimensions.floor_y(floor_number + 1), ROOF, Vector3.ZERO)
	return shell

func _palette() -> void:
	_materials = {
		"shell": _surface("b7b1a2", 0.81, 0.04),
		"champagne": _surface("b39773", 0.42, 0.56),
		"ceramic": _surface("c3d0cc", 0.42, 0.18),
		"bronze": _surface("67584d", 0.43, 0.59),
		"shade": _surface("24404a", 0.55, 0.44),
		"blue": _surface("46858b", 0.36, 0.46),
		"rooms": _surface("d0ac79", 0.42, 0.1, 0.37),
		"marker": _surface("e07a54", 0.48, 0.15, 1.15)
	}

func _surface(hex: String, roughness: float, metal: float, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = roughness
	material.metallic = metal
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = material.albedo_color
		material.emission_energy_multiplier = glow
	return material

func _box(at: Vector3, dimensions: Vector3, finish: String, axes := Basis.IDENTITY) -> void:
	if not _batches.has(finish):
		_batches[finish] = []
	_batches[finish].append(Transform3D(axes.scaled_local(dimensions), at))

func _beam(from: Vector3, to: Vector3, width: float, depth: float, finish: String) -> void:
	var direction := to - from
	var x_axis := direction.normalized()
	var normal := Vector3.BACK
	var y_axis := normal.cross(x_axis).normalized()
	_box((from + to) * 0.5, Vector3(direction.length(), width, depth), finish, Basis(x_axis,y_axis,normal))

func _finish() -> void:
	var cube := BoxMesh.new()
	for finish: String in _batches:
		var poses: Array = _batches[finish]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = cube
		mesh.instance_count = poses.size()
		for i in poses.size():
			mesh.set_instance_transform(i, poses[i])
		var group := MultiMeshInstance3D.new()
		group.name = "Fittings_" + finish
		group.multimesh = mesh
		group.material_override = _materials[finish]
		group.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_batches.clear()
	_materials.clear()

func _glazing(tower: StringName, bottom: float, top: float, origin: Vector3) -> void:
	for i in Dimensions.TIER_STARTS.size():
		var first: int = Dimensions.TIER_STARTS[i]
		var next: int = Dimensions.TIER_STARTS[i + 1] if i + 1 < Dimensions.TIER_STARTS.size() else Dimensions.STOREYS + 1
		var floor_line := Dimensions.floor_y(first)
		var low := maxf(bottom, floor_line)
		var high := minf(top, Dimensions.floor_y(next))
		if high <= low:
			continue
		var plate := Dimensions.footprint(tower, first)
		var center := plate.get_center()
		var pane := BoxMesh.new()
		pane.size = Vector3(plate.size.x - 0.68, high - low, plate.size.y - 0.68)
		var body := MeshInstance3D.new()
		body.name = "CurtainWall" if high == ROOF else "CurtainWall%03d" % first
		body.mesh = pane
		body.position = Vector3(center.x, (low + high) * 0.5, center.y) - origin
		var glass := ShaderMaterial.new()
		glass.shader = GLASS
		glass.set_shader_parameter("row_offset", (low + high) * 0.5 - floor_line)
		glass.set_shader_parameter("height_above_tide", floor_line - Coast.Island.SEA_Y - Coast.LOW_OFFSET)
		glass.set_shader_parameter("surge_limit", Coast.CREST_RISE)
		glass.set_shader_parameter("storey_pitch", Dimensions.floor_y(first + 1) - floor_line)
		glass.set_shader_parameter("aube_glass", tower == &"aube")
		body.material_override = glass
		body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(body)
		body.add_to_group(&"nacre_optical_obstacles")

func _shaft(tower: StringName, low: float, high: float, origin: Vector3, glaze: bool) -> void:
	if glaze:
		_glazing(tower, low, high, origin)
	var stone := "shell" if tower == &"aube" else "ceramic"
	var trim := "champagne" if tower == &"aube" else "blue"
	for storey in range(1, Dimensions.STOREYS + 1):
		var y := Dimensions.floor_y(storey)
		var ceiling := Dimensions.floor_y(storey + 1)
		if ceiling <= low or y >= high:
			continue
		var plate := Dimensions.footprint(tower, storey)
		var clipped_low := maxf(y, low)
		var clipped_high := minf(ceiling, high)
		if y >= low:
			var transfer := storey in Dimensions.TIER_STARTS or storey % 16 == 0
			_rim(plate, y + 0.12, 0.24, 0.55 if transfer else 0.40, origin, stone)
			if transfer and storey > 1:
				_rim(plate, y + 0.42, 0.16, 0.45, origin, trim)
		# Fluted spines flank the broad glazed faces. Even on the emergency
		# floors these sit outside the observation and Hélix landing lanes.
		var middle := (clipped_low + clipped_high) * 0.5
		var height := clipped_high - clipped_low
		for sign_value: float in [-1.0, 1.0]:
			var z := plate.get_center().y + sign_value * (plate.size.y * 0.5 - 0.20)
			for bay: float in [-0.40, -0.23, 0.23, 0.40]:
				var at := plate.get_center().x + bay * plate.size.x
				_box(Vector3(at,middle,z) - origin, Vector3(0.31,height,0.38), trim)
	# A full metal cap closes each setback, providing a visible planted-
	# terrace parapet silhouette. No cap crosses the main playable roof.
	for i in range(1, Dimensions.TIER_STARTS.size()):
		var n: int = Dimensions.TIER_STARTS[i]
		var y := Dimensions.floor_y(n)
		if y <= low or y > high:
			continue
		var outward := Dimensions.footprint(tower, n - 1)
		var center := outward.get_center()
		_box(Vector3(center.x,y - 0.20,center.y) - origin, Vector3(outward.size.x,0.40,outward.size.y), stone)
		_rim(outward, y + 0.36, 0.72, 0.32, origin, trim)
	if low == Dimensions.BASE_Y:
		_portico(tower, origin, stone, trim)

func _rim(plate: Rect2, y: float, height: float, depth: float, origin: Vector3, finish: String) -> void:
	var c := plate.get_center()
	for side: float in [-1.0,1.0]:
		_box(Vector3(c.x,y,c.y + side * (plate.size.y - depth) * 0.5) - origin, Vector3(plate.size.x,height,depth), finish)
		_box(Vector3(c.x + side * (plate.size.x - depth) * 0.5,y,c.y) - origin, Vector3(depth,height,plate.size.y - depth*2.0), finish)

func _portico(tower: StringName, origin: Vector3, stone: String, trim: String) -> void:
	var plate := Dimensions.footprint(tower,1)
	var y := Dimensions.BASE_Y
	var c := plate.get_center()
	_rim(plate, y + 0.75, 1.50, 0.72, origin, stone)
	_rim(plate, y + 11.35, 0.60, 1.2, origin, trim)
	for side: float in [-1.0,1.0]:
		var z := c.y + side * (plate.size.y * 0.5 - 0.8)
		for i in range(12):
			var x := lerpf(plate.position.x + 3.0, plate.end.x - 3.0, float(i) / 11.0)
			_box(Vector3(x, y + 5.8, z) - origin, Vector3(1.18,11.6,1.45), stone)

func _hesperie_crown() -> void:
	var plate := Dimensions.HESPERIE_CROWN
	_rim(plate, ROOF - 0.16, 0.32, 0.65, HINGE, "ceramic")
	# A silver, open-sided lantern sits across from Bravo's pad. The light
	# at its eastern mast defines the surveyed 550 m architectural apex.
	for i in range(9):
		var h := 3.1 + 3.8 * sin(PI * float(i) / 8.0)
		var x := plate.end.x - 14.0 + 1.25*i
		_box(Vector3(x, ROOF + h * 0.5, -18.0) - HINGE, Vector3(0.23,h,11.4),"blue")
		_box(Vector3(x, ROOF + h, -18.0) - HINGE, Vector3(0.40,0.19,11.65),"ceramic")
	var mast := Vector3(plate.end.x - 3.0, ROOF + 3.9, -23.2) - HINGE
	_box(mast, Vector3(0.22,7.80,0.22), "shade")
	_box(Vector3(mast.x,Dimensions.SUMMIT_Y - HINGE.y - 0.10,mast.z), Vector3(0.29,0.20,0.29),"marker")

func _aube_crown() -> void:
	var plate := Dimensions.AUBE_CROWN
	var south := plate.end.y
	var center := plate.get_center().x
	_rim(plate, ROOF - 0.15, 0.30, 0.58, Vector3.ZERO,"shell")
	# The southern sunburst identifies the command roof from the incoming flight.
	_box(Vector3(center,ROOF+1.12,south+0.29),Vector3(16.0,1.65,0.58),"shade")
	_box(Vector3(center,ROOF+2.03,south+0.36),Vector3(16.4,0.17,0.72),"champagne")
	var badge := Vector3(center-4.95,ROOF+0.75,south+0.66)
	_box(badge,Vector3(2.8,0.16,0.13),"champagne")
	for ray in range(7):
		var angle := deg_to_rad(18.0 + ray * 24.0)
		var radial := Vector3(cos(angle),sin(angle),0)
		_beam(badge + radial*0.28,badge + radial*1.04,0.095,0.14,"champagne")
	var sign_label := Label3D.new()
	sign_label.name = "NomAube"
	sign_label.font = HOTEL_FONT
	sign_label.text = "A U B E"
	sign_label.font_size = 96
	sign_label.pixel_size = 0.019
	sign_label.modulate = Color("efd9b5")
	sign_label.outline_size = 0
	sign_label.double_sided = false
	sign_label.position = Vector3(center+0.95,ROOF+1.16,south+0.64)
	add_child(sign_label)
	for step_index in range(5):
		var height := 8.0 - step_index * 1.22
		var x := plate.position.x + 0.55 + step_index * 1.48
		var z := plate.position.y + 0.60
		_box(Vector3(x,ROOF + height*0.5,z),Vector3(1.03,height,0.9),"champagne")

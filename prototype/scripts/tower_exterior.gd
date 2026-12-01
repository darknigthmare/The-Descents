extends Node3D
## Exterior fittings in metres. Facade boxes use grouped draw calls, while
## each hotel retains its own footprint and can move as a single building.

const GLASS = preload("res://shaders/hotel_glass.gdshader")
const HOTEL_FONT = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const WEST := -36.0
const EAST := 12.0
const NORTH := -24.0
const SOUTH := 24.0
const CENTER_X := -12.0
const ROOF := 42.0

var _batches: Dictionary = {}
var _materials: Dictionary = {}

static func add_hesperie(tower: Node3D) -> Node3D:
	var facade := new()
	facade.name = "HesperieExterior"
	tower.add_child(facade)
	facade._palette()
	facade._build_hesperie()
	facade._finish()
	return facade

static func add_aube(world: Node3D, lowest_floor: int) -> Node3D:
	var facade := new()
	facade.name = "AubeExterior"
	world.add_child(facade)
	facade._palette()
	facade._build_aube(lowest_floor)
	facade._finish()
	return facade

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

func _build_hesperie() -> void:
	var body := MeshInstance3D.new()
	body.name = "CurtainWall"
	var core := BoxMesh.new()
	core.size = Vector3(23.8,186.0,23.8)
	body.mesh = core
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	body.material_override = glass
	body.position.y = 93.0
	add_child(body)
	body.add_to_group(&"nacre_optical_obstacles")
	# The tide has overtopped the bottom of the stone podium. Above the
	# floodline the lower glass lobby meets a projecting ceramic terrace.
	_box(Vector3(0,12.0,0),Vector3(33.4,7.5,32.0),"shade")
	_box(Vector3(0,15.45,0),Vector3(33.9,0.75,32.5),"ceramic")
	_box(Vector3(0,18.1,0),Vector3(28.8,4.8,27.8),"blue")
	_box(Vector3(0,20.55,0),Vector3(30.6,0.52,29.6),"ceramic")
	for side: float in [-1.0,1.0]:
		for x in [-12.4,-6.2,0.0,6.2,12.4]:
			_box(Vector3(x,17.9,14.13*side),Vector3(0.44,4.35,0.53),"ceramic")
	# Pale folded ribbons return at each corner. Three terrace floors project
	# beyond this rhythm. Only the existing rescue gallery projects on the west at 29.
	for level in range(2,32):
		var y := 6.0 * level
		var terrace := level in [8,16,24]
		var ledge := 1.05 if terrace else 0.34
		for sign_value: float in [-1.0,1.0]:
			_box(Vector3(0,y,sign_value * (11.90 + ledge * 0.46)),Vector3(24.45 + ledge,0.37,ledge),"ceramic")
			_box(Vector3(sign_value * (11.90 + ledge * 0.46),y,0),Vector3(ledge,0.37,24.45 + ledge),"ceramic")
			if terrace or level == 31:
				_box(Vector3(0,y-0.29,sign_value * 12.01),Vector3(24.12,0.16,0.43),"blue")
				_box(Vector3(sign_value * 12.01,y-0.29,0),Vector3(0.43,0.16,24.12),"blue")
	# Deep, paired fins turn the northwest and southeast corners. Their
	# asymmetric height draws the eye up to the cyan crown above the service core.
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			for rib in range(2):
				var at_corner := 10.35 - rib * 0.75
				var peak := 186.65 + (0.42 * rib if sx * sz < 0.0 else 0.0)
				var height := peak - 12.0
				_box(Vector3(sx * 12.22,12.0+height*0.5,sz*at_corner),Vector3(0.65,height,0.18),"ceramic")
				_box(Vector3(sx * at_corner,12.0+height*0.5,sz*12.22),Vector3(0.18,height,0.65),"ceramic")
	# Roof lantern built around the existing service block, across from
	# Bravo's helipad. Slats leave dark air gaps between the metal leaves.
	for rib in range(7):
		var h := 1.25 + 2.05 * sin(PI * float(rib) / 6.0)
		var x := 3.50 + rib * 1.0
		_box(Vector3(x,190.0+h*0.5,-6.5),Vector3(0.19,h,6.55),"blue")
		_box(Vector3(x,190.0+h,-6.5),Vector3(0.26,0.14,6.70),"ceramic")
	for z in [-9.72,-3.28]:
		_box(Vector3(6.5,189.4,z),Vector3(6.65,0.18,0.36),"blue")
	_box(Vector3(9.1,191.9,-9.25),Vector3(0.13,4.1,0.13),"shade")
	_box(Vector3(9.1,194.0,-9.25),Vector3(0.22,0.17,0.22),"marker")

func _build_aube(lowest_floor: int) -> void:
	# Salt-water line at -132 m: the old arrival terrace has flooded from
	# below. The covered vehicle entrance still projects above the water.
	_box(Vector3(CENTER_X,-132.8,0),Vector3(60.2,7.9,57.4),"shell")
	_box(Vector3(CENTER_X,-129.07,0),Vector3(60.8,0.50,58.0),"bronze")
	_box(Vector3(CENTER_X,-126.3,0),Vector3(53.2,5.4,51.2),"shade")
	_box(Vector3(CENTER_X,-123.48,0),Vector3(55.0,0.6,53.0),"shell")
	for side: float in [-1.0,1.0]:
		for x in [-34.5,-25.5,-16.5,-7.5,1.5,10.5]:
			_box(Vector3(x,-126.3,side*25.84),Vector3(0.82,5.55,0.72),"shell")
	_box(Vector3(CENTER_X,-125.0,29.1),Vector3(17.4,0.65,8.2),"champagne")
	_box(Vector3(CENTER_X,-125.43,29.1),Vector3(16.6,0.24,7.8),"bronze")
	for x in [-19.5,-4.5]:
		_box(Vector3(x,-128.62,32.15),Vector3(0.73,6.4,0.73),"shell")
		_box(Vector3(x,-128.6,32.6),Vector3(0.15,1.35,0.12),"rooms")
	# Keep the east observation bays and the six breakaway panels clear from
	# sill to soffit. Golden drip edges remain below each intact floor slab.
	for level in range(2,32):
		var y := float(level - 24) * 6.0
		var grand_floor := level in [10,17,24,30,31]
		var projection := 1.10 if grand_floor else 0.45
		for sz: float in [-1.0,1.0]:
			var z := sz * (24.01 + projection * 0.5)
			_box(Vector3(CENTER_X,y-0.27,z),Vector3(48.3,0.34,projection),"shell")
			if grand_floor:
				_box(Vector3(CENTER_X,y-0.39,z+sz*projection*0.44),Vector3(48.5,0.13,0.18),"champagne")
		_box(Vector3(WEST-projection*0.5,y-0.28,0),Vector3(projection,0.34,48.6),"shell")
		_box(Vector3(EAST+0.20,y-0.30,0),Vector3(0.45,0.25,48.2),"champagne")
		if level < lowest_floor:
			# Simple recessed room lights sit on the opaque unplayable shell only.
			for side: float in [-1.0,1.0]:
				for bay in range(8):
					if (bay * 5 + level * 7 + int(side)) % 11 < 2:
						var x := WEST + 3.0 + 6.0 * bay
						_box(Vector3(x,y+3.1,side*23.97),Vector3(2.7,1.63,0.10),"rooms")
	# Shallow bronze fins rise two floors at a time beside the exterior bay
	# posts, well outside the walkable floor. They shade suites from the sea.
	for side: float in [-1.0,1.0]:
		for floor_y in range(-126,36,12):
			for offset in [-24.0,-12.0,0.0]:
				_box(Vector3(offset,float(floor_y)+5.7,side*24.40),Vector3(0.18,11.36,0.75),"bronze")
		for edge: float in [WEST-0.22,EAST+0.22]:
			_box(Vector3(edge,-43.5,side*23.92),Vector3(0.42,173.5,0.45),"champagne")
	# A stepped corona and open sunburst identify the restaurant stack from
	# the approaching aircraft. The roof walkway and hoist remain unchanged.
	_box(Vector3(CENTER_X,ROOF+1.12,SOUTH+0.29),Vector3(16.0,1.65,0.58),"shade")
	_box(Vector3(CENTER_X,ROOF+2.03,SOUTH+0.36),Vector3(16.4,0.17,0.74),"champagne")
	var badge := Vector3(CENTER_X-4.95,ROOF+0.75,SOUTH+0.66)
	_box(badge,Vector3(2.8,0.16,0.13),"champagne")
	for ray in range(7):
		var angle := deg_to_rad(18.0 + ray * 24.0)
		var radial := Vector3(cos(angle),sin(angle),0)
		_beam(badge + radial * 0.28,badge + radial * 1.04,0.095,0.14,"champagne")
	var sign_label := Label3D.new()
	sign_label.name = "NomAube"
	sign_label.font = HOTEL_FONT
	sign_label.text = "A U B E"
	sign_label.font_size = 96
	sign_label.pixel_size = 0.019
	sign_label.modulate = Color("efd9b5")
	sign_label.outline_size = 0
	sign_label.double_sided = false
	sign_label.position = Vector3(CENTER_X+0.95,ROOF+1.16,SOUTH+0.64)
	add_child(sign_label)
	for corner: float in [WEST+2.5,EAST-2.5]:
		for step_index in range(3):
			var inward := float(step_index) * (1.0 if corner < CENTER_X else -1.0)
			var height := 1.8 - step_index * 0.38
			_box(Vector3(corner+inward,ROOF+height*0.5,SOUTH+0.22),Vector3(1.03,height,0.61),"shell")
			_box(Vector3(corner+inward,ROOF+height,SOUTH+0.27),Vector3(1.08,0.12,0.73),"champagne")

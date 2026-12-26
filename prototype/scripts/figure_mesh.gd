extends RefCounted
## A small, shared mesh for each articulation. Coordinates use the existing
## character pivots. Faces, toes, radios and chest straps point towards -Z.
const GRAPHITE := Color("17222e")
const RUBBER := Color("10171e")
const CLOTH := 0.5
const NAVY := Color("28394b80")
const STEEL := Color("9facb3")
const TAPE := Color("f5ed9b")
const SHELL := Color("e6e5d6")
const SKIN := Color("bd8c7000")
const SALVAGE := Color("d95629")
const SIDES := [-1.0,1.0]
const STEPS := 16
const HEAD := Vector3(0,1.555,-0.008)
const NECK := Vector3(0,1.57,0.02)

var _bare := Color(SKIN, 0.0)
var _cube := BoxMesh.new().get_mesh_arrays()
var _round: Array
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
static var _fabric: ShaderMaterial

func _init() -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 9
	_round = sphere.get_mesh_arrays()
	if _fabric == null:
		_fabric = ShaderMaterial.new()
		_fabric.shader = preload("res://shaders/clothing.gdshader")

# One palette per outfit. No material or mesh allocations while animating.
func build(cloth: Color, crew: bool, person := "") -> Dictionary:
	# Vertex alpha tells the shader what folds: see clothing.gdshader.
	cloth.a = CLOTH
	_bare = Color(Color(preload("res://scripts/figure_head.gd").LOOKS.get(person, {}).get("skin", "c1926f")), 0.0)
	_body(cloth,crew)
	if crew:
		_visor_face()
		_helmet()
		_harness()
	var parts := {"Body": _finish()}
	if not crew:
		var head := preload("res://scripts/figure_head.gd").new()
		head.build(person, HEAD - NECK)
		parts["Head"] = _skin_mesh(head)
		head.close_lids(HEAD - NECK)
		parts["Lids"] = _skin_mesh(head)
	for side: float in SIDES:
		var prefix := "Left" if side < 0 else "Right"
		_leg(side, crew)
		parts[prefix+"Leg"] = _finish()
		_arm(side, cloth, crew)
		parts[prefix+"Arm"] = _finish()
	return parts

func _body(cloth: Color, crew: bool) -> void:
	# Taper at waist and shoulder, with a folded collar and an actual neckline.
	_loft(cloth, [
		Vector4(0.84,0.20,0.135,0), Vector4(0.89,0.23,0.15,0),
		Vector4(1.05,0.20,0.143,0), Vector4(1.29,0.25,0.175,-0.01),
		Vector4(1.40,0.269,0.156,0), Vector4(1.46,0.248,0.135,0),
		Vector4(1.49,0.131,0.105,0), Vector4(1.50,0.09,0.085,0)])
	_oval(SKIN if crew else _bare.darkened(0.08),Vector3(0,1.525,0.012),Vector3(0.155,0.22,0.15) if crew else Vector3(0.116,0.24,0.124))
	if crew:
		_loft(cloth.darkened(0.36),[Vector4(1.47,0.14,0.13,0), Vector4(1.535,0.115,0.10,0)])
	else:
		_loft(cloth.darkened(0.22),[Vector4(1.462,0.142,0.122,0.004), Vector4(1.50,0.094,0.092,0.006), Vector4(1.538,0.070,0.076,0.010), Vector4(1.541,0.063,0.069,0.010)])
	_loft(GRAPHITE,[Vector4(0.875,0.24,0.16,0),Vector4(0.948,0.234,0.16,0)])
	_box(STEEL,Vector3(0,0.912,-0.162),Vector3(0.087,0.046,0.013))
	if not crew:
		# Placket, buttons and a flat chest pocket.
		for i in 30:
			var y := 0.977 + i * 0.016
			var front := lerpf(0.143,0.185,clampf((y-1.05)/0.24,0.0,1.0)) - 0.029*clampf((y-1.29)/0.11,0.0,1.0) - 0.10*maxf(y-1.40,0.0)
			_box(cloth.darkened(0.13),Vector3(0,y,-front+0.005),Vector3(0.034,0.018,0.016))
			if i % 8 == 3:
				_oval(SHELL,Vector3(0,y,-front-0.005),Vector3(0.012,0.012,0.006))
		_box(cloth.darkened(0.14),Vector3(0.115,1.294,-0.166),Vector3(0.081,0.086,0.014))
		_box(cloth.darkened(0.26),Vector3(0.115,1.330,-0.169),Vector3(0.083,0.022,0.010))

static var _shared_skin: ShaderMaterial
static func _skin() -> ShaderMaterial:
	if _shared_skin == null:
		_shared_skin = ShaderMaterial.new()
		_shared_skin.shader = preload("res://shaders/skin.gdshader")
	return _shared_skin

# Bare heads have their own surface: skin and hair are smoother than cloth.
func _skin_mesh(head: RefCounted) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = head.vertices
	data[Mesh.ARRAY_NORMAL] = head.normals
	data[Mesh.ARRAY_COLOR] = head.colors
	data[Mesh.ARRAY_INDEX] = head.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, _skin())
	return mesh

# The visor hides everything above the cheeks.
func _visor_face() -> void:
	_loft(SKIN,[
		Vector4(1.54,0.052,0.071,-0.051),Vector4(1.58,0.089,0.106,-0.032),
		Vector4(1.65,0.12,0.131,-0.013),Vector4(1.712,0.127,0.129,-0.013)])
	_oval(SKIN,Vector3(0,1.664,-0.141),Vector3(0.041,0.068,0.045))
	_oval(Color("8a5548"),Vector3(0,1.610,-0.136),Vector3(0.060,0.012,0.022))
	_oval(Color("9b6454"),Vector3(0,1.600,-0.134),Vector3(0.050,0.013,0.022))

func _helmet() -> void:
	# A curved smoked visor, rim and reflective stripe wrap around the shell.
	_loft(GRAPHITE,[Vector4(1.655,0.143,0.145,-0.022),Vector4(1.76,0.166,0.18,-0.026)])
	_loft(Color("25526a"),[Vector4(1.672,0.15,0.161,-0.03),Vector4(1.741,0.164,0.185,-0.03)])
	_loft(Color("6a9aa7"),[Vector4(1.724,0.163,0.184,-0.033),Vector4(1.738,0.164,0.185,-0.033)])
	_loft(SHELL,[Vector4(1.756,0.19,0.22,-0.01),Vector4(1.784,0.193,0.225,-0.013),
		Vector4(1.80,0.17,0.179,0),Vector4(1.89,0.143,0.144,0),
		Vector4(1.94,0.085,0.10,0),Vector4(1.951,0.044,0.045,0)])
	_loft(SALVAGE,[Vector4(1.812,0.171,0.18,0),Vector4(1.85,0.158,0.167,0)])
	_box(GRAPHITE,Vector3(0,1.836,-0.19),Vector3(0.145,0.064,0.067))
	_box(Color("b7efff"),Vector3(0,1.84,-0.225),Vector3(0.104,0.031,0.01))
	for side: float in SIDES:
		_oval(RUBBER,Vector3(side*0.154,1.686,0.015),Vector3(0.082,0.169,0.15))
		_oval(SALVAGE,Vector3(side*0.184,1.685,0.015),Vector3(0.042,0.119,0.105))
		_box(GRAPHITE,Vector3(side*0.098,1.596,-0.027),Vector3(0.026,0.132,0.042),-side*0.51)
	_box(GRAPHITE,Vector3(0,1.848,0.161),Vector3(0.113,0.05,0.023))
	_box(TAPE,Vector3(0,1.848,0.176),Vector3(0.078,0.021,0.01))

func _harness() -> void:
	# Rescue pack with compression webbing, top handle and a high-contrast badge.
	_loft(SALVAGE,[Vector4(0.92,0.12,0.087,0.25),Vector4(0.97,0.19,0.135,0.25),
		Vector4(1.43,0.19,0.135,0.25),Vector4(1.49,0.145,0.106,0.25)])
	_box(GRAPHITE,Vector3(0,1.502,0.25),Vector3(0.184,0.041,0.06))
	_box(NAVY,Vector3(0,1.218,0.385),Vector3(0.252,0.32,0.047))
	_box(SHELL,Vector3(0,1.237,0.411),Vector3(0.146,0.048,0.01))
	_box(SHELL,Vector3(0,1.237,0.411),Vector3(0.048,0.146,0.011))
	for y in [1.01,1.401]:
		_box(TAPE,Vector3(0,y,0.386),Vector3(0.285,0.036,0.015))
	for side: float in SIDES:
		_box(GRAPHITE,Vector3(side*0.126,1.212,-0.159),Vector3(0.069,0.518,0.051),-side*0.115)
		_box(GRAPHITE,Vector3(side*0.143,1.459,0),Vector3(0.085,0.063,0.294))
		_box(GRAPHITE,Vector3(side*0.151,1.204,0.343),Vector3(0.037,0.44,0.063))
		_box(GRAPHITE,Vector3(side*0.149,1.036,-0.148),Vector3(0.13,0.143,0.082))
		_box(STEEL,Vector3(side*0.149,1.054,-0.193),Vector3(0.05,0.022,0.014))
		for y in [1.028,1.38]:
			_box(STEEL,Vector3(side*0.151,y,0.379),Vector3(0.056,0.052,0.022))
	_box(GRAPHITE,Vector3(0,1.179,-0.17),Vector3(0.389,0.086,0.042))
	_box(TAPE,Vector3(0,1.179,-0.196),Vector3(0.385,0.048,0.013))
	_box(GRAPHITE,Vector3(-0.141,1.35,-0.205),Vector3(0.098,0.159,0.068))
	_box(STEEL,Vector3(-0.141,1.37,-0.241),Vector3(0.063,0.035,0.009))
	_box(RUBBER,Vector3(-0.173,1.483,-0.213),Vector3(0.014,0.145,0.016))

func _leg(side: float, crew: bool) -> void:
	_loft(NAVY,[Vector4(-0.77,0.083,0.093,0),Vector4(-0.61,0.093,0.11,0.011),
		Vector4(-0.44,0.09,0.10,-0.01),Vector4(-0.36,0.103,0.108,-0.015),
		Vector4(-0.12,0.117,0.133,0),Vector4(0.019,0.106,0.117,0)])
	_loft(RUBBER,[Vector4(-0.879,0.098,0.162,-0.063),Vector4(-0.832,0.10,0.17,-0.066),
		Vector4(-0.786,0.097,0.166,-0.068),Vector4(-0.74,0.091,0.111,-0.014),
		Vector4(-0.661,0.095,0.109,0)])
	if crew:
		_oval(GRAPHITE,Vector3(0,-0.438,-0.089),Vector3(0.169,0.191,0.093))
		_box(GRAPHITE,Vector3(side*0.11,-0.202,0),Vector3(0.043,0.181,0.153))
		_loft(TAPE,[Vector4(-0.643,0.099,0.12,0.01),Vector4(-0.593,0.10,0.12,0.01)])

func _arm(side: float, cloth: Color, crew: bool) -> void:
	_loft(cloth, [Vector4(-0.601,0.064,0.071,-0.041),Vector4(-0.44,0.078,0.083,-0.012),
		Vector4(-0.33,0.079,0.087,0.018),Vector4(-0.128,0.087,0.092,0),
		Vector4(-0.030,0.089,0.102,0),Vector4(0.008,0.080,0.095,0),Vector4(0.034,0.063,0.078,0),Vector4(0.052,0.040,0.050,0),Vector4(0.060,0.014,0.018,0)],Vector3(side*0.004,0,0))
	_loft(GRAPHITE if crew else cloth.darkened(0.36), [Vector4(-0.617,0.066,0.071,-0.041),Vector4(-0.56,0.072,0.078,-0.034)])
	# Palm, four relaxed fingers and a thumb.
	var glove := RUBBER if crew else _bare
	_oval(glove,Vector3(0,-0.655,-0.048),Vector3(0.054,0.112,0.098))
	for finger in 4:
		var row := finger - 1.5
		var length: float = [0.080,0.092,0.087,0.070][finger]
		_oval(glove,Vector3(-side*0.004,-0.718,-0.055+row*0.0225),Vector3(0.026,length*0.72,0.024))
		_oval(glove.darkened(0.04),Vector3(-side*0.015,-0.718-length*0.42,-0.055+row*0.0215),Vector3(0.023,length*0.62,0.022))
	_oval(glove,Vector3(-side*0.026,-0.662,-0.104),Vector3(0.029,0.082,0.032),side*0.32)
	if crew:
		_loft(TAPE,[Vector4(-0.273,0.089,0.096,0.014),Vector4(-0.215,0.091,0.102,0.01)])
		_box(NAVY,Vector3(side*0.087,-0.102,0),Vector3(0.024,0.117,0.105))
		_box(SHELL,Vector3(side*0.102,-0.102,0),Vector3(0.01,0.023,0.076))
		_box(SHELL,Vector3(side*0.102,-0.102,0),Vector3(0.01,0.076,0.023))

# Each row represents height, horizontal radius, depth radius and forward offset.
# Normals follow the curved profile instead of faceting at each row.
func _loft(color: Color, profile: Array[Vector4], offset := Vector3.ZERO) -> void:
	var base := _vertices.size()
	for row in profile.size():
		var section := profile[row]
		var slope := profile[mini(row+1,profile.size()-1)] - profile[maxi(row-1,0)]
		for i in STEPS:
			var a := i*TAU/STEPS
			var s := sin(a)
			var c := cos(a)
			_vertices.append(offset+Vector3(s*section.y,section.x,section.w-c*section.z))
			var up := Vector3(s*slope.y,slope.x,slope.w-c*slope.z)
			_normals.append(up.cross(Vector3(c*section.y,0,s*section.z)).normalized())
			_colors.append(color)
			if row == 0: continue
			var v := base+(row-1)*STEPS+i
			var n := base+(row-1)*STEPS+(i+1)%STEPS
			_indices.append_array(PackedInt32Array([v,n,v+STEPS,n,n+STEPS,v+STEPS]))
	# Split the cap normals so the helmet and sole have clean rims. Godot
	# uses clockwise triangles, with opposite winding on the lower face.
	for top in [false,true]:
		var start := base+(profile.size()-1)*STEPS if top else base
		var cap := _vertices.size()
		for i in STEPS:
			_vertices.append(_vertices[start+i])
			_normals.append(Vector3.UP if top else Vector3.DOWN)
			_colors.append(color)
		for i in range(1,STEPS-1):
			_indices.append(cap)
			_indices.append(cap+i if top else cap+i+1)
			_indices.append(cap+i+1 if top else cap+i)

func _box(color: Color, p: Vector3, size: Vector3, roll := 0.0) -> void:
	_append(_cube,color,p,size,Basis(Vector3.BACK,roll))

func _oval(color: Color, p: Vector3, size: Vector3, roll := 0.0) -> void:
	_append(_round,color,p,size,Basis(Vector3.BACK,roll))

func _append(source: Array, color: Color, p: Vector3, size: Vector3, basis: Basis) -> void:
	var base := _vertices.size()
	for vertex: Vector3 in source[Mesh.ARRAY_VERTEX]:
		_vertices.append(p + basis*(vertex*size))
		_colors.append(color)
	for normal: Vector3 in source[Mesh.ARRAY_NORMAL]:
		_normals.append(basis*(normal/size).normalized())
	for id: int in source[Mesh.ARRAY_INDEX]:
		_indices.append(base+id)

func _finish() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _vertices
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_COLOR] = _colors
	data[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,_fabric)
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return mesh

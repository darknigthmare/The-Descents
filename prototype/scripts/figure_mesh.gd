extends RefCounted
## A small, shared mesh for each articulation. Coordinates use the existing
## character pivots. Faces, toes, radios and chest straps point towards -Z.
const GRAPHITE := Color("17222e")
const RUBBER := Color("10171e")
const NAVY := Color("28394b")
const STEEL := Color("9facb3")
const TAPE := Color("f5ed9b")
const SHELL := Color("e6e5d6")
const SKIN := Color("bd8c70")
const HAIR := Color("372722")
const SALVAGE := Color("d95629")
const SIDES := [-1.0,1.0]
const STEPS := 16

var _cube := BoxMesh.new().get_mesh_arrays()
var _round: Array
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _fabric := StandardMaterial3D.new()

func _init() -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 9
	_round = sphere.get_mesh_arrays()
	_fabric.vertex_color_use_as_albedo = true
	_fabric.vertex_color_is_srgb = true
	_fabric.roughness = 0.67
	preload("res://scripts/surface_materials.gd").add_grain(_fabric, false)

# One palette per outfit. No material or mesh allocations while animating.
func build(cloth: Color, crew: bool) -> Dictionary:
	_body(cloth,crew)
	_face(crew)
	if crew:
		_helmet()
		_harness()
	var parts := {"Body": _finish()}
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
	_oval(SKIN,Vector3(0,1.525,0),Vector3(0.155,0.22,0.15))
	_loft(cloth.darkened(0.36),[Vector4(1.47,0.14,0.13,0), Vector4(1.535,0.115,0.10,0)])
	_loft(GRAPHITE,[Vector4(0.875,0.24,0.16,0),Vector4(0.948,0.234,0.16,0)])
	_box(STEEL,Vector3(0,0.912,-0.162),Vector3(0.087,0.046,0.013))
	if not crew:
		for side: float in SIDES:
			_box(cloth.lightened(0.20),Vector3(side*0.055,1.43,-0.142),Vector3(0.064,0.145,0.023),-side*0.53)
		_box(cloth.darkened(0.26),Vector3(0.115,1.304,-0.166),Vector3(0.081,0.076,0.023))
		_box(SHELL,Vector3(0.115,1.33,-0.18),Vector3(0.074,0.015,0.008))

func _face(crew: bool) -> void:
	_loft(SKIN,[
		Vector4(1.54,0.052,0.071,-0.051),Vector4(1.58,0.089,0.106,-0.032),
		Vector4(1.65,0.12,0.131,-0.013),Vector4(1.712,0.127,0.129,-0.013),
		Vector4(1.78,0.124,0.125,-0.01),Vector4(1.831,0.099,0.1,0),
		Vector4(1.86,0.047,0.061,0)])
	_oval(SKIN,Vector3(0,1.664,-0.141),Vector3(0.041,0.068,0.045))
	_oval(Color("8a5548"),Vector3(0,1.610,-0.136),Vector3(0.060,0.012,0.022))
	_oval(Color("9b6454"),Vector3(0,1.600,-0.134),Vector3(0.050,0.013,0.022))
	if crew:
		return
	for side: float in SIDES:
		_oval(SKIN,Vector3(side*0.123,1.669,-0.005),Vector3(0.032,0.068,0.045))
		# Socket, white, iris and upper lid: enough to carry a look in a close-up.
		_oval(SKIN.darkened(0.16),Vector3(side*0.050,1.694,-0.122),Vector3(0.052,0.030,0.024))
		_oval(Color("e4ded2"),Vector3(side*0.050,1.692,-0.128),Vector3(0.036,0.017,0.020))
		_oval(Color("2c2520"),Vector3(side*0.049,1.692,-0.1355),Vector3(0.015,0.016,0.010))
		_oval(SKIN.darkened(0.30),Vector3(side*0.050,1.701,-0.130),Vector3(0.042,0.008,0.022))
		_box(HAIR,Vector3(side*0.051,1.718,-0.134),Vector3(0.041,0.01,0.009),side*0.13)
		_oval(HAIR,Vector3(side*0.114,1.755,0.006),Vector3(0.049,0.138,0.141))
	_oval(HAIR,Vector3(0,1.751,0.066),Vector3(0.255,0.24,0.183))
	_oval(HAIR,Vector3(0,1.826,-0.013),Vector3(0.277,0.152,0.286))
	_oval(HAIR,Vector3(0.032,1.80,-0.098),Vector3(0.20,0.09,0.128))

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
		Vector4(-0.016,0.093,0.108,0),Vector4(0.067,0.061,0.072,0)],Vector3(side*0.004,0,0))
	_loft(GRAPHITE if crew else cloth.darkened(0.36), [Vector4(-0.617,0.066,0.071,-0.041),Vector4(-0.56,0.072,0.078,-0.034)])
	_oval(RUBBER if crew else SKIN,Vector3(0,-0.68,-0.055),Vector3(0.101,0.183,0.124))
	_oval(RUBBER if crew else SKIN,Vector3(-side*0.038,-0.65,-0.09),Vector3(0.051,0.091,0.06))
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

func _oval(color: Color, p: Vector3, size: Vector3) -> void:
	_append(_round,color,p,size,Basis.IDENTITY)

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

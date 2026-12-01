extends Node3D

const Island = preload("res://scripts/nacre_island.gd")
## The roof windsock and paired harbour marks use the same sampled wind as the sea.
## All positions use Nacre chart coordinates. Only visual equipment moves.

const SOCK_BASE := Vector3(-29.5,42,18.7)
const HARBOUR_MARKS := [Vector2(-98,78),Vector2(-69,92)]
var windsock := Node3D.new()
var buoys: Array[Node3D] = []
var segments: Array[Node3D] = []

func _ready() -> void:
	name = "SignauxMaritimes"
	var deck := _finish("828d8d")
	var coral := _finish("f1653a")
	var cream := _finish("f1e1bd")
	var green := _finish("327e6a")
	_cylinder(self,SOCK_BASE+Vector3.UP*2.8,0.065,0.085,5.6,deck)
	windsock.name = "MancheAVent"
	windsock.position = SOCK_BASE+Vector3.UP*5.52
	add_child(windsock)
	# Segmented, tapered fabric. Each ring shares its pivot with the next;
	# trailing segments sag naturally in the relative calm off the roof.
	var joint := windsock
	for i in 5:
		var link := Node3D.new()
		link.position.x = 0.57 if i > 0 else 0.0
		joint.add_child(link)
		joint = link
		segments.append(link)
		var funnel := _cylinder(link,Vector3(0.285,0,0),0.32-i*0.046,0.32-(i+1)*0.046,0.57,coral if i%2 == 0 else cream)
		funnel.rotation.z = PI/2.0
	# Cylindrical port and conical starboard daymarks stay distinguishable
	# through haze and to players who cannot distinguish red from green.
	for i in HARBOUR_MARKS.size():
		var buoy := Node3D.new()
		buoy.name = "MarqueBabord" if i == 0 else "MarqueTribord"
		add_child(buoy)
		buoys.append(buoy)
		var tint := coral if i == 0 else green
		_cylinder(buoy,Vector3(0,0.26,0),1.05,0.75,1.5,tint)
		_cylinder(buoy,Vector3(0,1.11,0),0.60,1.05,0.28,cream)
		_cylinder(buoy,Vector3(0,2.0,0),0.16,0.26,1.7,deck)
		_cylinder(buoy,Vector3(0,3.38,0),0.54 if i == 0 else 0.0,0.54,1.05,tint)
	sample(0.0,0.2,true)

func _finish(hex_value: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_value)
	mat.roughness = 0.76
	return mat

func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, material: Material) -> MeshInstance3D:
	var solid := CylinderMesh.new()
	solid.radial_segments = 10
	solid.rings = 1
	solid.height = height
	solid.top_radius = top
	solid.bottom_radius = bottom
	var instance := MeshInstance3D.new()
	instance.mesh = solid
	instance.material_override = material
	instance.position = at
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance

func sample(seconds: float, wind: float, reduced: bool) -> void:
	var t := 0.0 if reduced else fposmod(seconds,TAU*1000.0)
	var force := clampf(wind,0.0,1.0)
	# Rain travels towards negative X and negative Z as it falls.
	windsock.rotation.y = 2.81 + (0.0 if reduced else sin(t*0.8)*0.11)
	for i in segments.size():
		var ripple := 0.0 if reduced else sin(t*3.0-i*0.62)*0.055*force
		segments[i].rotation.z = -(0.09 if i > 0 else 0.46)*(1.0-force) + ripple
	for i in buoys.size():
		var mark: Vector2 = HARBOUR_MARKS[i]
		var wave := 0.0 if reduced else sin(t*0.82+i*1.6)
		buoys[i].position = Vector3(mark.x,Island.SEA_Y+wave*(0.10+force*0.53),mark.y)
		buoys[i].rotation = Vector3(wave*0.13*force,0,0.0 if reduced else cos(t*0.82+i*1.6)*0.10*force)

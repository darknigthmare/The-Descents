extends Node3D
## A way through a wall that somebody can close: the storekeeper's barricade at
## the 21, the fire door of the 18. Closed, it stops bodies and sight alike.
const SPEED := 1.8
var closed := false
var target: Node3D
var _body: StaticBody3D
var _pieces: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _open: Array[Transform3D] = []
var _way := 0.0

## `width` runs along z: both doorways are cut in a north-south wall.
func build(world: Node3D, at: Vector3, width: float, tall: float, kind: String, floor_number: int, title: String) -> void:
	name = kind.to_pascal_case()
	world.add_child(self)
	position = at
	target = world._interaction(self, Vector3.ZERO, "passage", kind, floor_number, title, "")
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.34, tall, width)
	shape.position.y = tall * 0.5
	_body.add_child(shape)
	add_child(_body)

func piece(node: Node3D, moved: Transform3D) -> void:
	_pieces.append(node)
	_rest.append(node.transform)
	_open.append(moved)

func set_closed(value: bool, at_once := false) -> void:
	closed = value
	_body.collision_layer = 1 if closed else 0
	if at_once:
		_way = float(closed)
		_place()
	set_process(true)

func _process(delta: float) -> void:
	_way = move_toward(_way, float(closed), delta * SPEED)
	_place()
	if _way == float(closed):
		set_process(false)

func _place() -> void:
	for i in _pieces.size():
		# One after the other, so a barricade is seen being built.
		var t := smoothstep(0.0, 1.0, clampf(_way * 1.6 - 0.6 * i / _pieces.size(), 0.0, 1.0))
		_pieces[i].transform = _open[i].interpolate_with(_rest[i], t)

## True when the closed passage stands between two points of the same floor.
func parts(a: Vector3, b: Vector3) -> bool:
	return closed and (a.x - global_position.x) * (b.x - global_position.x) < 0.0

## Nobody may be caught in it.
func occupied(bodies: Array) -> bool:
	return bodies.any(func(body: Node3D) -> bool: return is_instance_valid(body) and absf(body.global_position.y - global_position.y) < 2.0 and absf(body.global_position.x - global_position.x) < 0.75 and absf(body.global_position.z - global_position.z) < 1.8)

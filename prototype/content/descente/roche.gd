extends RefCounted
## Continuous rock around the open squares of a drawing: a wall that leans in
## towards the vault, an uneven ceiling and a floor of worn stone.
const STEP := 0.4
const RINGS := 9
var _noise := FastNoiseLite.new()
var _carte: RefCounted
var _layer := 0
var _grid := PackedFloat32Array()
var _span := Vector2i.ZERO
var _origin := Vector2.ZERO

func build(carte: RefCounted, layer: int, height: float, roofed: bool, seed_value: int) -> Array[ArrayMesh]:
	_carte = carte
	_layer = layer
	_noise.seed = seed_value
	_noise.frequency = 0.32
	_noise.fractal_octaves = 3
	var cell: float = carte.CELL
	_origin = Vector2(-(carte.size.x + 1), -(carte.size.y + 1)) * 0.5 * cell
	_span = Vector2i(((Vector2(carte.size) + Vector2.ONE) * cell / STEP).ceil()) + Vector2i.ONE
	_grid.resize(_span.x * _span.y)
	for y in _span.y:
		for x in _span.x:
			var p := _origin + Vector2(x, y) * STEP
			_grid[y * _span.x + x] = _open(p) + _noise.get_noise_2dv(p * 2.2) * 0.22
	var result: Array[ArrayMesh] = [_walls(height), _sheet(false, height)]
	if roofed:
		result.append(_sheet(true, height))
	return result

func _solid(x: int, y: int) -> float:
	if y >= _carte.size.y and _carte.mouth > 0:
		return 1.0
	return 0.0 if _carte.at(Vector3i(x, y, _layer)) in " %#" else 1.0

## Bilinear between square centres, so that corners come out rounded.
func _open(p: Vector2) -> float:
	var q := p / float(_carte.CELL) + Vector2(_carte.size - Vector2i.ONE) * 0.5
	var i := Vector2i(q.floor())
	var f := q - Vector2(i)
	return lerpf(lerpf(_solid(i.x, i.y), _solid(i.x + 1, i.y), f.x), lerpf(_solid(i.x, i.y + 1), _solid(i.x + 1, i.y + 1), f.x), f.y)

func _value(x: int, y: int) -> float:
	return _grid[clampi(y, 0, _span.y - 1) * _span.x + clampi(x, 0, _span.x - 1)]

func _slope(p: Vector2) -> Vector2:
	return Vector2(_open(p + Vector2(0.3, 0)) - _open(p - Vector2(0.3, 0)), _open(p + Vector2(0, 0.3)) - _open(p - Vector2(0, 0.3))).normalized()

func _walls(height: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known := {}
	var total := 0
	for y in _span.y - 1:
		for x in _span.x - 1:
			var corners: Array[Vector2i] = [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]
			var cuts: Array[Vector2] = []
			for i in 4:
				var a := _value(corners[i].x, corners[i].y)
				var b := _value(corners[(i + 1) % 4].x, corners[(i + 1) % 4].y)
				if (a < 0.5) != (b < 0.5):
					# Order the ends so that both neighbours find the same point.
					var from := corners[i] if corners[i] < corners[(i + 1) % 4] else corners[(i + 1) % 4]
					var to := corners[(i + 1) % 4] if from == corners[i] else corners[i]
					var va := _value(from.x, from.y)
					var vb := _value(to.x, to.y)
					cuts.append(_origin + (Vector2(from) + Vector2(to - from) * clampf((0.5 - va) / (vb - va), 0.02, 0.98)) * STEP)
			for pair in range(0, cuts.size() - 1, 2):
				var rows: Array[int] = []
				for p: Vector2 in [cuts[pair], cuts[pair + 1]]:
					var key := Vector2i((p * 200.0).round())
					if not known.has(key):
						known[key] = total
						total += RINGS
						var out := _slope(p)
						for ring in RINGS:
							var t := float(ring) / (RINGS - 1)
							var level := t * (height + 0.7) - 0.15
							var lean := 0.75 * pow(t, 3.0) + 0.22 * pow(1.0 - t, 5.0) - 0.10 + 0.42 * _noise.get_noise_3d(p.x * 1.6, level * 1.6, p.y * 1.6)
							surface.add_vertex(Vector3(p.x + out.x * lean, level, p.y + out.y * lean))
					rows.append(known[key])
				var middle := (cuts[pair] + cuts[pair + 1]) * 0.5
				var turn: Vector2 = cuts[pair + 1] - cuts[pair]
				if Vector2(turn.y, -turn.x).dot(_slope(middle)) > 0.0:
					rows.reverse()
				for ring in RINGS - 1:
					for index: int in [rows[0] + ring, rows[0] + ring + 1, rows[1] + ring, rows[1] + ring, rows[0] + ring + 1, rows[1] + ring + 1]:
						surface.add_index(index)
	if total == 0:
		return ArrayMesh.new()
	surface.generate_normals()
	return surface.commit()

func _sheet(vault: bool, height: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known := {}
	for y in _span.y - 1:
		for x in _span.x - 1:
			if maxf(maxf(_value(x, y), _value(x + 1, y)), maxf(_value(x, y + 1), _value(x + 1, y + 1))) < 0.12:
				continue
			var middle := _origin + (Vector2(x, y) + Vector2.ONE * 0.5) * STEP
			var here: Vector3i = _carte.cell_at(Vector3(middle.x, _carte.layers[_layer].y, middle.y))
			if vault and _carte.mouth > 0 and here.y >= _carte.mouth:
				continue
			if (not vault and _carte.at(Vector3i(here.x, here.y, _layer)) in ",|-") or (vault and _layer > 0 and _carte.at(Vector3i(here.x, here.y, _layer - 1)) in ",|-"):
				continue
			var quad: Array[int] = []
			for corner: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]:
				if not known.has(corner):
					known[corner] = known.size()
					var p := _origin + Vector2(corner) * STEP
					var rise := _noise.get_noise_2dv(p * 1.5)
					surface.add_vertex(Vector3(p.x, height + rise * 0.85 if vault else 0.02 + minf(rise, 0.1) * 0.22, p.y))
				quad.append(known[corner])
			for index: int in ([0, 3, 1, 1, 3, 2] if vault else [0, 1, 3, 1, 2, 3]):
				surface.add_index(quad[index])
	if known.is_empty():
		return ArrayMesh.new()
	surface.generate_normals()
	return surface.commit()

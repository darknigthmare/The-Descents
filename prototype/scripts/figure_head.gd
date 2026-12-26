extends RefCounted
## One sculpted head per person, in metres from the chin. A single displaced
## surface carries jaw, sockets, nose and lips; hair is a shell over the skull.
## Faces point towards -Z, like the bodies.
const LOOKS: Dictionary = {
	"": {},
	"varga": {"skin": "b98a6b", "hair": "2b211d", "style": "bun", "soft": 0.7, "age": 0.45},
	"ana": {"skin": "c4936f", "hair": "3a241a", "style": "long", "soft": 1.0},
	"samuel": {"skin": "7d5440", "hair": "1d1917", "style": "crop", "beard": 0.55, "age": 0.3},
	"nora": {"skin": "a87855", "hair": "201a1a", "style": "bob", "soft": 0.9, "age": 0.2},
	"mina": {"skin": "b07f5c", "hair": "1f1715", "style": "bun", "soft": 0.9},
	"theo": {"skin": "dcb094", "hair": "6d4a2c", "style": "short", "beard": 0.30},
	"sofia": {"skin": "e0b59c", "hair": "7a3b22", "style": "bob", "soft": 0.9},
	"jeanne": {"skin": "dcb39c", "hair": "c9c4bb", "style": "bob", "soft": 0.8, "age": 1.0, "glasses": true},
	"marc": {"skin": "d3a68c", "hair": "aca79f", "style": "receding", "beard": 0.7, "age": 1.0},
	"ines": {"skin": "9a6a4c", "hair": "1b1514", "style": "long", "soft": 0.9, "glasses": true},
	"veilleur": {"skin": "d0a184", "hair": "4a3423", "style": "short", "beard": 0.35, "age": 0.35},
	"magasinier": {"skin": "c99d82", "hair": "5d5148", "style": "receding", "beard": 0.85, "age": 0.8},
	"debusqueur": {"skin": "b98f76", "hair": "2c2826", "style": "short", "beard": 0.55, "age": 0.55},
	"remi": {"skin": "b8866a", "hair": "3d322a", "style": "short", "beard": 0.25, "age": 0.3},
	"maelle": {"skin": "956955", "hair": "3d2a25", "style": "bun", "soft": 0.9},
	"salome": {"skin": "8a5f49", "hair": "1c1615", "style": "bob", "soft": 0.8, "age": 0.55, "glasses": true},
	"duo_a": {"skin": "6b4735", "hair": "171313", "style": "crop", "soft": 0.4},
	"duo_b": {"skin": "d8ab90", "hair": "94703f", "style": "long", "soft": 1.0}
}
# height, half width, front depth, back depth
const SKULL: Array[Vector4] = [
	Vector4(-0.006,0.010,0.062,-0.030), Vector4(0.002,0.026,0.078,0.018), Vector4(0.016,0.043,0.085,0.050),
	Vector4(0.042,0.057,0.085,0.072), Vector4(0.075,0.0655,0.0845,0.087), Vector4(0.105,0.0705,0.086,0.097),
	Vector4(0.135,0.0745,0.090,0.101), Vector4(0.165,0.0745,0.0865,0.100), Vector4(0.192,0.067,0.073,0.089),
	Vector4(0.214,0.050,0.052,0.067), Vector4(0.230,0.024,0.025,0.034), Vector4(0.235,0.002,0.002,0.003)]
const COLUMNS := 44
const LIPS := Color("a35f55")

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var _ball: Array
var _look: Dictionary

func build(id: String, at: Vector3) -> void:
	_look = LOOKS.get(id, {})
	var sphere := SphereMesh.new()
	sphere.radial_segments = 14
	sphere.rings = 8
	_ball = sphere.get_mesh_arrays()
	var skin := Color(_look.get("skin", "c1926f"))
	# Vertex alpha: how much of the surface is skin (see skin.gdshader).
	var hair := Color(Color(_look.get("hair", "372722")), 0.0)
	_shell(skin, hair, false)
	_shell(skin, hair, true)
	_features(skin, hair)
	for i in vertices.size():
		vertices[i] += at

## A second small surface, shown for the instant of a blink.
func close_lids(at: Vector3) -> void:
	vertices.clear()
	normals.clear()
	colors.clear()
	indices.clear()
	var skin := Color(_look.get("skin", "c1926f")).darkened(0.17)
	for side: float in [-1.0, 1.0]:
		_lid(skin, Vector3(side * 0.0315, 0.1185, -0.0660) + at, 1.0, -0.34)

static func _bump(x: float, y: float, cx: float, cy: float, sx: float, sy: float) -> float:
	var u := (x - cx) / sx
	var v := (y - cy) / sy
	return exp(-0.5 * (u * u + v * v))

static func _section(y: float) -> Vector3:
	for i in range(1, SKULL.size()):
		if y <= SKULL[i].x:
			var a := SKULL[i - 1]
			var b := SKULL[i]
			var before := SKULL[maxi(i - 2, 0)]
			var after := SKULL[mini(i + 1, SKULL.size() - 1)]
			var mixed := a.cubic_interpolate_in_time(b, before, after, inverse_lerp(a.x, b.x, y), b.x - a.x, before.x - a.x, after.x - a.x) if i > 1 and i < SKULL.size() - 1 else a.lerp(b, inverse_lerp(a.x, b.x, y))
			return Vector3(mixed.y, mixed.z, mixed.w)
	return Vector3.ZERO

func _rows() -> PackedFloat32Array:
	# Four millimetres across the features, looser over jaw and skull.
	var rows := PackedFloat32Array()
	var y := -0.006
	while y < 0.2345:
		rows.append(y)
		y += 0.0035 if y > 0.036 and y < 0.200 else 0.0065
	rows.append(0.235)
	return rows

func _shell(skin: Color, hair: Color, is_hair: bool) -> void:
	var rows := _rows()
	var base := vertices.size()
	var keep := PackedByteArray()
	for y: float in rows:
		var section := _section(y)
		for i in COLUMNS:
			var u := float(i) / COLUMNS * 2.0 - 1.0
			# Columns crowd towards the face, where the detail is.
			var angle := signf(u) * PI * pow(absf(u), 1.55)
			var s := sin(angle)
			var c := cos(angle)
			var p := Vector3(section.x * signf(s) * pow(absf(s), 0.88), y, 0.0)
			p.z = -section.y * pow(c, 0.86) if c > 0.0 else section.z * pow(-c, 0.90)
			var out := Vector3(s, 0.0, -c)
			if is_hair:
				var depth := _hair_depth(absf(angle), y, i)
				keep.append(1 if depth > 0.0 else 0)
				p += (out * (1.0 - smoothstep(0.17, 0.235, y) * 0.75) + Vector3.UP * smoothstep(0.15, 0.235, y)) * maxf(depth, -0.004)
				colors.append(hair.darkened(0.16 * absf(sin(angle * 17.0 + y * 40.0))).lightened(0.06 * smoothstep(0.15, 0.22, y)))
			else:
				# Roots shade the scalp, so the edge of the hair stays soft.
				var roots := smoothstep(-0.0045, 0.002, _hair_depth(absf(angle), y, i))
				var front := smoothstep(0.0, 0.25, c)
				p += out * _relief(p.x, y) * front
				colors.append(_tone(skin, hair, p.x, y, front).lerp(hair, roots))
			vertices.append(p)
			normals.append(Vector3.ZERO)
	for r in range(rows.size() - 1):
		for i in COLUMNS:
			var a := base + r * COLUMNS + i
			var b := base + r * COLUMNS + (i + 1) % COLUMNS
			if is_hair and keep[a - base] + keep[b - base] + keep[a - base + COLUMNS] + keep[b - base + COLUMNS] == 0:
				continue
			for tri: Array in [[a, b, a + COLUMNS], [b, b + COLUMNS, a + COLUMNS]]:
				var face := (vertices[tri[2]] - vertices[tri[0]]).cross(vertices[tri[1]] - vertices[tri[0]])
				for id: int in tri:
					normals[id] += face
					indices.append(id)
	for i in range(base, normals.size()):
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP

func _relief(x: float, y: float) -> float:
	var m := absf(x)
	var soft: float = _look.get("soft", 0.35)
	var age: float = _look.get("age", 0.0)
	var d := -0.0125 * _bump(m, y, 0.0315, 0.1185, 0.0155, 0.0095)
	d += lerpf(0.0055, 0.002, soft) * _bump(m, y, 0.030, 0.1365, 0.020, 0.006)
	d += 0.0045 * _bump(m, y, 0.050, 0.092, 0.015, 0.013)
	# Bridge, tip and wings of the nose.
	var ridge := smoothstep(0.128, 0.084, y) * smoothstep(0.066, 0.082, y)
	d += (0.006 + 0.013 * ridge) * exp(-0.5 * pow(m / lerpf(0.0065, 0.0085, ridge), 2.0)) * smoothstep(0.069, 0.077, y) * (1.0 - smoothstep(0.122, 0.142, y))
	d += 0.0065 * _bump(m, y, 0.0, 0.082, 0.0085, 0.007) + 0.0085 * _bump(m, y, 0.0118, 0.0785, 0.0048, 0.0052)
	# Philtrum, both lips and the line between them.
	d -= 0.0012 * _bump(m, y, 0.0, 0.066, 0.003, 0.006)
	var width := lerpf(0.0185, 0.0165, soft)
	d += lerpf(0.0035, 0.0052, soft) * _bump(m, y, 0.004, 0.0565, width * 0.72, 0.0042)
	d += lerpf(0.0045, 0.0062, soft) * _bump(m, y, 0.0, 0.0465, width * 0.62, 0.0048)
	d -= 0.0042 * exp(-0.5 * pow((y - 0.0515 - m * 0.03) / 0.0018, 2.0)) * (1.0 - smoothstep(width, width + 0.008, m))
	d -= 0.0022 * _bump(m, y, 0.0, 0.034, 0.016, 0.0055)
	d += lerpf(0.0075, 0.0045, soft) * _bump(m, y, 0.0, 0.016, 0.017, 0.012)
	# Folds deepen with age.
	d -= (0.0008 + 0.0022 * age) * exp(-0.5 * pow((m - lerpf(0.030, 0.016, clampf((y - 0.045) / 0.035, 0.0, 1.0))) / 0.0025, 2.0)) * smoothstep(0.038, 0.050, y) * (1.0 - smoothstep(0.076, 0.086, y))
	d -= 0.0008 * age * (0.5 + 0.5 * sin(y * 760.0)) * smoothstep(0.150, 0.158, y) * (1.0 - smoothstep(0.180, 0.188, y))
	return d

func _tone(skin: Color, hair: Color, x: float, y: float, front: float) -> Color:
	var m := absf(x)
	var soft: float = _look.get("soft", 0.35)
	var tint := skin
	tint = tint.lerp(Color("b4543f"), front * (0.13 * _bump(m, y, 0.045, 0.080, 0.017, 0.014) + 0.12 * _bump(m, y, 0.0, 0.082, 0.010, 0.008)))
	tint = tint.darkened(front * 0.30 * _bump(m, y, 0.032, 0.120, 0.017, 0.010))
	var width := 0.0215
	var lip := front * (1.0 - smoothstep(width * 0.72, width, m)) * smoothstep(0.0385, 0.0425, y) * (1.0 - smoothstep(0.0590, 0.0625, y + m * 0.12))
	tint = tint.lerp(skin.lerp(LIPS, 0.6).darkened(0.05), lip * lerpf(0.55, 0.95, soft))
	tint = tint.darkened(front * 0.55 * exp(-0.5 * pow((y - 0.0515 - m * 0.03) / 0.0015, 2.0)) * (1.0 - smoothstep(width * 0.85, width, m)))
	tint = tint.darkened(front * 0.5 * _bump(m, y, 0.0065, 0.0735, 0.0032, 0.0022))
	var beard: float = _look.get("beard", 0.0)
	if beard > 0.0:
		var line := lerpf(0.062, 0.095, smoothstep(0.02, 0.060, m))
		var area := (1.0 - smoothstep(line, line + 0.012, y)) * (1.0 - lip)
		tint = tint.lerp(hair.lerp(skin, 0.15), beard * area)
	return tint

## Positive above the hairline: brow to temple, over the ear, down to the nape.
func _hair_depth(angle: float, y: float, column: int) -> float:
	var style: String = _look.get("style", "short")
	var line := lerpf(0.182, 0.150, smoothstep(0.25, 0.75, angle))
	line = lerpf(line, 0.112, smoothstep(0.85, 1.15, angle))
	line = lerpf(line, 0.128, smoothstep(1.30, 1.45, angle) * (1.0 - smoothstep(1.7, 1.85, angle)))
	line = lerpf(line, 0.040, smoothstep(1.80, 2.25, angle))
	var depth := 0.013
	match style:
		"crop": depth = 0.0055
		"receding":
			line += 0.032 * (1.0 - smoothstep(0.5, 1.0, angle))
			depth = 0.007
		"bob", "long":
			depth = 0.019
			line = lerpf(line, 0.010, smoothstep(0.95, 1.25, angle))
		"bun":
			depth = 0.009
	var strands := 0.0016 * sin(angle * 23.0 + y * 55.0) + 0.0011 * sin(column * 2.4 + y * 90.0)
	if style == "short":
		# A side parting with some volume above the brow.
		depth += 0.011 * smoothstep(0.17, 0.20, y) * (1.0 - smoothstep(0.6, 1.3, angle))
	return (depth + strands) * smoothstep(line, line + 0.020, y) - 0.0045 * (1.0 - smoothstep(line - 0.012, line + 0.004, y))

func _features(skin: Color, hair: Color) -> void:
	var soft: float = _look.get("soft", 0.35)
	var age: float = _look.get("age", 0.0)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.0315, 0.1185, -0.0660)
		_oval(Color("c9c2b800"), eye, Vector3(0.0265, 0.0245, 0.0245))
		_oval(Color("4a352600"), eye + Vector3(0.0, 0.0, -0.0082), Vector3(0.0118, 0.0118, 0.0092))
		_oval(Color("0b090800"), eye + Vector3(0.0, 0.0, -0.0112), Vector3(0.0056, 0.0056, 0.0046))
		_oval(Color("ffffff00"), eye + Vector3(-0.0020, 0.0018, -0.0132), Vector3(0.0015, 0.0015, 0.0010))
		_lid(skin.darkened(0.17), eye, 1.0, lerpf(0.30, 0.38, soft))
		_lid(skin.darkened(0.12), eye, -1.0, 0.36)
		_lid(Color("241a1700"), eye, 1.0, lerpf(0.27, 0.33, soft), 0.10 + 0.05 * soft)
		for i in 12:
			var t := i / 11.0
			var arch := sin(t * PI * 0.8 + 0.25) * lerpf(0.0030, 0.0050, soft)
			_oval(hair.lerp(skin, 0.12), Vector3(side * lerpf(0.0145, 0.0485, t), 0.1345 + arch, lerpf(-0.0880, -0.0735, t * t)), Vector3(0.0105, lerpf(0.0058, 0.0034, t) * lerpf(1.15, 0.85, soft), 0.0060), side * lerpf(0.20, -0.35, t))
		# Helix, lobe and the shaded bowl of the ear.
		_oval(skin.darkened(0.04), Vector3(side * 0.0765, 0.106, 0.010), Vector3(0.0130, 0.056, 0.034), -side * 0.14)
		_oval(skin.darkened(0.30), Vector3(side * 0.0820, 0.109, 0.006), Vector3(0.0060, 0.034, 0.018), -side * 0.14)
		if _look.get("glasses", false):
			for i in 26:
				var a := i * TAU / 26.0
				_oval(Color("1a1d2200"), Vector3(side * (0.0325 + 0.0225 * cos(a)), 0.1165 + 0.0170 * sin(a), -0.0985 + 0.010 * absf(cos(a)) * float(side * cos(a) * side > 0.0)), Vector3(0.0070, 0.0070, 0.0034))
			for i in 10:
				_oval(Color("1a1d2200"), Vector3(side * lerpf(0.0560, 0.0790, minf(1.0, i / 4.0)), 0.1200, lerpf(-0.0880, 0.0040, i / 9.0)), Vector3(0.0045, 0.0042, 0.0260))
	if _look.get("glasses", false):
		_oval(Color("1a1d2200"), Vector3(0.0, 0.1210, -0.1050), Vector3(0.0190, 0.0036, 0.0036))
	match _look.get("style", "short"):
		"bun":
			_oval(hair.darkened(0.06), Vector3(0.0, 0.158, 0.128), Vector3(0.076, 0.072, 0.062))
			_oval(hair.lightened(0.05), Vector3(0.0, 0.164, 0.142), Vector3(0.054, 0.046, 0.044))
		"long":
			for i in 9:
				var t := i / 8.0 * 2.0 - 1.0
				_oval(hair.darkened(0.10 * absf(sin(i * 2.1))), Vector3(t * 0.074, -0.020 - 0.010 * absf(sin(i * 1.7)), 0.070 - 0.046 * t * t), Vector3(0.050, 0.215, 0.056), -t * 0.10)
		"bob":
			for i in 9:
				var t := i / 8.0 * 2.0 - 1.0
				_oval(hair.darkened(0.10 * absf(sin(i * 2.1))), Vector3(t * 0.076, 0.034, 0.074 - 0.056 * t * t), Vector3(0.050, 0.096, 0.058), -t * 0.10)

## Skin sliding over the globe, open as an almond; a band when `height` is set.
func _lid(color: Color, eye: Vector3, side: float, opening: float, height := 1.25) -> void:
	var base := vertices.size()
	var lash := height < 1.0
	for row in 5:
		for column in 11:
			var across := (column / 10.0 * 2.0 - 1.0) * 1.35
			var edge := opening * pow(maxf(cos(across / 1.35 * PI * 0.5), 0.0), 0.75)
			var up := lerpf(edge, maxf(edge + height, 1.1 if not lash else 0.0), row / 4.0)
			var way := Vector3(sin(across) * cos(up), sin(up) * side, -cos(across) * cos(up))
			vertices.append(eye + way * (0.0148 if lash else 0.0141))
			normals.append(way)
			colors.append(color)
			if row > 0 and column > 0:
				var v := base + row * 11 + column
				var quad := [v - 12, v - 11, v - 1, v - 11, v, v - 1]
				if side < 0.0:
					quad.reverse()
				indices.append_array(PackedInt32Array(quad))

func _oval(color: Color, p: Vector3, size: Vector3, roll := 0.0) -> void:
	var base := vertices.size()
	var turn := Basis(Vector3.BACK, roll)
	for vertex: Vector3 in _ball[Mesh.ARRAY_VERTEX]:
		vertices.append(p + turn * (vertex * size))
		colors.append(color)
	for normal: Vector3 in _ball[Mesh.ARRAY_NORMAL]:
		normals.append(turn * (normal / size).normalized())
	for id: int in _ball[Mesh.ARRAY_INDEX]:
		indices.append(base + id)

extends RefCounted
## Lofted skin of the rescue helicopter: one continuous hull with real door
## mouths and glazing, instead of a keel and a roof held apart by posts.
# z, half width, underside, top
const HULL: Array[Vector4] = [
	Vector4(-2.92, 0.02, 0.00, 0.03), Vector4(-2.90, 0.16, -0.10, 0.15), Vector4(-2.84, 0.32, -0.19, 0.29), Vector4(-2.72, 0.50, -0.28, 0.46), Vector4(-2.50, 0.72, -0.35, 0.74),
	Vector4(-2.05, 0.98, -0.42, 1.30), Vector4(-1.60, 1.12, -0.45, 1.68), Vector4(-1.10, 1.19, -0.46, 1.88),
	Vector4(-0.58, 1.21, -0.46, 1.96), Vector4(1.36, 1.21, -0.46, 1.96), Vector4(2.00, 1.06, -0.20, 1.93),
	Vector4(2.70, 0.68, 0.32, 1.80), Vector4(3.40, 0.40, 0.70, 1.62), Vector4(4.60, 0.28, 0.96, 1.56), Vector4(6.62, 0.15, 1.28, 1.54)]
const COWL: Array[Vector4] = [
	Vector4(-0.95, 0.20, 1.80, 1.90), Vector4(-0.70, 0.56, 1.76, 2.12), Vector4(-0.20, 0.78, 1.72, 2.34),
	Vector4(0.90, 0.80, 1.72, 2.36), Vector4(1.70, 0.66, 1.74, 2.22), Vector4(2.35, 0.34, 1.76, 1.94)]
const DOOR := [-0.58, 1.36]
const GLASS := [-2.50, -0.76]
# Heights across a section, from keel to roof; door sills and the livery stripe fall on them.
const LEVELS: Array[float] = [-1.0, -0.998, -0.985, -0.95, -0.89, -0.80, -0.68, -0.545, -0.318, -0.21, 0.0, 0.25, 0.50, 0.72, 0.82, 0.90, 0.955, 0.985, 0.998, 1.0]

## Returns the painted hull, the cockpit glazing and the hull paint.
static func build(materials: Dictionary) -> Dictionary:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("d9692a")
	paint.roughness = 0.34
	paint.metallic = 0.12
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.6
	var white: StandardMaterial3D = paint.duplicate()
	white.albedo_color = Color("d9dedb")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.10, 0.13, 0.66)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.35
	var lining := StandardMaterial3D.new()
	lining.albedo_color = Color("6d7473")
	lining.roughness = 0.9
	var skins := {"paint": paint, "white": white, "belly": materials["black_metal"], "glass": glass, "lining": lining}
	var tools := {}
	for id: String in skins:
		tools[id] = SurfaceTool.new()
		tools[id].begin(Mesh.PRIMITIVE_TRIANGLES)
	var stops := _stops(HULL, [DOOR[0], DOOR[1], GLASS[0], GLASS[1], -1.52, -1.44, -2.44])
	for i in stops.size() - 1:
		var z := (stops[i] + stops[i + 1]) * 0.5
		for k in LEVELS.size() - 1:
			var v := (LEVELS[k] + LEVELS[k + 1]) * 0.5
			if z > DOOR[0] and z < DOOR[1] and v > -0.545 and v < 0.72:
				continue
			var id := "paint"
			if v < -0.68 and z < 2.7:
				id = "belly"
			elif v > -0.318 and v < -0.21 and z < 2.7 and z > -2.05:
				id = "white"
			# Windscreen, side panes and roof lights between painted frames.
			var pane := z > GLASS[0] and z < GLASS[1] and v > -0.21 and not (z > -1.52 and z < -1.44)
			if pane and (v < 0.82 or z < -1.52):
				id = "glass"
			for side: float in [-1.0, 1.0]:
				_quad(tools[id], HULL, stops[i], stops[i + 1], LEVELS[k], LEVELS[k + 1], side, 0.0, false)
				if id != "glass" and z < 1.5:
					_quad(tools["belly" if v < -0.21 else "lining"], HULL, stops[i], stops[i + 1], LEVELS[k], LEVELS[k + 1], side, -0.035, true)
	# Slim frame members standing proud of the glass.
	for side: float in [-1.0, 1.0]:
		for k in range(9, LEVELS.size() - 1):
			for z: float in [-2.02]:
				_quad(tools["paint"], HULL, z - 0.022, z + 0.022, LEVELS[k], LEVELS[k + 1], side, 0.012, false)
		for i in stops.size() - 1:
			if stops[i] >= GLASS[0] and stops[i + 1] <= -1.52 + 0.001:
				_quad(tools["paint"], HULL, stops[i], stops[i + 1], 0.9985, 1.0, side, 0.012, false)
	var cowl := _stops(COWL, [])
	for i in cowl.size() - 1:
		for k in LEVELS.size() - 1:
			for side: float in [-1.0, 1.0]:
				_quad(tools["white" if LEVELS[k] < -0.3 else "paint"], COWL, cowl[i], cowl[i + 1], LEVELS[k], LEVELS[k + 1], side, 0.0, false)
	var hull := ArrayMesh.new()
	var canopy := ArrayMesh.new()
	for id: String in skins:
		tools[id].set_material(skins[id])
		tools[id].commit(canopy if id == "glass" else hull)
	return {"Airframe": hull, "CockpitCanopy": canopy, "paint": paint}

static func _stops(profile: Array[Vector4], extra: Array) -> Array[float]:
	var stops: Array[float] = []
	for i in profile.size() - 1:
		var steps := 1 if profile[i].y == profile[i + 1].y else 4
		for s in steps:
			stops.append(lerpf(profile[i].x, profile[i + 1].x, s / float(steps)))
	stops.append(profile[-1].x)
	for z: float in extra:
		if not stops.any(func(known: float) -> bool: return is_equal_approx(known, z)):
			stops.append(z)
	stops.sort()
	return stops

static func _section(profile: Array[Vector4], z: float) -> Vector3:
	var i := 0
	while i < profile.size() - 2 and z > profile[i + 1].x:
		i += 1
	var a := profile[i]
	var b := profile[i + 1]
	var before := profile[maxi(i - 1, 0)]
	var after := profile[mini(i + 2, profile.size() - 1)]
	if a.y == b.y:
		return Vector3(a.y, a.z, a.w)
	var t := clampf((z - a.x) / (b.x - a.x), 0.0, 1.0)
	var mixed := a.cubic_interpolate_in_time(b, before, after, t, b.x - a.x, minf(before.x - a.x, -0.001), maxf(after.x - a.x, b.x - a.x + 0.001))
	return Vector3(mixed.y, mixed.z, mixed.w)

static func _point(profile: Array[Vector4], z: float, v: float, side: float) -> Vector3:
	var s := _section(profile, z)
	return Vector3(side * s.x * pow(maxf(0.0, 1.0 - pow(absf(v), 3.2)), 1.0 / 3.2), (s.y + s.z) * 0.5 + v * (s.z - s.y) * 0.5, z)

static func _normal(profile: Array[Vector4], z: float, v: float, side: float) -> Vector3:
	var low := maxf(profile[0].x, z - 0.03)
	var high := minf(profile[-1].x, z + 0.03)
	var along := _point(profile, high, v, side) - _point(profile, low, v, side)
	var s := _section(profile, z)
	var u := pow(maxf(0.0, 1.0 - pow(absf(v), 3.2)), 1.0 / 3.2)
	# Gradient of the superellipse, so keel and roof ridges stay smooth.
	var flat := Vector3(side * pow(u, 2.2) / s.x, signf(v) * pow(absf(v), 2.2) / maxf(0.01, (s.z - s.y) * 0.5), 0).normalized()
	along = along.normalized()
	return (flat - along * flat.dot(along)).normalized()

static func _quad(surface: SurfaceTool, profile: Array[Vector4], z0: float, z1: float, v0: float, v1: float, side: float, lift: float, inward: bool) -> void:
	var corners := [Vector2(z0, v0), Vector2(z0, v1), Vector2(z1, v1), Vector2(z1, v0)]
	var order := [0, 1, 2, 0, 2, 3]
	if (side > 0.0) != inward:
		order.reverse()
	for i: int in order:
		var normal := _normal(profile, corners[i].x, corners[i].y, side)
		surface.set_normal(-normal if inward else normal)
		surface.add_vertex(_point(profile, corners[i].x, corners[i].y, side) + normal * lift)

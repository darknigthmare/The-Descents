extends RefCounted
## Aube's flight deck. All coordinates below are relative to the walking surface.
## Paint and fittings never supply collisions, spawn points or interaction targets.
const Survey = preload("res://scripts/tower_dimensions.gd")
const Routes = preload("res://scripts/route_catalog.gd")

var _batches := preload("res://scripts/fixture_batches.gd").new()
var _paint: Dictionary = {}
var _deck := Node3D.new()

static func build(world: Node3D, roof: Node3D) -> void:
	var fittings := new()
	fittings._deck.name = "FlightDeck"
	fittings._deck.position.y = Survey.ROOF_Y
	roof.add_child(fittings._deck)
	world.roof_surface = fittings._surface(roof, world.materials.concrete)
	fittings._landing_pad()
	fittings._wayfinding(roof.get_node("BelvedereSud").position)
	fittings._gantry()
	fittings._equipment()
	fittings._flush(world.materials)

# Reuse the authored concrete and its normal map. Project the pattern in metres
# across the existing slabs so there is no coplanar overlay across the open shaft.
func _surface(roof: Node3D, concrete: StandardMaterial3D) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 concrete_tint : source_color;
// Shared with the squall: standing water, drops and their paused clock.
uniform float wetness = 0.0;
uniform float rain = 0.0;
// The day before the storm: bare, sun-dried concrete.
uniform bool cloud_fair = false;
uniform float rain_clock = 0.0;
varying vec2 deck_uv;
varying float top_face;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 face = MODEL_NORMAL_MATRIX * NORMAL;
	top_face = step(0.5, face.y);
	deck_uv = abs(face.x) > 0.5 ? pos.zy : (abs(face.z) > 0.5 ? pos.xy : pos.xz);
}

// One expanding ring per cell. The rate is a whole number of cycles in 120 s.
vec2 ring(vec2 at, float phase) {
	vec2 cell = floor(at);
	vec3 h = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973) + phase);
	h += dot(h, h.yzx + 33.33);
	vec2 key = fract((h.xx + h.yz) * h.zy);
	float age = fract(rain_clock * 1.5 + key.x + phase);
	vec2 offset = at - cell - 0.5 - (key - 0.5) * 0.3;
	float radius = length(offset);
	float crest = (radius - age * 0.32) * 15.0;
	float wave = sin(crest * 4.0) * exp(-crest * crest);
	return offset / max(radius, 0.001) * wave * (1.0 - age) * (1.0 - smoothstep(0.31, 0.35, radius));
}

void fragment() {
	vec2 p = deck_uv;
	// These slabs are also the restaurant ceiling and the shaft reveals.
	if (top_face < 0.5) {
		ALBEDO = texture(aggregate, p * 0.5).rgb * concrete_tint.rgb;
		ROUGHNESS = 0.87;
		NORMAL_MAP = texture(relief, p * 0.5).rgb;
		NORMAL_MAP_DEPTH = 0.24;
	} else {
		vec2 panel = vec2(3.0, 1.5);
		vec2 local = (fract(p / panel) - 0.5) * panel;
		vec2 edge = 0.5 * panel - abs(local);
		float pixel = max(0.001, length(fwidth(p)) * 0.5);
		float seam = 1.0 - smoothstep(0.009 - pixel, 0.018 + pixel, min(edge.x, edge.y));
		float bolt = 1.0 - smoothstep(0.018 - pixel, 0.028 + pixel, length(edge - 0.085));
		float near_view = 1.0 - smoothstep(0.025, 0.15, pixel);
		float grit = texture(aggregate, p * 0.4).r;
		float cloud = texture(aggregate, p * 0.047).r;
		float ripple = sin(p.x * 0.84 + sin(p.y * 1.35)) * sin(p.y * 1.13 + p.x * 0.47);
		float hollow = 0.5 + ripple * 0.48 + (cloud - 0.41) * 2.8;
		float wet = cloud_fair ? 0.0 : smoothstep(0.28, 0.74, hollow + (wetness - 0.55) * 0.75);
		float tone = fract(dot(floor(p / panel), vec2(0.337, 0.529)));
		vec3 paint = mix(vec3(0.165, 0.205, 0.22), vec3(0.20, 0.25, 0.29), tone);
		// The touchdown circle is inset into Alpha's existing yellow square.
		float radius = length(p + vec2(6.0));
		paint = mix(paint, vec3(0.055, 0.155, 0.16), 1.0 - smoothstep(3.82, 3.88, radius));
		float band = 1.0 - smoothstep(0.085 - pixel, 0.09 + pixel, abs(radius - 3.85));
		paint = mix(paint, vec3(0.93, 0.66, 0.19), band);
		ALBEDO = paint * (0.50 + grit * 1.17) * (1.0 - wet * 0.29)
			* (1.0 - near_view * (seam * 0.71 + bolt * 0.48));
		ROUGHNESS = mix(cloud_fair ? 0.90 : 0.69, 0.17, wet);
		SPECULAR = cloud_fair ? 0.25 : 0.5;
		NORMAL_MAP = texture(relief, p * 0.55).rgb;
		NORMAL_MAP_DEPTH = mix(0.21, 0.028, wet);
		if (rain > 0.0) {
			float close = (1.0 - smoothstep(4.0, 15.0, length(VERTEX))) * rain * wet;
			vec2 slope = (ring(p * 6.3, 0.0) + ring(p * 4.7 + 7.4, 0.37)) * close * 0.42;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
		}
	}
}
"""
	var surface := ShaderMaterial.new()
	surface.shader = shader
	surface.set_shader_parameter("aggregate", concrete.albedo_texture)
	surface.set_shader_parameter("concrete_tint", concrete.albedo_color)
	surface.set_shader_parameter("relief", concrete.normal_texture)
	for slab in roof.get_children():
		if slab is MeshInstance3D and slab.material_override == concrete and slab.position.y < Survey.ROOF_Y:
			slab.material_override = surface
	return surface

func _landing_pad() -> void:
	# Low-profile inset lights and paired runway bars leave the skids clear.
	for i in 16:
		var angle := TAU * i / 16.0
		var point := Vector3(cos(angle) * 4.12 - 6, 0, sin(angle) * 4.12 - 6)
		_box("dark", point + Vector3.UP * 0.021, Vector3(0.17, 0.042, 0.38), -angle)
		_box("lit_green", point + Vector3.UP * 0.047, Vector3(0.076, 0.014, 0.25), -angle)
	for side in [-1, 1]:
		for i in 6:
			_box("white", Vector3(-6 + side * (0.55 + i * 0.56), 0.01, -11.15), Vector3(0.27, 0.02, 0.66))
		for i in 11:
			var x := Survey.AUBE_CROWN.position.x + 3.0 + 6.0 * i
			var foot := Vector3(x, 1.10, side * (Survey.AUBE_CROWN.size.y * 0.5 - 0.14))
			if side == 1 and absf(x + 27.5) < 2.0:
				continue
			_box("dark", foot, Vector3(0.6, 0.09, 0.29))
			_box("lit_red", foot + Vector3.UP * 0.08, Vector3(0.29, 0.08, 0.15))

func _wayfinding(ramp: Vector3) -> void:
	# Blue is personal descent. Reach the opening from its unguarded west lip.
	var entry: Vector3 = Routes.for_id("R31_30").top_entry
	var fork := Vector2(4, 4.55)
	var turn := Vector2(entry.x, fork.y)
	_lane([Vector2(6.9, 7), fork, turn, Vector2(entry.x, entry.z + 0.60)], "blue", "lit_blue", 1.05)
	# The secondary ochre trail passes south of the first-aid cases, clear of
	# the command desk and the rooftop hoist. End at the foot of the real ramp.
	var corner := Vector2(4, 14.4)
	var bend := Vector2(ramp.x, corner.y)
	_lane([Vector2(4, 7.6), corner, bend, Vector2(ramp.x, ramp.z)], "yellow", "lit_amber", 0.42)
	_box("dark", Vector3(4, 0.016, 10), Vector3(2.85, 0.02, 0.74))
	_sign("VEILLE CÔTIÈRE", Vector3(4, 0.032, 10), Vector3(-PI/2, PI, 0), 0.005, Color("ffd57e"))

func _lane(points: Array[Vector2], paint: String, light: String, width: float) -> void:
	_ribbon(points, 0.0, width, paint)
	for side: int in [-1, 1]:
		_ribbon(points, side * (width * 0.5 + 0.08), 0.04, "white")
	for segment in range(1, points.size()):
		var start := points[segment - 1]
		var finish := points[segment]
		var along := start.direction_to(finish)
		var across := along.orthogonal()
		var count := maxi(1, roundi(start.distance_to(finish) / (2.0 if width > 1.0 else 4.0)))
		for i in count:
			var point := start.lerp(finish, (float(i)+0.5) / count)
			var wings := across * width * 0.32
			var back := point - along * width * 0.14
			_ribbon([back - wings, point + along * width * 0.14, back + wings], 0.0, width * 0.105, "white", 0.022)
			for side: int in [-1, 1]:
				var marker := point + across * side * (width * 0.5 + 0.125)
				_stripe(marker - along * 0.22, marker + along * 0.22, 0.12, 0.021, "dark")
				_stripe(marker - along * 0.15, marker + along * 0.15, 0.052, 0.031, light)

# Miter the two edges together at every turn, including the chevrons. Batch
# all strokes sharing a paint colour on one surface, without stacked corners.
func _ribbon(points: Array[Vector2], offset: float, width: float, paint: String, height := 0.012) -> void:
	if not _paint.has(paint):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_normal(Vector3.UP)
		_paint[paint] = surface
	var brush: SurfaceTool = _paint[paint]
	var previous_left := Vector2.ZERO
	var previous_right := Vector2.ZERO
	var normal := points[0].direction_to(points[1]).orthogonal()
	for i in points.size():
		var next := points[i].direction_to(points[i + 1]).orthogonal() if i + 1 < points.size() else normal
		var miter := (normal + next) / (1.0 + normal.dot(next))
		var left := points[i] + miter * (offset + width * 0.5)
		var right := points[i] + miter * (offset - width * 0.5)
		if i > 0:
			for vertex: Vector2 in [previous_left, left, previous_right, previous_right, left, right]:
				brush.add_vertex(Vector3(vertex.x, height, vertex.y))
		normal = next
		previous_left = left
		previous_right = right

func _gantry() -> void:
	# Reinforce the existing lifting beam. Keep the two rope paths and their
	# hanger mouths open, especially the docking arc on the north-east side.
	for side in [-1.0, 1.0]:
		var x: float = side * 3.4
		_box("dark", Vector3(x, 0.18, 0), Vector3(0.32, 0.36, 0.30))
		for i in 3:
			_box("dark", Vector3(x, 0.53+i*0.32, 0), Vector3(0.19, 0.14, 0.19))
		_box("metal", Vector3(x, 2.95, 0), Vector3(0.36, 0.4, 0.32))
		_box("lit_amber" if side > 0 else "lit_blue", Vector3(x, 3.21, 0), Vector3(0.19, 0.17, 0.19))
		for y in [2.87, 3.13]:
			_box("dark", Vector3(side*1.6, y, 0), Vector3(3.2, 0.045, 0.25))
		for i in 10:
			_box("yellow" if i % 2 == 0 else "dark", Vector3(side*(0.16+i*0.32), 3.0, 0.118), Vector3(0.32, 0.21, 0.024))
	for i in 9:
		_box("yellow", Vector3(-2.61+i*0.39, 0.016, 3.07), Vector3(0.155, 0.022, 0.44), 0.55)
	# Physical signs stay fixed to the safety rail and readable at the spawn.
	_box("dark", Vector3(-1.03, 0.73, 2.83), Vector3(3.31, 0.68, 0.06))
	_box("blue", Vector3(-1.03, 0.73, 2.865), Vector3(3.18, 0.57, 0.022))
	_sign("‹  RAPPEL    A30", Vector3(-1.03, 0.73, 2.89), Vector3.ZERO, 0.0065, Color("e1fbff"))
	_box("lit_blue", Vector3(-1.03, 1.08, 2.846), Vector3(3.15, 0.04, 0.06))

func _equipment() -> void:
	# Utility cabinet louvres, sealed cases and the field hospital's canopy.
	for x in [6.8, 8.0, 9.2]:
		_box("dark", Vector3(x, 0.9, 7.78), Vector3(1.09, 1.48, 0.06))
		for i in 10:
			_box("metal", Vector3(x, 0.35+i*0.12, 7.73), Vector3(0.93, 0.052, 0.08))
		_box("lit_green", Vector3(x+0.33, 1.52, 7.74), Vector3(0.16, 0.045, 0.02))
	for x in [-7.0, -9.0]:
		for side in [-1.0, 1.0]:
			_box("dark", Vector3(x+side*0.46, 0.42, 7), Vector3(0.075, 0.84, 1.025))
			_box("metal", Vector3(x+side*0.46, 0.73, 7.53), Vector3(0.14, 0.20, 0.06))
	_box("dark", Vector3(8.3, 2.57, -8.13), Vector3(5.74, 0.26, 0.11))
	for x in [6.8, 9.8]:
		_box("lit_green", Vector3(x, 2.57, -8.06), Vector3(2.02, 0.042, 0.05))
	_box("dark", Vector3(8.3, 2.65, -8.05), Vector3(0.78, 0.78, 0.10))
	_box("lit_green", Vector3(8.3, 2.65, -7.985), Vector3(0.61, 0.17, 0.04))
	_box("lit_green", Vector3(8.3, 2.65, -7.98), Vector3(0.17, 0.61, 0.04))

func _sign(text: String, at: Vector3, angles: Vector3, scale: float, ink: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 56
	label.pixel_size = scale
	label.modulate = ink
	label.outline_size = 1
	label.position = at
	label.rotation = angles
	label.double_sided = false
	_deck.add_child(label)

func _stripe(a: Vector2, b: Vector2, width: float, height: float, finish: String) -> void:
	var centre := (a + b) * 0.5
	_box(finish, Vector3(centre.x, height, centre.y), Vector3(a.distance_to(b), 0.008, width), -(b-a).angle())

func _box(finish: String, p: Vector3, size: Vector3, angle := 0.0) -> void:
	_batches.box(finish, p, size, Basis(Vector3.UP, angle))

func _flush(materials: Dictionary) -> void:
	var paint := MeshInstance3D.new()
	paint.name = "Guidance"
	var mesh := ArrayMesh.new()
	for finish: String in _paint:
		var brush: SurfaceTool = _paint[finish]
		brush.set_material(materials[finish])
		brush.commit(mesh)
	paint.mesh = mesh
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_deck.add_child(paint)
	_batches.flush(_deck, materials)

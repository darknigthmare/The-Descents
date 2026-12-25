extends Node3D
## Aube's west wing. Coordinates are in metres, and match the existing rescue core.
const Ruins = preload("res://scripts/ruins.gd")
const Dimensions = preload("res://scripts/tower_dimensions.gd")
const FOOTPRINT := Dimensions.AUBE_CROWN
const WEST := FOOTPRINT.position.x
const EAST := FOOTPRINT.end.x
const HALF_DEPTH := FOOTPRINT.size.y * 0.5
const ROOM_FRONT := -23.0
const PASSAGE_WALL := -18.0
const DOOR := 2.40
const ROOMS := {
	29: ["Suite 12901", "Suite 12902", "Suite 12903", "Suite 12904", "Suite 12905", "Suite 12906"],
	28: ["Archives", "Salle du conseil", "Bureau des plans"],
	27: ["La cabane à livres", "Atelier des marées", "Salle de repos"],
	26: ["Cabines de repos", "Salon des bains"],
	25: ["Atelier", "Réserve", "Salle de veille"],
	24: ["Salle Corail", "Salle du Phare"],
	23: ["Les îles", "Le chantier", "Les tours"],
	22: ["L’herbier", "Comptoir du phare", "Maison du lin", "Librairie"],
	21: ["Préparation", "Garde-manger", "Cantine"],
	20: ["Dortoir", "Poste logistique"],
	19: ["Appartement 11901", "Appartement 11902", "Appartement 11903"],
	18: ["Appartement 11801", "Appartement 11802"],
	17: ["Salle des baies", "Contrôle réseau", "Réserve télécom"]
}
const Interiors = preload("res://scripts/floor_interiors.gd")
const GLAZED := [28, 27, 26, 25, 24, 23, 22, 21, 20, 17]
var _world: Node3D
var _static := StaticBody3D.new()
var _fixtures := preload("res://scripts/fixture_batches.gd").new()
var _interiors := Interiors.new()

func build(host: Node3D, floor_number: int, elevation: float) -> void:
	_world = host
	position.y = elevation
	_static.name = "Collisions"
	add_child(_static)
	_rooms(floor_number)
	_public_areas(floor_number)
	_fixtures.flush(self, _world.materials, true)

func _rooms(floor_number: int) -> void:
	var rooms: Array = ROOMS[floor_number]
	var length := FOOTPRINT.size.y / rooms.size()
	var wall := "residential_linen" if floor_number in [29, 19, 18] else "cream"
	var trim := "wood" if floor_number in [29, 28, 27, 24, 23, 22, 19, 18] else "stone"
	for i in range(rooms.size()):
		var z := -HALF_DEPTH + (i + 0.5) * length
		var front_piece := (length - DOOR) * 0.5
		for side: float in [-1.0, 1.0]:
			var panel_z := z + side * (DOOR + front_piece) * 0.5
			_front(panel_z, front_piece, wall, trim, floor_number in GLAZED)
			_wainscot(ROOM_FRONT + 0.12, panel_z, front_piece, trim)
			var jamb := z + side * (DOOR * 0.5 + 0.12)
			_block(Vector3(ROOM_FRONT, 1.63, jamb), Vector3(0.48, 3.26, 0.26), trim)
			_block(Vector3(ROOM_FRONT + 0.25, 1.6, jamb), Vector3(0.025, 3.2, 0.04), "gold")
			var sconce_z := jamb + side * 0.42
			_block(Vector3(ROOM_FRONT + 0.14, 1.94, sconce_z), Vector3(0.12, 1.17, 0.3), "gold")
			_block(Vector3(ROOM_FRONT + 0.24, 1.94, sconce_z), Vector3(0.16, 0.84, 0.16), "lit_amber")
		_block(Vector3(ROOM_FRONT, 4.0, z), Vector3(0.18, 3.0, DOOR), wall, true)
		if i > 0:
			_partition(floor_number, z - length * 0.5, wall)
		_sign(ROOM_FRONT, z, rooms[i], 2.81, 2.95)
		_block(Vector3(ROOM_FRONT, 0.013, z), Vector3(0.42, 0.026, DOOR), "gold")
		if floor_number == 29:
			_hotel_suite(z, i)
		else:
			_interiors.room(self, floor_number, i, z, length, trim)
			_downlight(Vector3(-41.4, 4.7, z), Color("ffdeb5"))
		_block(Vector3(-49.5, 5.1, z), Vector3(3.3, 0.11, 0.55), "lit_amber")
		_downlight(Vector3(-49.5, 4.98, z), Color("ffdeb5"))
		_block(Vector3(-29.6, 4.92, z), Vector3(1.75, 0.1, 0.52), "lit_amber")
		_downlight(Vector3(-29.6, 4.82, z), Color("ffdeb5"))
		# One batch per room: it is culled alone and keeps its own nearby lights.
		_fixtures.flush(self, _world.materials, true)
	_gallery(floor_number, wall, trim)

# The wave knocks through a few partitions: that piece is a separate panel.
func _partition(floor_number: int, z: float, wall: String) -> void:
	var from := WEST
	for hole: Vector2 in Ruins.BREACHES.get(floor_number, []):
		if not is_equal_approx(hole.y, z):
			continue
		var half: float = Ruins.BREACH.x * 0.5
		var top: float = Ruins.BREACH.y
		_block(Vector3((from + hole.x - half) * 0.5, 2.7, z), Vector3(hole.x - half - from, 5.4, 0.18), wall, true)
		_block(Vector3(hole.x, (top + 5.4) * 0.5, z), Vector3(half * 2.0, 5.4 - top, 0.18), wall, true)
		var panel: MeshInstance3D = _world._box(self, Vector3(hole.x, top * 0.5, z), Vector3(half * 2.0, top, 0.18), _world.materials[wall], true)
		panel.set_meta("breach", true)
		from = hole.x + half
	_block(Vector3((from + ROOM_FRONT) * 0.5, 2.7, z), Vector3(ROOM_FRONT - from, 5.4, 0.18), wall, true)

# Internal windows show the activity from the gallery. The wall stays solid.
func _front(z: float, width: float, wall: String, trim: String, glazed: bool) -> void:
	if not glazed:
		_block(Vector3(ROOM_FRONT, 2.7, z), Vector3(0.18, 5.4, width), wall, true)
		return
	var opening := minf(width - 2.2, 4.4)
	var pier := (width - opening) * 0.5
	_collider(Vector3(ROOM_FRONT, 2.7, z), Vector3(0.18, 5.4, width))
	_block(Vector3(ROOM_FRONT, 0.53, z), Vector3(0.18, 1.06, width), wall)
	_block(Vector3(ROOM_FRONT, 4.2, z), Vector3(0.18, 2.4, width), wall)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(ROOM_FRONT, 2.03, z + side * (opening + pier) * 0.5), Vector3(0.18, 1.94, pier), wall)
		_block(Vector3(ROOM_FRONT, 2.03, z + side * opening * 0.5), Vector3(0.26, 1.94, 0.09), trim)
	_block(Vector3(ROOM_FRONT, 2.98, z), Vector3(0.26, 0.09, opening), trim)
	_block(Vector3(ROOM_FRONT, 2.03, z), Vector3(0.03, 1.94, opening), "clear_glass")

func _wainscot(x: float, z: float, width: float, trim: String) -> void:
	_block(Vector3(x, 0.5, z), Vector3(0.07, 1.0, width), trim)
	_block(Vector3(x, 0.085, z), Vector3(0.12, 0.17, width), "dark")
	_block(Vector3(x, 1.03, z), Vector3(0.13, 0.06, width), "gold")

func _sign(x: float, z: float, title: String, y: float, width: float, reverse := "") -> void:
	_block(Vector3(x, y, z), Vector3(0.54, 0.62, width), "dark")
	for offset in [-0.29, 0.29]:
		_block(Vector3(x, y + offset, z), Vector3(0.56, 0.035, width), "gold")
	for side: float in [1.0, -1.0]:
		if side < 0 and reverse.is_empty():
			continue
		var caption := title if side > 0 else reverse
		var label: Label3D = _world._label(self, Vector3(x + side * 0.29, y, z), caption, 44, Color("ffdfaa") if side > 0 else Color("94ffdd"), 0.0055, false)
		label.rotation.y = side * PI / 2.0
		label.visibility_range_end = 24.0

func _gallery(floor_number: int, wall: String, trim: String) -> void:
	# Three openings give access to the gallery from the core and both cross aisles.
	for interval: Vector2 in [Vector2(-HALF_DEPTH, -17.8), Vector2(-14.2, -1.8), Vector2(1.8, 14.2), Vector2(17.8, HALF_DEPTH)]:
		var middle := (interval.x + interval.y) * 0.5
		_block(Vector3(PASSAGE_WALL, 2.7, middle), Vector3(0.18, 5.4, interval.y - interval.x), wall, true)
		_wainscot(PASSAGE_WALL - 0.12, middle, interval.y - interval.x, trim)
		_wainscot(PASSAGE_WALL + 0.12, middle, interval.y - interval.x, trim)
		if floor_number == 29:
			# Ribbed bronze relief, the silhouette of the Aube and Hespérie towers.
			_block(Vector3(PASSAGE_WALL - 0.13, 2.25, middle), Vector3(0.07, 1.94, 3.72), "gold")
			_block(Vector3(PASSAGE_WALL - 0.17, 2.25, middle), Vector3(0.04, 1.85, 3.63), "dark")
			for rib in range(-10, 11):
				var h := 0.18 + 1.33 * exp(-0.49 * pow(absf(rib) - 4.0, 2.0))
				_block(Vector3(PASSAGE_WALL - 0.21, 1.46 + h * 0.5, middle + rib * 0.16), Vector3(0.065, h, 0.08), "gold")
	for z: float in [-16.0, 0.0, 16.0]:
		_block(Vector3(PASSAGE_WALL, 4.55, z), Vector3(0.18, 1.7, 3.6), wall, true)
		_sign(PASSAGE_WALL, z, "A%d   ·   GALERIE OUEST" % floor_number, 3.39, 3.91, "A%d   ·   RETOUR AU NOYAU" % floor_number)
		# Green strips read as exits even at the ends of the hall, edge-on to the signs.
		for side: float in [-1.0, 1.0]:
			var jamb := z + side * 1.91
			_block(Vector3(PASSAGE_WALL, 1.7, jamb), Vector3(0.49, 3.4, 0.24), trim)
			_block(Vector3(PASSAGE_WALL - 0.26, 1.62, jamb), Vector3(0.04, 2.84, 0.045), "lit_green")
			_block(Vector3(PASSAGE_WALL + 0.26, 1.62, jamb), Vector3(0.04, 2.84, 0.045), "lit_amber")
			_block(Vector3(-18.7, 0.019, z + side * 0.84), Vector3(3.6, 0.012, 0.065), "lit_green")
	if floor_number == 29:
		_sign(ROOM_FRONT, 0.0, "←  12904 – 12906      12901 – 12903  →", 1.84, 5.44)
	var center := (PASSAGE_WALL + ROOM_FRONT) * 0.5
	var depth := FOOTPRINT.size.y - 0.6
	_block(Vector3(center, 0.003, 0), Vector3(3.2, 0.007, depth), "dark")
	_block(Vector3(center, 0.006, 0), Vector3(2.84, 0.012, depth), "carpet")
	for side: float in [-1.0, 1.0]:
		_block(Vector3(center + side * 1.39, 0.012, 0), Vector3(0.055, 0.016, depth), "gold")
		_block(Vector3(center + side * 2.04, 3.99, 0), Vector3(0.8, 0.3, depth), trim)
		_block(Vector3(center + side * 1.68, 3.82, 0), Vector3(0.08, 0.04, depth), "lit_amber")
	for z in range(-28, 29, 4):
		_block(Vector3(center, 4.15, z), Vector3(4.84, 0.18, 0.23), trim)
		_block(Vector3(center, 4.04, z), Vector3(2.86, 0.05, 0.065), "gold")
	for z in [-24.0, -8.0, 8.0, 24.0]:
		_block(Vector3(center, 3.95, z), Vector3(0.95, 0.17, 0.95), "dark")
		_block(Vector3(center, 3.83, z), Vector3(0.67, 0.08, 0.67), "lit_amber")
		_downlight(Vector3(center, 3.72, z), Color("ffe6c9"))

# The six 10 m wide suites open onto a sitting area, then a screened bedroom.
# Keep both long sides of the headboard clear for the walk to the seaward windows.
func _hotel_suite(z: float, index: int) -> void:
	var accent: String = ["blue", "green", "carpet"][index % 3]
	# Wardrobe and luggage shelf stay against the partition, off the sight line from the door.
	_block(Vector3(-31.0, 1.42, z - 4.42), Vector3(3.2, 2.84, 0.94), "wood", true)
	for x in [-32.58, -31.0, -29.42]:
		_block(Vector3(x, 1.42, z - 3.93), Vector3(0.04, 2.84, 0.05), "gold")
	for x in [-31.1, -30.9]:
		_block(Vector3(x, 1.2, z - 3.87), Vector3(0.04, 0.52, 0.08), "gold")
	_block(Vector3(-33.8, 0.26, z - 4.42), Vector3(2.24, 0.52, 0.91), accent, true)
	_block(Vector3(-33.8, 0.55, z - 4.42), Vector3(2.32, 0.07, 0.98), "wood")
	# Facing sofas with a low table and individual cushions.
	_block(Vector3(-37.1, 0.008, z), Vector3(6.2, 0.016, 5.8), "stone")
	for bank: float in [-1.0, 1.0]:
		_block(Vector3(-37.1, 0.21, z + bank * 2.27), Vector3(3.74, 0.42, 1.06), "wood", true)
		_soft(Vector3(-37.1, 0.72, z + bank * 2.69), Vector3(3.74, 0.66, 0.23), accent)
		for x in [-38.23, -37.1, -35.97]:
			_soft(Vector3(x, 0.49, z + bank * 2.15), Vector3(1.11, 0.17, 0.85), "cream")
			_fixtures.soft("cream", Vector3(x, 0.84, z + bank * 2.42), Vector3(1.105, 0.62, 0.25), Basis(Vector3.RIGHT, bank * 0.17))
		for x in [-38.89, -35.31]:
			_soft(Vector3(x, 0.59, z + bank * 2.25), Vector3(0.17, 0.39, 1.05), accent)
		_block(Vector3(-37.1, 0.2, z + bank * 0.35), Vector3(2.08, 0.39, 0.08), "gold")
	_block(Vector3(-37.1, 0.44, z), Vector3(2.44, 0.1, 1.18), "wood", true)
	# Traces of the guests who left during the typhoon.
	var yaw := Basis(Vector3.UP, 0.24 * (index - 2))
	_fixtures.box("cream", Vector3(-37.7, 0.51, z + 0.17), Vector3(0.41, 0.04, 0.31), yaw)
	_fixtures.box(accent, Vector3(-37.7, 0.54, z + 0.17), Vector3(0.42, 0.02, 0.32), yaw)
	for guest in range(1 + index % 2):
		var cup := Vector3(-36.52, 0.49, z - 0.25 + guest * 0.5)
		_fixtures.drum("cream", cup + Vector3.UP * 0.01, 0.23, 0.02)
		_fixtures.drum("cream", cup + Vector3.UP * 0.09, 0.13, 0.14)
		_fixtures.drum("dark", cup + Vector3.UP * 0.16, 0.11, 0.005)
	for bulb in range(-1, 2):
		var drop := 1.48 - absf(bulb) * 0.47
		var hook := Vector3(-37.1, 5.4, z + bulb * 0.75)
		_fixtures.drum("gold", hook - Vector3.UP * drop * 0.5, 0.035, drop)
		_fixtures.drum("gold", hook - Vector3.UP * drop, 0.36, 0.15)
		_fixtures.globe("lit_amber", hook - Vector3.UP * (drop + 0.19), 0.49)
	_downlight(Vector3(-37.1, 3.46, z), Color("ffdab0"))
	# A slatted portal frames the bed without closing either side passage.
	for bank: float in [-1.0, 1.0]:
		_block(Vector3(-42, 2.25, z + bank * 2.67), Vector3(0.21, 4.5, 1.37), "dark", true)
		for rib in range(6):
			_block(Vector3(-41.85, 2.25, z + bank * (2.08 + rib * 0.23)), Vector3(0.12, 4.5, 0.1), "wood")
		_block(Vector3(-41.83, 2.18, z + bank * 2.0), Vector3(0.055, 4.36, 0.048), "gold")
		_block(Vector3(-42.0, 5.0, z + bank * 2.67), Vector3(0.19, 1.0, 0.19), "wood")
		# Cove lighting and warm wood panels continue the portal lines into the bedroom.
		var edge := z + bank * 4.8
		_block(Vector3(-50.85, 0.43, edge), Vector3(17.2, 0.86, 0.24), "wood")
		_block(Vector3(-50.85, 0.89, edge), Vector3(17.2, 0.065, 0.27), "gold")
		_block(Vector3(-50.85, 4.37, edge), Vector3(17.2, 0.3, 0.26), "wood")
		_block(Vector3(-50.85, 4.2, edge), Vector3(17.2, 0.05, 0.21), "lit_amber")
		for x in [-45.0, -49.5, -54.0]:
			_block(Vector3(x, 2.48, edge), Vector3(0.47, 3.47, 0.3), "wood")
			_block(Vector3(x, 2.21, edge - bank * 0.23), Vector3(0.11, 1.42, 0.16), "lit_amber")
	_block(Vector3(-42, 4.41, z), Vector3(0.42, 0.26, 6.72), "wood")
	_block(Vector3(-42, 4.24, z), Vector3(0.12, 0.08, 4.0), "lit_amber")
	_suite_bed(Vector3(-49.5, 0, z), accent)

func _suite_bed(pos: Vector3, accent: String) -> void:
	_block(pos, Vector3(5.9, 0.035, 5.95), "wood")
	_block(pos + Vector3(0, 0.26, 0), Vector3(2.3, 0.5, 2.14), "dark", true)
	_soft(pos + Vector3(0, 0.61, 0), Vector3(2.38, 0.25, 2.24), "white")
	_soft(pos + Vector3(0.46, 0.77, 0), Vector3(1.57, 0.16, 2.32), "cream")
	_soft(pos + Vector3(0.86, 0.85, 0), Vector3(0.53, 0.09, 2.39), accent)
	_block(pos + Vector3(-1.38, 1.03, 0), Vector3(0.25, 2.06, 4.86), "wood", true)
	# Stepped sunburst, with the highest point in the centre of the headboard.
	for i in range(-4, 5):
		var h := 2.36 - absf(i) * 0.24
		_block(pos + Vector3(-1.39, 1.0 + h * 0.5, i * 0.31), Vector3(0.33, h, 0.3), "gold")
		_block(pos + Vector3(-1.22, 1.0 + h * 0.5, i * 0.31), Vector3(0.05, h - 0.09, 0.26), accent)
	for side: float in [-1.0, 1.0]:
		_fixtures.soft("white", pos + Vector3(-0.93, 1.01, side * 0.54), Vector3(0.2, 0.65, 0.97), Basis(Vector3.BACK, 0.35))
		_fixtures.soft("cream", pos + Vector3(-0.66, 0.91, side * 0.43), Vector3(0.23, 0.45, 0.7), Basis(Vector3.BACK, 0.5))
		_block(pos + Vector3(-0.82, 0.29, side * 1.83), Vector3(0.73, 0.58, 0.82), "wood", true)
		_block(pos + Vector3(-0.82, 0.61, side * 1.83), Vector3(0.82, 0.08, 0.92), "stone")
		_block(pos + Vector3(-1.21, 1.41, side * 1.83), Vector3(0.15, 1.08, 0.29), "gold")
		_block(pos + Vector3(-1.09, 1.41, side * 1.83), Vector3(0.13, 0.77, 0.17), "lit_amber")

func _public_areas(floor_number: int) -> void:
	# Courts flank the core. The lane at |z| = 16 leads from the stairs to the gallery.
	_interiors.courts(self, floor_number)
	for z: float in [-21.0, 21.0]:
		for x: float in [-8.0, 6.0]:
			_block(Vector3(x, 5.52, z), Vector3(2.0, 0.09, 0.40), "lit_amber")
			_downlight(Vector3(x, 5.42, z), Color("ddebea"))

func _downlight(pos: Vector3, tint: Color) -> void:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation_degrees.x = -90.0
	light.light_color = tint
	light.light_energy = 2.35
	light.spot_range = 8.0
	light.spot_angle = 66.0
	light.spot_attenuation = 0.62
	light.spot_angle_attenuation = 0.68
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 16.0
	light.distance_fade_length = 6.0
	light.light_bake_mode = Light3D.BAKE_STATIC
	light.light_volumetric_fog_energy = 0.0
	add_child(light)

func _bed(pos: Vector3) -> void:
	_block(pos + Vector3(0, 0.32, 0), Vector3(3.76, 0.64, 2.34), "wood", true)
	_soft(pos + Vector3(0, 0.72, 0), Vector3(3.7, 0.22, 2.28), "cream")
	_soft(pos + Vector3(-1.31, 0.90, 0), Vector3(0.68, 0.17, 1.98), "white")
	_soft(pos + Vector3(0.93, 0.86, 0), Vector3(1.31, 0.1, 2.3), "blue")

func _table(pos: Vector3, finish: String) -> void:
	_block(pos + Vector3(0, 0.78, 0), Vector3(3.3, 0.16, 1.52), finish, true)
	for x in [-1.22, 1.22]:
		_block(pos + Vector3(x, 0.36, 0), Vector3(0.14, 0.72, 1.22), "dark")
		for z in [-1.20, 1.20]:
			var seat := pos + Vector3(x * 0.73, 0, z)
			_chair(seat, 0.0 if z > 0.0 else PI, "green", finish)
			_collider(seat + Vector3.UP * 0.4, Vector3(0.64, 0.8, 0.55))
	_block(pos + Vector3(0, 0.99, 0), Vector3(0.17, 0.26, 0.17), "lit_amber")

# Cushion, back and two sled sides; the back is on the +Z side before the turn.
func _chair(pos: Vector3, turn: float, cushion: String, frame: String) -> void:
	var axes := Basis(Vector3.UP, turn)
	_fixtures.soft(cushion, pos + Vector3.UP * 0.46, Vector3(0.50, 0.09, 0.48), axes)
	_fixtures.soft(cushion, pos + axes * Vector3(0, 0.80, 0.235), Vector3(0.44, 0.40, 0.06), axes * Basis(Vector3.RIGHT, 0.10))
	for side: float in [-1.0, 1.0]:
		var x := side * 0.26
		_fixtures.box(frame, pos + axes * Vector3(x, 0.50, 0.23), Vector3(0.045, 1.0, 0.05), axes)
		_fixtures.box(frame, pos + axes * Vector3(x, 0.21, -0.21), Vector3(0.045, 0.42, 0.05), axes)
		_fixtures.box(frame, pos + axes * Vector3(x, 0.40, 0.0), Vector3(0.04, 0.05, 0.46), axes)

func _soft(pos: Vector3, size: Vector3, finish: String, solid := false) -> void:
	_fixtures.soft(finish, pos, size)
	if solid:
		_collider(pos, size)

func _block(pos: Vector3, size: Vector3, finish: String, solid := false) -> void:
	_fixtures.box(finish, pos, size)
	if solid:
		_collider(pos, size)

func _collider(pos: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = pos
	_static.add_child(collision)

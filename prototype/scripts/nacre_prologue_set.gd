extends Node3D
## Mainland rescue station and the removable cabin dressing of the campaign's
## actual Alpha helicopter. All actor and camera poses are sampled absolutely.
const Presentation = preload("res://scripts/presentation_geometry.gd")
const Story = preload("res://scripts/nacre_prologue_director.gd")
const Assets = preload("res://scripts/rescue_asset_catalog.gd")
const RADAR = preload("res://shaders/nacre_radar.gdshader")
const FACE = preload("res://assets/fonts/OpenSans-CondBold.ttf")
const Island = preload("res://scripts/nacre_island.gd")
const BASE := Vector3(-106.0, Island.SEA_Y + 24.0, 498.0)
const PAD := Vector3(-7.0, 1.24, -16.0)
const CABIN_EYE := Vector3(0.69, 1.13, 0.49)
const CABIN_LOOK := Vector3(-0.75, 1.05, -0.29)
const COAST_ANGLES := ["buoy", "low_harbour", "wall", "quay", "landfall", "from_above"]
const END_OFFSET := Vector3(-34.0, 28.0, 110.0)

var world: Node3D
var aircraft: Node3D
var station: Node3D
var cabin: Node3D
var instructor: Node3D
var technician: Node3D
var medic: Node3D
var bag: Node3D
var radar: ShaderMaterial
var bulletin: Label3D
var alarm_lamp: OmniLight3D
var original_aircraft: Transform3D
var original_parts: Dictionary = {}
var canopy: MeshInstance3D
var original_glass: Material
var shot_times: Dictionary = {}
var original_visible := true
var clear_air := -1.0

func build(campaign_world: Node3D) -> void:
	if is_instance_valid(station):
		return
	world = campaign_world
	aircraft = world.helicopters[0]
	original_aircraft = aircraft.global_transform
	original_visible = aircraft.visible
	for id: String in ["DoorLeft", "DoorRight", "Rotor", "TailRotor"]:
		original_parts[id] = aircraft.get_node(id).transform
	canopy = aircraft.get_node("CockpitCanopy")
	original_glass = canopy.material_override
	for i in Story.SHOTS.size():
		var shot: Dictionary = Story.SHOTS[i]
		var end := float(Story.SHOTS[i+1].at) if i+1 < Story.SHOTS.size() else Story.DURATION
		shot_times[shot.id] = Vector2(shot.at,end-float(shot.at))
	station = _group(self, "BaseLittorale", BASE)
	cabin = _group(self, "CabineAlpha", Vector3.ZERO)
	_build_station()
	_build_crew()
	_build_cabin()
	station.hide()
	cabin.hide()

func _group(parent: Node3D, id: String, pos: Vector3) -> Node3D:
	var group := Node3D.new()
	group.name = id
	parent.add_child(group)
	group.position = pos
	return group

func _box(parent: Node3D, pos: Vector3, size: Vector3, finish_id: String) -> MeshInstance3D:
	return world._box(parent, pos, size, world.materials[finish_id])

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, finish_id: String) -> MeshInstance3D:
	return Presentation._beam(world, parent, a, b, radius, world.materials[finish_id])

func _mark(parent: Node3D, pos: Vector3, caption: String, height: float, ink: Color = Color("d6efdf")) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.font = FACE
	label.text = caption
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = ink
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	parent.add_child(label)
	return label

func _prop(id: String, parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var obj: Node3D = Assets.instantiate(id)
	parent.add_child(obj)
	obj.position = pos
	obj.rotation.y = yaw
	return obj

func _lamp(parent: Node3D, pos: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	parent.add_child(light)
	light.position = pos
	return light

func _build_station() -> void:
	# An apron built into the mainland shore. Briefing and locker bays share
	# the same space; the opening at x=-9 leads to Alpha's marked stand.
	_box(station, Vector3(-2,-13,-6), Vector3(86,25.5,78), "concrete")
	_box(station, Vector3(-1,-0.12,-5), Vector3(52,0.24,46), "stone")
	for x: float in [-24.0, 21.0]:
		_box(station, Vector3(x,0.17,-7), Vector3(0.36,0.34,45), "concrete")
	for z: float in [-21.0,-11.0]:
		_box(station, Vector3(-7,0.022,z), Vector3(11.0,0.025,0.16), "yellow")
	for x: float in [-12.5,-1.5]:
		_box(station, Vector3(x,0.022,-16), Vector3(0.16,0.025,10.0), "yellow")
	_box(station, Vector3(-7,0.024,-16), Vector3(2.55,0.025,0.34), "white")
	for x: float in [-8.28,-5.72]:
		_box(station, Vector3(x,0.024,-16), Vector3(0.34,0.025,3.9), "white")
	# Weatherproof command-room wall with a clear apron exit on its left.
	_box(station, Vector3(2.8,2.35,-4.1), Vector3(14.0,4.7,0.22), "blue")
	_box(station, Vector3(9.8,2.35,1.5), Vector3(0.22,4.7,11.3), "concrete")
	_box(station, Vector3(-0.2,4.82,1.2), Vector3(20.5,0.18,12.0), "dark")
	for x: float in [-9.4,-4.5,0.4,5.3,9.5]:
		_box(station, Vector3(x,4.58,1.1), Vector3(0.19,0.24,11.6), "metal")
		_box(station, Vector3(x,2.30,6.6), Vector3(0.23,4.6,0.22), "metal")
	for x: float in [-7.2,-2.4,2.7,7.3]:
		_box(station, Vector3(x,4.55,0.7), Vector3(2.4,0.08,0.17), "lit_blue")
	_box(station, Vector3(1.4,2.68,-3.90), Vector3(7.0,2.86,0.20), "black_metal")
	var screen := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(4.0,2.14)
	screen.mesh = plane
	radar = ShaderMaterial.new()
	radar.shader = RADAR
	screen.material_override = radar
	station.add_child(screen)
	screen.position = Vector3(0.12,2.58,-3.782)
	_mark(station, Vector3(3.55,3.46,-3.77), "SÉCURITÉ CIVILE", 0.23)
	_mark(station, Vector3(3.55,3.12,-3.77), "SECTEUR DE NACRE", 0.14, Color("8baaa9"))
	bulletin = _mark(station, Vector3(3.53,2.57,-3.76), "VEILLE TYPHON", 0.23, Color("f7bb69"))
	_mark(station, Vector3(3.54,1.90,-3.77), "BOUÉE 04  /  MARÉGRAPHE", 0.12)
	_mark(station, Vector3(1.07,4.23,-3.93), "POSTE DE COORDINATION MARITIME", 0.21)
	# Workstations, radio, incident trays, practical reading and alert lights.
	_box(station, Vector3(0.85,1.01,-2.88), Vector3(6.15,0.14,0.84), "metal")
	for x: float in [-1.75,3.45]:
		_box(station, Vector3(x,0.50,-2.86), Vector3(0.52,1.0,0.67), "dark")
	_box(station, Vector3(2.18,1.27,-2.85), Vector3(0.71,0.37,0.19), "dark")
	_box(station, Vector3(2.18,1.29,-2.746), Vector3(0.58,0.24,0.015), "screen")
	_prop("rescue_radio",station,Vector3(1.45,1.08,-2.63),0.25)
	_box(station, Vector3(-0.23,1.10,-2.66), Vector3(0.53,0.032,0.34), "cream").rotation.y = -0.16
	_lamp(station, Vector3(1.0,3.85,-0.20), Color("d6ebe5"), 2.9, 9.0)
	alarm_lamp = _lamp(station, Vector3(4.15,3.40,-3.35), Color("ff9b67"), 0.0, 5.0)
	# The wall of screens lights the faces of the watch.
	_lamp(station, Vector3(3.30,1.95,-2.75), Color("bfe0e6"), 1.15, 2.6)
	_build_lockers()
	_build_hangar()

func _build_hangar() -> void:
	# The second aircraft's hangar closes the apron behind the stand.
	var hangar := _group(station, "HangarDesEquipages", Vector3(7.6,0,-26.6))
	_box(hangar, Vector3(0,5.6,-1.0), Vector3(27.0,11.2,2.4), "concrete")
	_box(hangar, Vector3(0,11.4,-0.8), Vector3(27.6,0.4,3.2), "dark")
	_box(hangar, Vector3(-4.6,3.5,0.23), Vector3(14.6,7.0,0.08), "black_metal")
	for i in 5:
		_box(hangar, Vector3(-10.6+i*3.0,3.5,0.30), Vector3(0.16,7.0,0.12), "metal")
	for h: float in [1.5,3.1,4.7]:
		_box(hangar, Vector3(-4.6,h,0.29), Vector3(14.4,0.07,0.06), "metal")
	_box(hangar, Vector3(-4.6,7.25,0.36), Vector3(14.8,0.16,0.16), "lit_amber")
	_box(hangar, Vector3(-9.1,1.3,0.31), Vector3(2.8,2.6,0.05), "lit_amber")
	_mark(hangar, Vector3(-4.6,8.6,0.24), "ÉQUIPAGES  /  ALPHA  BRAVO", 0.80)
	for x: float in [-11.0,-1.0]:
		_lamp(hangar, Vector3(x,6.5,2.6), Color("ffcf96"), 2.4, 13.0)

func _build_lockers() -> void:
	var bay := _group(station, "VestiaireIntervention", Vector3(-3.8,0,1.2))
	# Open-sided locker rack behind the changing bench.
	for i in 3:
		var x := -1.50 + i * 0.84
		_box(bay, Vector3(x,1.18,-0.74), Vector3(0.82,2.36,0.12), "blue")
		_box(bay, Vector3(x-0.40,1.18,-0.45), Vector3(0.06,2.36,0.65), "metal")
		for h: float in [0.18,1.77,2.32]:
			_box(bay, Vector3(x,h,-0.45), Vector3(0.80,0.06,0.66), "metal")
		_box(bay, Vector3(x,1.19,-0.47), Vector3(0.38,0.71,0.17), "orange")
		_box(bay, Vector3(x,1.08,-0.372), Vector3(0.37,0.08,0.02), "yellow")
	_box(bay, Vector3(0.60,1.18,-0.45), Vector3(0.06,2.36,0.65), "metal")
	_mark(bay, Vector3(-0.47,2.64,-0.64), "DÉPART IMMÉDIAT   /   ALPHA", 0.15)
	_box(bay, Vector3(-0.63,0.56,0.80), Vector3(2.86,0.13,0.61), "wood")
	for x: float in [-1.77,0.52]:
		_box(bay, Vector3(x,0.26,0.80), Vector3(0.10,0.52,0.55), "metal")
	_prop("rescue_helmet",bay,Vector3(-1.26,1.80,-0.43))
	_prop("rope_coil",bay,Vector3(0.11,0.63,0.8))
	_prop("equipment_case",bay,Vector3(-2.17,0.02,-0.20),0.5)
	_prop("extinguisher",station,Vector3(-4.56,0.01,-3.98))
	_lamp(bay, Vector3(-0.8,3.4,1.6), Color("ffe2b9"), 2.1, 5.1)

func _build_crew() -> void:
	instructor = Presentation.human(world, station, Vector3(2.22,0,-1.63), world.materials["blue"], false)
	instructor.name = "Coordinatrice"
	instructor.rotation.y = -0.78
	# Varga wears her hair tied back.
	for knot: Array in [[Vector3(0,1.70,0.118),Vector3(0.112,0.128,0.062)],[Vector3(0,1.665,0.196),Vector3(0.056,0.060,0.050)]]:
		_oval(instructor,knot[0],knot[1],"dark")
	technician = Presentation.human(world, station, Vector3(-5.10,0,2.63), world.materials["orange"], true)
	technician.name = "SecouristeAlpha"
	bag = _prop("trauma_bag",station,Vector3(-4.74,0.63,2.00))
	# An operator listens at the maritime radio at the other end of the desk.
	var operator: Node3D = Presentation.human(world, station, Vector3(-1.47,0,-1.65), world.materials["green"], false)
	operator.rotation.y = 0.10
	operator.get_node("LeftArm").rotation.x = 0.89

func _oval(parent: Node3D, pos: Vector3, radii: Vector3, finish_id: String) -> MeshInstance3D:
	return Presentation._sphere(parent, pos, radii, world.materials[finish_id])

func _build_cabin() -> void:
	# Port-side medic sits opposite the camera. The starboard exit is kept
	# clear from sill to overhead handrail throughout the camera movement.
	medic = _group(cabin, "SecouristeAssis", Vector3(-0.79,0.0,-0.04))
	medic.rotation.y = -PI * 0.5
	_oval(medic,Vector3(0,0.82,0),Vector3(0.27,0.38,0.17),"orange")
	_box(medic,Vector3(0,0.65,0),Vector3(0.46,0.11,0.30),"dark")
	_oval(medic,Vector3(0,1.30,-0.013),Vector3(0.15,0.185,0.15),"skin")
	_oval(medic,Vector3(0,1.40,0.006),Vector3(0.183,0.135,0.189),"white")
	_oval(medic,Vector3(0,1.344,-0.118),Vector3(0.14,0.055,0.069),"window")
	for sign_x: float in [-1.0,1.0]:
		var x := 0.122 * sign_x
		_rod(medic,Vector3(x,0.47,0),Vector3(x,0.44,-0.28),0.093,"blue")
		_rod(medic,Vector3(x,0.44,-0.28),Vector3(x,0.115,-0.30),0.078,"dark")
		_oval(medic,Vector3(x,0.112,-0.37),Vector3(0.105,0.08,0.16),"black_metal")
		_rod(medic,Vector3(sign_x*0.19,1.05,0),Vector3(sign_x*0.26,0.81,-0.07),0.075,"orange")
		_rod(medic,Vector3(sign_x*0.26,0.81,-0.07),Vector3(sign_x*0.15,0.75,-0.26),0.061,"orange")
		_oval(medic,Vector3(sign_x*0.14,0.74,-0.26),Vector3(0.055,0.052,0.07),"black_metal")
		_rod(medic,Vector3(sign_x*0.16,1.10,-0.09),Vector3(sign_x*0.08,0.70,-0.17),0.028,"dark")
		_oval(medic,Vector3(sign_x*0.16,1.31,0),Vector3(0.047,0.074,0.071),"black_metal")
	_box(medic,Vector3(0.0,0.85,-0.174),Vector3(0.40,0.048,0.02),"yellow")
	_box(medic,Vector3(0.0,0.72,-0.18),Vector3(0.11,0.07,0.04),"metal")
	_rod(medic,Vector3(0.165,1.30,-0.018),Vector3(0.14,1.23,-0.19),0.011,"dark")
	# Reuse the ship's orange cabin shell, door mouths, pilot and pilot seat.
	# Only interior-facing dress is added to the existing operational aircraft.
	for z: float in [-0.53,0.30,1.08]:
		_rod(cabin,Vector3(-1.11,1.54,z),Vector3(1.09,1.54,z),0.040,"dark")
		_box(cabin,Vector3(0,1.495,z),Vector3(0.46,0.025,0.064),"lit_amber")
	_rod(cabin,Vector3(0.89,1.44,-0.59),Vector3(0.89,1.44,1.15),0.023,"yellow")
	for z: float in [0.09,0.82]:
		_rod(cabin,Vector3(0.88,1.44,z),Vector3(0.88,1.26,z),0.017,"dark")
		_rod(cabin,Vector3(0.88,1.26,z),Vector3(0.88,1.26,z+0.12),0.023,"metal")
		_rod(cabin,Vector3(0.88,1.26,z+0.12),Vector3(0.88,1.44,z+0.12),0.017,"dark")
	for x: float in [-0.96,-0.75,-0.54]:
		_rod(cabin,Vector3(x,0.33,1.44),Vector3(x+0.11,1.42,1.44),0.012,"yellow")
	for y: float in [0.48,0.80,1.12]:
		_rod(cabin,Vector3(-1.05,y,1.44),Vector3(-0.34,y,1.44),0.011,"yellow")
	_box(cabin,Vector3(0.28,1.12,1.445),Vector3(0.78,0.44,0.026),"cream")
	_mark(cabin,Vector3(0.28,1.12,1.424),"HÉLIX 2\nALPHA",0.115,Color("18272c")).rotation.y = PI
	var console := _group(cabin,"TableauDeBord",Vector3(0,0.83,-2.0))
	console.rotation.x = -0.24
	_box(console,Vector3.ZERO,Vector3(1.65,0.37,0.14),"black_metal")
	for x: float in [-0.61,-0.33,0.33,0.61]:
		_box(console,Vector3(x,0.025,0.077),Vector3(0.18,0.12,0.012),"screen")
		_box(console,Vector3(x,-0.015,0.086),Vector3(0.14,0.011,0.012),"lit_blue")
	for x: float in [-0.07,0.07]:
		_oval(console,Vector3(x,0.024,0.082),Vector3(0.047,0.047,0.009),"metal")
		_box(console,Vector3(x,0.035,0.092),Vector3(0.015,0.049,0.008),"lit_amber")
	for x: float in [-0.44,0.44]:
		_box(cabin,Vector3(x,0.63,-1.26),Vector3(0.45,0.56,0.10),"dark")
		_rod(cabin,Vector3(x,0.32,-1.80),Vector3(x,0.72,-1.69),0.027,"metal")
		_box(cabin,Vector3(x,0.73,-1.69),Vector3(0.14,0.041,0.042),"black_metal")
	_lamp(cabin,Vector3(0.36,1.35,0.72),Color("ffdfb4"),0.79,3.1)

func _airframe(fraction: float) -> Transform3D:
	var phase := clampf(fraction,0.0,1.0)
	var position_now := (BASE + PAD).lerp(original_aircraft.origin + END_OFFSET, smoothstep(0.0,1.0,phase))
	position_now.y = lerpf(BASE.y + PAD.y, original_aircraft.origin.y + END_OFFSET.y, smoothstep(0.0,0.90,phase))
	var bank := sin(PI * phase)
	return Transform3D(Basis.from_euler(Vector3(-0.075 * smoothstep(0.0,0.35,phase),-0.19 * bank,-0.035 * bank)),position_now)

func _frame(eye: Vector3, look: Vector3, fov: float) -> Dictionary:
	return {"position":eye, "target":look, "fov":fov}

func _from_station(eye: Vector3, look: Vector3, fov: float) -> Dictionary:
	return _frame(station.to_global(eye), station.to_global(look), fov)

func _from_cabin(eye: Vector3, look: Vector3, fov: float) -> Dictionary:
	return _frame(aircraft.to_global(eye), aircraft.to_global(look), fov)

func _ready_crew(shot: String, p: float) -> void:
	var pointing := 0.68 + 0.23 * sin(PI*p) if shot in ["briefing","alert"] else 0.22
	instructor.get_node("RightArm").rotation.x = pointing
	instructor.get_node("RightArm").rotation.z = 0.44
	# Weight shifts from one foot to the other; the alert turns the watch toward the screen.
	var clock: float = shot_times[shot].x + p * shot_times[shot].y
	var turned := smoothstep(0.10,0.45,p) if shot == "alert" else 0.0
	instructor.rotation = Vector3(0.012*sin(clock*1.3),-0.78+0.34*turned+0.05*sin(clock*0.7),0.010*sin(clock*0.9))
	technician.visible = shot in ["briefing","alert","gear"] or (shot == "boarding" and p < 0.85)
	bag.visible = technician.visible
	if not technician.visible:
		return
	var moving := 0.0
	var stride := 0.0
	var yaw := 0.0
	var actor_pos := Vector3(-5.10,0.0,2.63)
	var start_bag := Vector3(-4.74,0.63,2.00)
	var grip := 0.0
	var reach := 0.0
	if shot == "gear":
		reach = sin(PI * smoothstep(0.00,0.54,p))
		grip = smoothstep(0.21,0.42,p)
		var around_bench := smoothstep(0.38,0.59,p)
		actor_pos = actor_pos.lerp(Vector3(-6.72,0,2.77),around_bench)
		var depart := smoothstep(0.59,1.0,p)
		actor_pos = actor_pos.lerp(Vector3(-6.75,0,-7.95),depart)
		yaw = (PI*0.48) * sin(PI*smoothstep(0.37,0.65,p))
		moving = smoothstep(0.37,0.46,p)
		stride = p * 61.0
	elif shot == "boarding":
		var crossing := smoothstep(0.0,0.58,p)
		actor_pos = Vector3(-6.75,0,-7.95).lerp(Vector3(-4.79,0,-15.57),crossing)
		var climb := smoothstep(0.58,0.88,p)
		actor_pos = actor_pos.lerp(PAD+Vector3(-0.06,0.09,0.43),climb)
		yaw = lerpf(-0.20,PI*0.50,smoothstep(0.49,0.68,p))
		grip = 1.0
		moving = 1.0-climb
		stride = 61.0 + p * 34.0
	technician.position = actor_pos
	technician.rotation.y = yaw
	technician.scale.y = 1.0 - (0.24 * smoothstep(0.56,0.83,p) if shot == "boarding" else 0.03 * reach)
	world._pose_human_walk(technician, stride, moving)
	technician.get_node("RightArm").rotation.x = 0.40 * grip + 0.93 * reach
	var under_hand := actor_pos + Basis(Vector3.UP,yaw) * Vector3(0.33,0.45,-0.24)
	bag.position = start_bag.lerp(under_hand,grip)
	bag.rotation.y = yaw

func sample(shot: String, fraction: float, reduced_motion: bool = false) -> Dictionary:
	if not is_instance_valid(aircraft):
		return {}
	var p := clampf(fraction,0.0,1.0)
	var supported := shot in ["briefing","alert","gear","boarding","cabin","pullback"]
	station.visible = supported and (shot not in ["cabin","pullback"] or (shot == "cabin" and p < 0.72))
	cabin.visible = shot in ["boarding","cabin","pullback"]
	aircraft.visible = supported
	if not supported:
		return {}
	var flight := 0.5 * p if shot == "cabin" else (0.5 + 0.5 * p if shot == "pullback" else 0.0)
	aircraft.global_transform = _airframe(flight)
	cabin.global_transform = aircraft.global_transform
	var door_open := 1.0 - smoothstep(0.32,0.58,p) if shot == "pullback" else 1.0
	world._set_aircraft_door(aircraft,door_open)
	canopy.material_override = world.materials["clear_glass"] if cabin.visible else original_glass
	var interval: Vector2 = shot_times[shot]
	var time := interval.x + p * interval.y
	aircraft.get_node("Rotor").rotation.y = fposmod(time * 28.0,TAU)
	aircraft.get_node("TailRotor").rotation.x = fposmod(time * 41.0,TAU)
	_ready_crew(shot,p)
	var alert := shot != "briefing"
	bulletin.text = "ALERTE TSUNAMI" if alert else "TYPHON EN COURS"
	bulletin.modulate = Color("ff9167") if alert else Color("f7bb69")
	alarm_lamp.light_energy = 1.75 if alert else 0.0
	radar.set_shader_parameter("alert",1.0 if alert else 0.0)
	radar.set_shader_parameter("clock",0.0 if reduced_motion else (p * 1.3 + (1.3 if alert else 0.0)))
	return _view(Story.angle_at(minf(time, interval.x + interval.y - 0.0001)).id, shot, p, time, reduced_motion)

## One pose per angle. `u` runs from 0 to 1 between its cuts.
func _view(angle: String, shot: String, p: float, time: float, reduced_motion: bool) -> Dictionary:
	var u: float = 0.5 if reduced_motion else Story.angle_at(time).local
	match angle:
		"base_night":
			return _from_station(Vector3(12.6,1.10,15.5).lerp(Vector3(11.2,1.30,13.4),u), Vector3(-2.6,2.35,-2.4), 44.0)
		"watch_desk":
			return _from_station(Vector3(-2.75,1.78,0.55).lerp(Vector3(-2.35,1.74,-0.05),u), Vector3(0.35,2.22,-3.7), 47.0)
		"varga":
			return _from_station(Vector3(3.66,1.64,-2.02).lerp(Vector3(3.46,1.63,-1.96),u), Vector3(2.26,1.57,-1.66), 35.0)
		"radar":
			return _from_station(Vector3(1.05,2.30,-0.55).lerp(Vector3(0.82,2.42,-1.55),u), Vector3(0.80,2.58,-3.78), 50.0)
		"varga_alert":
			return _from_station(Vector3(1.66,1.70,-2.72).lerp(Vector3(1.74,1.68,-2.56),u), Vector3(2.24,1.60,-1.55), 37.0)
		"kit":
			return _from_station(Vector3(-3.55,1.18,3.15).lerp(Vector3(-3.72,1.12,3.02),u), Vector3(-4.86,0.92,2.02), 44.0)
		"locker":
			return _from_station(Vector3(-2.65,1.72,4.85).lerp(Vector3(-2.30,1.66,4.05),u), Vector3(-5.0,1.16,1.25).lerp(Vector3(-6.2,1.22,0.0),u), 52.0)
		"walk_out":
			return _from_station(Vector3(-5.75,1.22,3.4).lerp(Vector3(-6.0,1.30,-1.8),smoothstep(0.0,1.0,u)), Vector3(-6.85,1.62,-14.0), 48.0)
		"rotor":
			return _from_station(Vector3(-12.8,0.42,-21.6).lerp(Vector3(-12.0,0.52,-21.0),u), Vector3(-6.6,2.45,-14.6), 60.0)
		"over_sea":
			return _from_cabin(Vector3(7.6,-0.5,-11.0).lerp(Vector3(10.2,1.6,-8.0),u), Vector3(-0.4,0.9,0.6), 44.0)
		"departure":
			return _departure_view(p,reduced_motion)
	if shot == "boarding":
		var board := smoothstep(0.0,1.0,p)
		if reduced_motion:
			return _from_cabin(Vector3(3.54,1.21,2.25),Vector3(-0.1,0.97,0.21),66.0) if p < 0.72 else _from_cabin(CABIN_EYE,CABIN_LOOK,67.0)
		# Settle in line with the actual open door before crossing the sill.
		var eye := Vector3(6.0,0.75,5.1).lerp(Vector3(2.12,1.19,0.49),smoothstep(0.0,0.62,p))
		eye = eye.lerp(CABIN_EYE,smoothstep(0.62,1.0,p))
		return _from_cabin(eye, Vector3(-0.09,0.88,0.19).lerp(CABIN_LOOK,board),lerpf(60.0,67.0,board))
	var sway := 0.0 if reduced_motion else sin(PI*p)
	return _from_cabin(CABIN_EYE + Vector3(0,0.024*sway,-0.27*sway), CABIN_LOOK.lerp(Vector3(-0.34,1.03,-1.54),0.61*sway), 67.0)

## The harbour seen during the storm and the wave. `u` runs between cuts.
static func coast_view(angle: String, u: float) -> Dictionary:
	var sea := Island.SEA_Y
	match angle:
		"buoy":
			return {"position": Vector3(-56,sea-6.4,112).lerp(Vector3(-57,sea-6.0,111),u), "target": Vector3(-68.5,sea-5.0,92), "fov": 36.0}
		"low_harbour":
			return {"position": Vector3(-52,sea+7.5,50).lerp(Vector3(-54,sea+9.0,54),u), "target": Vector3(-78,sea+13,150), "fov": 46.0}
		"wall":
			return {"position": Vector3(318,sea+62,150).lerp(Vector3(296,sea+68,120),u), "target": Vector3(-30,sea+30,150).lerp(Vector3(-30,sea+38,112),u), "fov": 46.0}
		"quay":
			return {"position": Vector3(-14,sea+21,43).lerp(Vector3(-12,sea+24,41),u), "target": Vector3(-46,sea+46,130), "fov": 68.0}
		"landfall":
			return {"position": Vector3(214,sea+92,96).lerp(Vector3(206,sea+98,84),u), "target": Vector3(-20,sea+26,96).lerp(Vector3(-24,sea+36,52),u), "fov": 58.0}
	return {"position": Vector3(-212,sea+74,168).lerp(Vector3(-222,sea+92,180),u), "target": Vector3(-52,sea+8,52), "fov": 50.0}

func _departure_view(p: float, reduced_motion: bool) -> Dictionary:
	# Follow the lens through the starboard door before moving aft. In the
	# last four seconds the eye stays behind as Alpha recedes toward the twins.
	var outside := smoothstep(0.0,0.24,p)
	if reduced_motion and p < 0.30:
		# Cross the open doorway on a level track before the locked wide shot.
		var level_eye := CABIN_EYE.lerp(Vector3(3.25, CABIN_EYE.y, CABIN_EYE.z), outside)
		var level_look := CABIN_LOOK.lerp(Vector3(0, CABIN_LOOK.y, 0.25), outside)
		return _from_cabin(level_eye, level_look, 67.0)
	var retreat := smoothstep(0.24,0.67,p)
	var eye := CABIN_EYE.lerp(Vector3(3.25,1.25,0.49),outside)
	eye = eye.lerp(Vector3(8.5,2.2,15.5),retreat)
	var anchor := _airframe(0.5 + 0.5 * minf(p,0.67))
	var look := aircraft.to_global(CABIN_LOOK.lerp(Vector3(0,0.97,0.25),outside))
	look = look.lerp(Vector3(0,17,-3),0.20*smoothstep(0.40,1.0,p))
	var fov := lerpf(67.0,55.0,retreat)
	if reduced_motion:
		anchor = _airframe(0.835)
		eye = Vector3(8.5,2.2,15.5)
		look = Vector3(-30,60,96)
		fov = 60.0
	return _frame(anchor*eye,look,fov)

## Rain hangs over the mainland: the island across the water is only a shape from the apron.
func thicken_air(angle: String) -> void:
	var air: Environment = world.get_node("environment").environment
	if clear_air < 0.0:
		clear_air = air.fog_density
	air.fog_density = 0.0085 if angle in ["base_night","kit","locker","walk_out","rotor"] else 0.0021 if angle in ["over_sea","departure"] else clear_air

func finish() -> void:
	if clear_air >= 0.0:
		world.get_node("environment").environment.fog_density = clear_air

	if is_instance_valid(aircraft):
		aircraft.global_transform = original_aircraft
		aircraft.visible = original_visible
		canopy.material_override = original_glass
		for id: String in original_parts:
			aircraft.get_node(id).transform = original_parts[id]
	if is_instance_valid(station):
		station.hide()
	if is_instance_valid(cabin):
		cabin.hide()

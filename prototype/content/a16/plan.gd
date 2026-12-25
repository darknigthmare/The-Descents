extends Control
## Relevé horizontal des colliders BoxShape3D croisant la hauteur du torse.
const Mission = preload("res://content/a16/intervention.gd")
const PALE := Color("cce6df")
const CYAN := Color("79d7c5")
const ORANGE := Color("f4bb75")
const LABEL_FONT = preload("res://content/a16/fonts/OpenSans-CondBold.ttf")
var obstacles: Array[PackedVector2Array] = []
var rescue_location := Vector2(12,-13)
var player: CharacterBody3D
var paper := Rect2()
var metre := 1.0

func take_survey(architecture: Node3D, explorer: CharacterBody3D, client: Vector3) -> void:
	player = explorer
	rescue_location = Vector2(client.x,client.z)
	obstacles.clear()
	for candidate in architecture.find_children("*", "CollisionShape3D", true, false):
		var collider := candidate as CollisionShape3D
		var body := collider.get_parent() as CollisionObject3D
		if collider.disabled or not collider.shape is BoxShape3D or body.collision_layer == 0 or body.process_mode == PROCESS_MODE_DISABLED: continue
		var half: Vector3 = (collider.shape as BoxShape3D).size * 0.5
		var center := collider.global_position
		var transform_3d := collider.global_transform
		var spread := absf(transform_3d.basis.x.y)*half.x + absf(transform_3d.basis.y.y)*half.y + absf(transform_3d.basis.z.y)*half.z
		if center.y - spread > 1.0 or center.y + spread < 1.0 or absf(center.x)>24.1 or absf(center.z)>24.1: continue
		var polygon := PackedVector2Array()
		for pair in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var point:Vector3 = transform_3d * Vector3(pair.x*half.x,0,pair.y*half.z)
			polygon.append(Vector2(point.x,point.z))
		obstacles.append(polygon)
	queue_redraw()

func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)

func screen(world: Vector2) -> Vector2:
	return paper.get_center() + world * metre

func _draw() -> void:
	var diameter := minf(size.y-35, size.x-18)
	if diameter <= 0: return
	metre = diameter / 50.0
	paper = Rect2((size - Vector2(diameter,diameter))*0.5,Vector2(diameter,diameter))
	draw_rect(Rect2(screen(Vector2(-24,-24)),Vector2.ONE*48.0*metre),Color("20353b"))
	for i in range(-20,21,5):
		draw_line(screen(Vector2(i,-24)), screen(Vector2(i,24)),Color("34484b"),1)
		draw_line(screen(Vector2(-24,i)), screen(Vector2(24,i)),Color("34484b"),1)
	draw_rect(Rect2(screen(Vector2(9,-3)),Vector2(15,6)*metre), Color("131b22"))
	for points in obstacles:
		var polygon := PackedVector2Array()
		for p in points: polygon.append(screen(p))
		if absf((polygon[1]-polygon[0]).cross(polygon[2]-polygon[0])) > 0.15:
			draw_colored_polygon(polygon,Color("78908c"))
	var route := [_xz(Mission.CLIENT_START)]
	for stop: Vector3 in Mission.WALK_ROUTE:
		route.append(_xz(stop))
	for j in range(1,route.size()): draw_dashed_line(screen(route[j-1]),screen(route[j]),CYAN,1.7,5.0)
	draw_dashed_line(screen(_xz(Mission.SOUTH_ANCHOR)),screen(_xz(Mission.NORTH_ANCHOR)),ORANGE,2.2,4)
	for place in [[Vector2(-15,2),"TERRAIN"],[Vector2(4,2),"VEST."],[Vector2(17,11),"MER"]]:
		draw_string(LABEL_FONT,screen(place[0])+Vector2(-32,3),place[1],HORIZONTAL_ALIGNMENT_CENTER,64,11,Color("bdd6d0"))
	var refuge := _xz(Mission.REFUGE)
	var camera := _xz(Mission.CAMERA_STATION)
	var markers := [[refuge,"R"],[rescue_location,"S"],[camera,"C"]]
	if rescue_location.distance_to(refuge) < 2.5:
		markers = [[refuge,"R/S"],[camera,"C"]]
	for item in markers:
		var p := screen(item[0])
		if is_instance_valid(player) and screen(_xz(player.position)).distance_to(p) < 18.0:
			var edge := p + Vector2(-17,8)
			draw_line(p,edge,CYAN,1.5,true)
			p = edge
		draw_circle(p,9,Color("0c2026")); draw_arc(p,9,0,TAU,24,CYAN,1.5,true)
		draw_string(LABEL_FONT,p+Vector2(-12,5),item[1],HORIZONTAL_ALIGNMENT_CENTER,24,13,PALE)
	if is_instance_valid(player):
		var p := screen(Vector2(player.position.x,player.position.z))
		var forward := Vector2(-sin(player.rotation.y),-cos(player.rotation.y))
		var side := Vector2(-forward.y,forward.x)
		draw_colored_polygon(PackedVector2Array([p+forward*10,p-forward*6+side*5,p-forward*6-side*5]),ORANGE)
	draw_string(LABEL_FONT,Vector2(paper.position.x+4,paper.position.y+1),"NORD",HORIZONTAL_ALIGNMENT_LEFT,-1,14,PALE)
	draw_line(screen(Vector2(-24,24))+Vector2(0,7),screen(Vector2(-14,24))+Vector2(0,7),PALE,2)
	draw_string(LABEL_FONT,screen(Vector2(-14,24))+Vector2(5,11),"10 m",HORIZONTAL_ALIGNMENT_LEFT,-1,12,PALE)

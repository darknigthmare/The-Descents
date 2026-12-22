extends Node3D
## Fixed coastal geography for all mission seeds. Elevations and spans are metres,
## in the same world coordinates as Aube, Hespérie and the canonical sea plane.
const Dimensions = preload("res://scripts/tower_dimensions.gd")
# The permanent flood line is six metres above the towers’ foundation.
const SEA_Y := Dimensions.BASE_Y + 6.0
const ORDINARY_TIDE_OFFSET := -9.0
const TERRAIN_SHADER = preload("res://shaders/nacre_stone.gdshader")
const RESORT_SHADER = preload("res://shaders/nacre_resort.gdshader")
const GRID_STEP := 5.0
const WALL_REACH := 12.0
const GRID_X := 118
const GRID_Z := 84
const GRID_ORIGIN := Vector2(-305.0, -230.0)
const RIDGE_SUMMIT := Vector2(-100.0, -100.0)
const LIGHTHOUSE := Vector2(-155.0, -78.0)
const PALACE := Vector2(119.0, 108.0)
const MARINA := Vector2(-72.0, 68.0)
const CHAPEL := Vector2(-208.0, 36.0)
const SEMAPHORE := Vector2(-112.0, -110.0)
const KIOSK := Vector2(176.0, 38.0)
const FERRY_LIGHT := Vector3(-29.5, SEA_Y + 10.4, 84.0)
const LIMESTONE := Color("#e1d6bc")
const IVORY := Color("#efe6cd")
const ROSE := Color("#cdab96")
const CONCRETE := Color("#92958b")
const JADE := Color("#448b83")
const COPPER := Color("#945e4c")
const TIMBER := Color("#896954")
const INK := Color("#374847")
const FOLIAGE := Color("#637b63")
var _transforms: Dictionary = {}
var _colours: Dictionary = {}
var _street_vertices := PackedVector3Array()
var _street_colours := PackedColorArray()
# Reuse the existing static batches. Only the harbour instances listed here
# get new transforms while the water crosses their berths.
var _tide_parts: Array[Dictionary] = []
var _moving_pivot := Vector3.INF
var _upright := Basis.IDENTITY
var _marker_is_fixed := false
var _dry_shift := Vector3.ZERO
var _stone: ShaderMaterial
var _windows: ShaderMaterial
var _ashlar: ShaderMaterial
var _tiles: ShaderMaterial
var _built := false
var _landmarks: Node3D
## Bed height and distance to the nearest wall, in metres, on the relief grid.
var harbour_chart: ImageTexture
var _bed := PackedFloat32Array()
# Walls standing in the water as [centre, size, yaw].
var _walls: Array[Array] = []
# Plots, streets and monuments as (x, z, radius), kept clear by the planting.
var _occupied: Array[Vector3] = []
var building_count := 0
var vegetation_count := 0
var street_length := 0.0
## Every walkable link as [start, end]: streets, promenade, causeway, esplanade.
var walks: Array[Array] = []

static func landmarks() -> Dictionary:
	return {
		"phare": Vector3(LIGHTHOUSE.x, ground_height(LIGHTHOUSE) + 26.0, LIGHTHOUSE.y),
		"palace": Vector3(PALACE.x, SEA_Y + 29.0, PALACE.y),
		"marina": Vector3(MARINA.x, SEA_Y + 3.0, MARINA.y),
		"gare_maritime": FERRY_LIGHT,
		"crete": Vector3(RIDGE_SUMMIT.x,ground_height(RIDGE_SUMMIT)+0.40,RIDGE_SUMMIT.y),
		"promenade": Vector3(-58.0,SEA_Y + 3.2,40.0)
	}

static func ground_height(p: Vector2) -> float:
	var x := p.x
	var z := p.y
	var outline := Vector2((x + 13.0) / 236.0, (z + 13.0) / 160.0).length()
	outline += 0.055 * sin(z * 0.041 + x * 0.017) + 0.038 * sin(x * 0.052 - z * 0.015)
	var shore := 1.0 - smoothstep(0.86,1.13,outline)
	# A crooked volcanic spine, cut by a saddle above the inundated resort.
	var spine_z := -105.0 - 12.0 * sin(x * 0.027)
	var ridge := exp(-pow((z-spine_z)/28.0,2.0)) * exp(-pow((x+76.0)/116.0,2.0))
	var summit := exp(-pow((x+106.0)/36.0,2.0) - pow((z+115.0)/34.0,2.0))
	var scar := 0.67 + 0.22 * absf(sin(x*0.057+z*0.028)) + 0.13 * sin(z*0.091-x*0.037)
	var north := (64.0*ridge + 38.0*summit) * scar
	var spur := 31.0 * exp(-pow((x+162)/36.0,2.0) - pow((z+63)/55.0,2.0))
	var hills := 19.0 * exp(-pow((x-150)/55.0,2.0) - pow((z-44)/38.0,2.0))
	var bay := 14.0 * exp(-pow((x+29)/112.0,2.0) - pow((z-80)/40.0,2.0))
	var lagoon := 8.0 * exp(-pow((x-74)/86.0,2.0) - pow((z+19)/46.0,2.0))
	var height := 2.7 + north + spur + hills - bay - lagoon + 1.6*sin(x*0.033+z*0.047)
	# The dredged marina and its seaward channel still carry water at ordinary tide.
	var basin := smoothstep(-129.0, -113.0, x) * (1.0 - smoothstep(-12.0, -4.0, x))
	basin *= smoothstep(43.0, 54.0, z) * (1.0 - smoothstep(98.0, 109.0, z))
	var channel_x := -107.0 - 0.64 * (z - 90.0)
	var channel := (1.0 - smoothstep(9.0, 17.0, absf(x - channel_x))) * smoothstep(77.0, 90.0, z)
	var terrain := lerpf(-16.0, height, shore)
	var natural := SEA_Y + lerpf(terrain, minf(terrain, -13.4), maxf(basin, channel))
	# Surveyed building pads blend back into the existing streets. A full
	# mesh-grid cell of level apron prevents gaps beneath foundation corners.
	var distance := minf(_distance_to_pad(p, Dimensions.AUBE_GROUND), _distance_to_pad(p, Dimensions.HESPERIE_GROUND))
	return lerpf(Dimensions.BASE_Y, natural, smoothstep(GRID_STEP, GRID_STEP + 9.0, distance))

static func _distance_to_pad(point: Vector2, pad: Rect2) -> float:
	return point.distance_to(point.clamp(pad.position, pad.end))

func build() -> void:
	if _built:
		return
	_built = true
	_landmarks = Node3D.new()
	_landmarks.name = "CoastalLandmarks"
	add_child(_landmarks)
	var terrain := MeshInstance3D.new()
	terrain.name = "ReliefDeNacre"
	terrain.mesh = _terrain_mesh()
	_stone = ShaderMaterial.new()
	_stone.shader = TERRAIN_SHADER
	_stone.set_shader_parameter("sea_level_y", SEA_Y)
	terrain.material_override = _stone
	terrain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
	_resort_districts()
	_build_marina()
	_build_ferry_landing()
	_build_palace()
	_build_lighthouse()
	_link_districts()
	_build_esplanade()
	_build_west_cape()
	_build_heights()
	_build_beaches()
	_plant_headland()
	_plant_groves()
	_escarpment()
	_line_shore()
	_flush_streets()
	_flush()
	_draw_harbour_chart()

func _stone_colour(p: Vector2, elevation: float, normal: Vector3) -> Color:
	var height := elevation - SEA_Y
	var variation := 0.5 + 0.5 * sin(p.x*0.051 + sin(p.y*0.071)) * cos(p.y*0.083-p.x*0.014)
	var rock := Color("#838b88").lerp(Color("#a6a28d"),variation)
	var upland := Color("#697a64").lerp(Color("#8b8b68"),variation)
	var surface := rock.lerp(upland,smoothstep(0.68,0.92,normal.y))
	var pebble := Color("#8e8d7b").lerp(Color("#c6bba0"),variation)
	# Vegetation starts above the ordinary spring tide, not above the later flood.
	var sand := 6.5*smoothstep(88.0,122.0,p.y) # The south shore stays a beach.
	var shore := smoothstep(-7.4,-3.2,height+variation*1.4-sand)
	return pebble.lerp(surface.lerp(Color("#5f7550"),0.45*smoothstep(0.80,0.97,normal.y)),shore)

func _terrain_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for row in range(GRID_Z+1):
		for col in range(GRID_X+1):
			var p := GRID_ORIGIN + Vector2(col,row)*GRID_STEP
			var h := ground_height(p)
			var dx := ground_height(p + Vector2(1,0)) - ground_height(p-Vector2(1,0))
			var dz := ground_height(p + Vector2(0,1)) - ground_height(p-Vector2(0,1))
			var n := Vector3(-dx,2.0,-dz).normalized()
			verts.append(Vector3(p.x,h,p.y))
			_bed.append(h)
			normals.append(n)
			colours.append(_stone_colour(p,h,n).srgb_to_linear())
			if col < GRID_X and row < GRID_Z:
				var a := row*(GRID_X+1)+col
				var b := a+1
				var c := a+GRID_X+1
				indices.append_array(PackedInt32Array([a,b,c,b,c+1,c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _draw_harbour_chart() -> void:
	for pad: Rect2 in [Dimensions.AUBE_GROUND,Dimensions.HESPERIE_GROUND]:
		_walls.append([pad.get_center(),pad.size,0.0])
	var columns := GRID_X+1
	var texels := PackedFloat32Array()
	texels.resize(_bed.size()*2)
	for i in _bed.size():
		texels[i*2] = _bed[i]
		texels[i*2+1] = WALL_REACH
	for wall: Array in _walls:
		var centre: Vector2 = wall[0]
		var half: Vector2 = wall[1]*0.5
		var reach := half.length()+WALL_REACH
		var first := ((centre-Vector2.ONE*reach-GRID_ORIGIN)/GRID_STEP).ceil().max(Vector2.ZERO)
		var last := ((centre+Vector2.ONE*reach-GRID_ORIGIN)/GRID_STEP).floor().min(Vector2(GRID_X,GRID_Z))
		for row in range(int(first.y),int(last.y)+1):
			for col in range(int(first.x),int(last.x)+1):
				var local := (GRID_ORIGIN+Vector2(col,row)*GRID_STEP-centre).rotated(float(wall[2])).abs()-half
				var gap := local.max(Vector2.ZERO).length()+minf(maxf(local.x,local.y),0.0)
				var i := (row*columns+col)*2+1
				texels[i] = minf(texels[i],gap)
	_bed.clear()
	var chart := Image.create_from_data(columns,GRID_Z+1,false,Image.FORMAT_RGF,texels.to_byte_array())
	chart.convert(Image.FORMAT_RGH)
	harbour_chart = ImageTexture.create_from_image(chart)

## Chart rectangle covered from texel edge to texel edge.
static func harbour_area() -> Vector4:
	var origin := GRID_ORIGIN-Vector2.ONE*GRID_STEP*0.5
	return Vector4(origin.x,origin.y,(GRID_X+1)*GRID_STEP,(GRID_Z+1)*GRID_STEP)

func _put(group: String, pos: Vector3, size: Vector3, colour: Color, turn: Basis = Basis.IDENTITY) -> void:
	if not _transforms.has(group):
		_transforms[group] = []
		_colours[group] = []
	var flooded := Transform3D(turn.scaled_local(size), pos)
	if _moving_pivot.is_finite():
		var low := Transform3D(_upright * flooded.basis, _moving_pivot + _upright * (pos - _moving_pivot) + _dry_shift)
		_tide_parts.append({"group":group, "index":_transforms[group].size(), "low":low, "flooded":flooded, "fixed":_marker_is_fixed, "berth":Vector2(_moving_pivot.x, _moving_pivot.z)})
	_transforms[group].append(flooded)
	_colours[group].append(colour)

func weather_surfaces() -> Array[ShaderMaterial]:
	return [_stone, _windows, _ashlar, _tiles]

func set_harbour_waterline(offset: float, damage: float, berth_level := Callable()) -> void:
	if not _built:
		return
	# A hull and all its fittings follow the sea at their common mooring.
	var levels: Dictionary[Vector2, float] = {}
	for part: Dictionary in _tide_parts:
		var low: Transform3D = part.low
		var flooded: Transform3D = part.flooded
		var pose := low if damage <= 0.0 else (flooded if damage >= 1.0 else low.interpolate_with(flooded, damage))
		if not part.fixed:
			var berth: Vector2 = part.berth
			if not levels.has(berth):
				levels[berth] = float(berth_level.call(berth)) if berth_level.is_valid() else offset
			pose.origin.y += levels[berth]
		(part.batch as MultiMesh).set_instance_transform(part.index, pose)
	_stone.set_shader_parameter("tide_offset", minf(offset, 0.0))
	for material in [_windows, _ashlar, _tiles]:
		material.set_shader_parameter("tide_offset", minf(offset, 0.0))

func _track_tide(pivot: Vector3, correction := Basis.IDENTITY, fixed := false, dry_shift := Vector3.ZERO) -> void:
	_moving_pivot = pivot
	_upright = correction
	_marker_is_fixed = fixed
	_dry_shift = dry_shift

func _block(p: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	_put("Maconnerie",p,size,tint,Basis(Vector3.UP,yaw))

func _beam(a: Vector3, b: Vector3, radius: float, colour: Color) -> void:
	var vector := b-a
	var direction := vector.normalized()
	var perpendicular := Vector3.RIGHT if absf(direction.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis := direction.cross(perpendicular).normalized()
	var basis := Basis(x_axis,direction,x_axis.cross(direction))
	_put("Colonnes",(a+b)*0.5,Vector3(radius*2,vector.length(),radius*2),colour,basis)

func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func _shift(center: Vector2, local: Vector2, yaw: float) -> Vector2:
	return center + local.rotated(-yaw)

func _resort_districts() -> void:
	# The water cuts across the streets. Buildings stay grouped by block;
	# the former boat basin, the towers and the open channel remain clear.
	var blocks := [
		[Vector2(-156,-13),-0.16,3,2,Vector2(27,28),2],
		[Vector2(-72,-78),-0.13,3,1,Vector2(27,26),3],
		[Vector2(24,-85),0.18,4,2,Vector2(26,26),2],
		[Vector2(129,-83),0.11,3,2,Vector2(26,25),3],
		[Vector2(157,61),-0.22,3,1,Vector2(26,26),2],
		[Vector2(4,116),0.10,3,1,Vector2(30,28),2]
	]
	var index := 0
	for block: Array in blocks:
		var center: Vector2 = block[0]
		var yaw: float = block[1]
		var columns: int = block[2]
		var rows: int = block[3]
		var spacing: Vector2 = block[4]
		var extent := Vector2(columns,rows)*spacing*0.5
		for lane in range(rows+1):
			var z := lane*spacing.y-extent.y
			_street(_shift(center,Vector2(-extent.x,z),yaw),_shift(center,Vector2(extent.x,z),yaw),4.4)
		for lane in range(columns+1):
			var x := lane*spacing.x-extent.x
			_street(_shift(center,Vector2(x,-extent.y),yaw),_shift(center,Vector2(x,extent.y),yaw),3.9)
		for row in int(block[3]):
			for col in int(block[2]):
				var grid := Vector2(col-(int(block[2])-1)*0.5,row-(int(block[3])-1)*0.5)
				var pos := _shift(center,grid*(block[4] as Vector2),yaw)
				var floors := int(block[5]) + (index*7+row)%4
				_resort_house(pos,yaw,Vector2(15.5 + (index*7)%6,12 + (index*13)%5),floors,index)
				index += 1
	# Routes joining the previously dry blocks remain visible where they climb
	# out of the water. Sanitary breaks and flooded junctions interrupt the stripes.
	var boulevards := [
		[Vector2(-156,16),Vector2(-117,34),Vector2(-80,34),Vector2(-46,34),Vector2(14,35)],
		[Vector2(-99,-43),Vector2(-126,-56),Vector2(-145,-69),LIGHTHOUSE+Vector2(4,4)],
		[Vector2(-45,-73),Vector2(-12,-71),Vector2(12,-69)],
		[Vector2(68,-77),Vector2(95,-71),Vector2(119,-65)],
		[Vector2(164,-36),Vector2(168,26),Vector2(159,48)],
		[Vector2(140,66),Vector2(125,78),Vector2(119,89)]
	]
	for path: Array in boulevards:
		for i in range(path.size()-1):
			_street(path[i],path[i+1],5.5)
	# Public sea wall on pontoons, split visibly into a raised terrace and a
	# damaged outer section. The marina entrance is beyond its western end.
	walks.append([Vector2(-119,40),Vector2(-22,40)])
	for i in range(6):
		var p := Vector2(-111.0 + 16.2*i,40.0)
		var level := SEA_Y+2.1 if i!=4 else SEA_Y+0.1
		var tilt := Basis(Vector3.FORWARD,0.075) if i==4 else Basis.IDENTITY
		if i == 4:
			_track_tide(_at(p,level), tilt.inverse(), true, Vector3.UP * 2.0)
		_put("Maconnerie",_at(p,level),Vector3(15.8,2.8,8.0),LIMESTONE,tilt)
		for side in [-1.0,1.0]:
			_block(_at(p+Vector2(0,side*3.8),level+1.4),Vector3(15.8,0.4,0.45),IVORY)
		_track_tide(Vector3.INF)
		# Concrete seawall beneath the promenade reaches the old harbour floor.
		_block(_at(p,SEA_Y-6.6),Vector3(15.5,13.6,6.8),CONCRETE)
		if i!=4:
			_palm(_at(p+Vector2(-4,-2),level+1.4),6.9+i*0.31,i*1.21)
			_block(_at(p+Vector2(4,1),level+1.82),Vector3(3.5,0.65,0.8),TIMBER)

func _resort_house(p: Vector2, yaw: float, span: Vector2, floors: int, variant: int) -> void:
	building_count += 1
	_occupied.append(Vector3(p.x, p.y, span.length() * 0.5 + 2.0))
	_walls.append([p,span+Vector2(3.7,3.0),yaw])
	var relief := ground_height(p)
	var street := maxf(SEA_Y-2.4,relief)
	var base := minf(minf(street - 5.0, SEA_Y - 3.0), relief - 1.2)
	var top := street+floors*3.1
	var tint: Color = [LIMESTONE,IVORY,ROSE,Color("#c5bfad")][variant%4]
	var rot := Basis(Vector3.UP,yaw)
	_block(_at(p,street-0.14),Vector3(span.x+3.7,1.0,span.y+3.0),CONCRETE,yaw)
	if variant%4==0:
		var top_corner := _shift(p,Vector2(span.x*0.33,-span.y*0.35),yaw)
		_put("Colonnes",_at(top_corner,(top+base)*0.5+1.45),Vector3(5.7,top+3.2-base,5.7),tint)
		_put("Colonnes",_at(top_corner,top+4.1),Vector3(5.1,1.9,5.1),JADE)
		for level in range(1,floors+1):
			_put("Colonnes",_at(top_corner,street+3.1*level-0.1),Vector3(6.0,0.39,6.0),IVORY)
	elif variant%4==1:
		for fin in [-1.0,0.0,1.0]:
			var pt := _shift(p,Vector2(fin*span.x*0.28,-span.y*0.5),yaw)
			_block(_at(pt,street+floors*1.55+0.4),Vector3(0.72,floors*3.1+1.2,1.12),LIMESTONE,yaw)
	if variant%3!=0:
		var court := _shift(p,Vector2(-span.x*0.54,span.y*0.42),yaw)
		_palm(_at(court,street+0.28),5.9+variant%3,variant*1.7)
	_put("Facades",_at(p,(top+base)*0.5),Vector3(span.x,top-base,span.y),tint,rot)
	for storey in range(1,floors+1,2):
		var z_offset := span.y*0.49
		var balcony := _shift(p,Vector2(0,z_offset),yaw)
		_block(_at(balcony,street+3.1*storey-0.3),Vector3(span.x+0.8,0.38,2.4),IVORY,yaw)
	_block(_at(p,top+0.17),Vector3(span.x+1.0,0.44,span.y+1.0),tint.lightened(0.08),yaw)
	if variant%3==0:
		var crest := _shift(p,Vector2(-0.12*span.x,0),yaw)
		_put("Facades",_at(crest,top+1.55),Vector3(span.x*0.62,3.1,span.y*0.62),tint,rot)
		_block(_at(crest,top+3.3),Vector3(span.x*0.66,0.45,span.y*0.67),IVORY,yaw)
	elif variant%3==1:
		_put("Toits",_at(p,top+1.1),Vector3(span.x+0.8,2.2,span.y+0.8),COPPER,rot)
	else:
		_block(_at(p,top+0.43),Vector3(span.x*0.58,0.29,span.y*0.36),JADE,yaw)

func _paving_at(p: Vector2) -> float:
	# Piecewise interpolation on the actual ground triangles keeps paving
	# on the rendered slope, even where the lighthouse access bends.
	var cell := (p-GRID_ORIGIN)/GRID_STEP
	var at := GRID_ORIGIN+cell.floor()*GRID_STEP
	var t := cell-cell.floor()
	var y00 := ground_height(at)
	var y10 := ground_height(at+Vector2(GRID_STEP,0))
	var y01 := ground_height(at+Vector2(0,GRID_STEP))
	if t.x+t.y <= 1.0:
		return y00*(1.0-t.x-t.y)+y10*t.x+y01*t.y
	var y11 := ground_height(at+Vector2(GRID_STEP,GRID_STEP))
	return y11*(t.x+t.y-1.0)+y10*(1.0-t.y)+y01*(1.0-t.x)

func _strip(a: Vector2, b: Vector2, side: Vector2, left: float, right: float, colour: Color, offset: float) -> void:
	var edges := [a+side*left,a+side*right,b+side*left,b+side*right]
	for idx in [0,2,1,1,2,3]:
		var p: Vector2 = edges[idx]
		_street_vertices.append(_at(p,_paving_at(p)+offset))
		_street_colours.append(colour.srgb_to_linear())

func _street(a: Vector2, b: Vector2, width: float) -> void:
	var delta := b-a
	var count := ceili(delta.length()/3.6)
	var side := delta.normalized().orthogonal()
	street_length+=delta.length()
	walks.append([a,b])
	for i in ceili(delta.length()/6.0)+1:
		var mark := a.move_toward(b,i*6.0)
		_occupied.append(Vector3(mark.x,mark.y,width*0.5+2.4))
	for i in count:
		var start := a.lerp(b,float(i)/count)
		var end := a.lerp(b,float(i+1)/count)
		var edge := width*0.5
		_strip(start,end,side,-edge,edge,Color("#6b7477"),0.24)
		_strip(start,end,side,-edge-0.87,-edge,Color("#cebea0"),0.28)
		_strip(start,end,side,edge,edge+0.87,Color("#cebea0"),0.28)
		if width>=4 and i%2==1:
			_strip(start.lerp(end,0.14),start.lerp(end,0.73),side,-0.10,0.10,IVORY,0.31)

func _flush_streets() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _street_vertices
	var normals := PackedVector3Array()
	normals.resize(_street_vertices.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _street_colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=0.47
	var pavement := MeshInstance3D.new()
	pavement.mesh=mesh
	pavement.material_override=material
	pavement.name="RuesInondees"
	pavement.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	pavement.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pavement)
	_street_vertices.clear()
	_street_colours.clear()

func _escarpment() -> void:
	for i in range(94):
		var p := Vector2(-209.0+fposmod(i*43.715,249.0),-145.0+fposmod(i*26.38,56.0))
		var y := ground_height(p)
		if y<SEA_Y+14.0 or p.distance_to(LIGHTHOUSE)<13.0:
			continue
		var width := 3.5+fposmod(i*3.17,6.1)
		var size := Vector3(width*1.8,width*(0.83+fposmod(i*0.21,0.53)),width*1.1)
		var skew := Basis.from_euler(Vector3(0.20+0.12*sin(i),0.21+0.31*cos(i*0.7),0.18))
		_put("Basalte",_at(p,y-1.25),size,Color("#929487").lerp(Color("#677078"),fposmod(i*0.39,1.0)),skew)

func _build_marina() -> void:
	# Piles, surviving fingers and silty hulls describe a single protected basin.
	var y := SEA_Y+1.2
	_track_tide(_at(MARINA,y))
	_block(_at(MARINA+Vector2(-4,-12),y),Vector3(67,1.6,4),TIMBER)
	for i in range(5):
		var dock := MARINA+Vector2(-31+i*13.5,-3)
		# The central finger breaks loose and settles on the basin floor.
		var loss := 12.0 if i == 2 else 0.0
		_track_tide(_at(dock,y), Basis.IDENTITY, false, Vector3.UP * loss)
		_block(_at(dock,y-0.38-loss),Vector3(2.5,0.85,17.2),TIMBER)
		_track_tide(Vector3.INF)
		for side in [-1.0,1.0]:
			var at := _at(dock+Vector2(0,side*8),y)
			_beam(at-Vector3.UP*16,at+Vector3.UP*1.7,0.25,INK)
		if i==2:
			continue
		var boat := dock+Vector2(5,1.7-i*0.6)
		var yaw := 0.09*i + (0.48 if i==3 else 0.0)
		var heel := Basis(Vector3.UP,yaw) * Basis(Vector3.BACK,0.10 if i!=3 else -0.27)
		var keel := _at(boat,SEA_Y+0.23)
		_track_tide(keel, Basis(Vector3.UP,0.09*i) * heel.inverse())
		_put("Coques",keel,Vector3(5.4,2.7,13),IVORY,heel)
		var cabin := keel + heel*Vector3(0,1.2,1.3)
		_put("Maconnerie",cabin,Vector3(3.4,1.25,4.6),INK,heel)
		_put("Maconnerie",cabin+heel*Vector3.UP*0.67,Vector3(3.8,0.28,5.1),IVORY,heel)
		if i%2==0:
			_beam(keel+Vector3.UP,keel+heel*Vector3(0,14,0),0.13,LIMESTONE)
	_track_tide(Vector3.INF)
	# A seaward breakwater with a breach sagging beneath the waves.
	var ends := [Vector2(-131,48),Vector2(-132,66),Vector2(-123,82),Vector2(-105,89),Vector2(-89,93)]
	for i in range(ends.size()-1):
		var start: Vector2 = ends[i]
		var end: Vector2 = ends[i+1]
		for j in range(4):
			var p := start.lerp(end,(j+0.5)/4)
			var size := 3.6 + sin(i+j)*0.9
			for row in range(2):
				var side := (end-start).normalized().orthogonal()*(row-0.5)*3.4
				if i == 2:
					_track_tide(_at(p,SEA_Y), Basis.IDENTITY, true, Vector3.UP * 1.6)
				_put("Rochers",_at(p+side,SEA_Y-0.3+(0.6 if i!=2 else -1.0)),Vector3(size*1.7,size,size*1.31),CONCRETE,Basis(Vector3.UP,i*0.9+j))
				_track_tide(Vector3.INF)
	# Terminal roof, support pilings and an elevated footbridge stranded over the gap.
	var hall := Vector2(-103,38)
	_block(_at(hall,SEA_Y+4.1),Vector3(19,6.2,8.0),LIMESTONE)
	_put("Toits",_at(hall,SEA_Y+8.0),Vector3(24,2.9,13),JADE)
	_put("Maconnerie",Vector3(24,SEA_Y+7.8,46),Vector3(26,1.2,5.0),LIMESTONE,Basis(Vector3.BACK,0.04))
	_track_tide(Vector3(45,SEA_Y+4.7,46), Basis(Vector3.BACK,0.31), true, Vector3.UP * 3.1)
	_put("Maconnerie",Vector3(45,SEA_Y+4.7,46),Vector3(15,1.3,5),CONCRETE,Basis(Vector3.BACK,-0.31))
	_track_tide(Vector3.INF)
	for x in [12.0,30.0,51.0]:
		_block(Vector3(x,SEA_Y+0.3,46),Vector3(1.7,13.6,3.4),CONCRETE)

func _build_ferry_landing() -> void:
	# The high quay joins the last dry slab of the promenade at z=44.
	# Its damaged boarding ramp reaches a pontoon whose deck is under water.
	var quay := Vector3(FERRY_LIGHT.x, SEA_Y + 1.55, 68.0)
	_block(quay, Vector3(9.2, 1.2, 48.0), CONCRETE)
	for side: float in [-1.0, 1.0]:
		var x := quay.x + side * 4.25
		_block(Vector3(x, quay.y + 0.63, quay.z), Vector3(0.38, 0.09, 47.7), IVORY)
		for z: float in [46.0, 60.0, 74.0, 90.0]:
			_beam(Vector3(x, SEA_Y - 15.0, z), Vector3(x, SEA_Y + 2.75, z), 0.47, INK)

	# A butterfly canopy on one row of branching columns shelters the benches.
	for side: float in [-1.0, 1.0]:
		_put("Maconnerie", Vector3(quay.x + side * 2.45, SEA_Y + 7.45, 72.0),
			Vector3(5.05, 0.46, 16.5), JADE, Basis(Vector3.BACK, side * 0.20))
		_block(Vector3(quay.x + side * 4.9, SEA_Y + 7.95, 72.0), Vector3(0.22, 0.58, 16.5), IVORY)
		_block(Vector3(quay.x + side * 2.4, SEA_Y + 2.8, 72.0), Vector3(0.9, 0.75, 6.5), TIMBER)
	for z: float in [66.0, 72.0, 78.0]:
		var joint := Vector3(quay.x, SEA_Y + 5.1, z)
		_beam(Vector3(quay.x, SEA_Y + 2.15, z), joint, 0.29, IVORY)
		for side: float in [-1.0, 1.0]:
			_beam(joint, Vector3(quay.x + side * 3.6, SEA_Y + 7.4, z), 0.17, IVORY)

	var ramp_pitch := 0.24
	var ramp_axes := Basis(Vector3.RIGHT, ramp_pitch)
	var hinge := Vector3(quay.x, SEA_Y + 2.0, 92.0)
	var ramp_end := hinge + ramp_axes * Vector3(0.0, 0.0, 12.0)
	var low_pitch := asin((2.0 - ORDINARY_TIDE_OFFSET - 0.72) / 12.0)
	var low_end := hinge + Basis(Vector3.RIGHT, low_pitch) * Vector3(0, 0, 12)
	_track_tide(hinge, Basis(Vector3.RIGHT, low_pitch - ramp_pitch), true)
	_put("Maconnerie", (hinge + ramp_end) * 0.5, Vector3(4.4, 0.34, 12.0), TIMBER, ramp_axes)
	for side: float in [-1.0, 1.0]:
		var rail := Vector3(side * 2.15, 1.02, 0.0)
		_beam(hinge + rail, ramp_end + rail, 0.11, IVORY)
		for t: float in [0.0, 0.5, 1.0]:
			var foot := hinge.lerp(ramp_end, t) + Vector3.RIGHT * rail.x
			_beam(foot, foot + Vector3.UP * rail.y, 0.11, IVORY)
	_track_tide(ramp_end, Basis.IDENTITY, false, low_end - ramp_end - Vector3.UP * ORDINARY_TIDE_OFFSET)
	_block(ramp_end + Vector3(0, -0.43, 2.8), Vector3(11.5, 0.8, 6.4), CONCRETE)

	_track_tide(Vector3.INF)

	# The fixed amber berth light is the precise optical target from Aube.
	_beam(Vector3(FERRY_LIGHT.x, SEA_Y + 2.15, FERRY_LIGHT.z), FERRY_LIGHT, 0.29, INK)
	_put("Maconnerie", FERRY_LIGHT - Vector3.UP * 1.8, Vector3(3.6, 1.45, 0.56), IVORY)
	_put("Balises", FERRY_LIGHT, Vector3(1.5, 1.3, 1.5), Color("#ffda90"))

	# A stranded passenger catamaran lists towards its quay. Its twin bows,
	# long saloon and wheelhouse distinguish it from the nearby sailing boats.
	var keel := Vector3(quay.x + 10.3, SEA_Y + 0.35, 89.0)
	var heel := Basis(Vector3.UP, -0.07) * Basis(Vector3.BACK, 0.09)
	_track_tide(keel,Basis(Vector3.UP,-0.07)*heel.inverse())
	for side: float in [-1.0, 1.0]:
		_put("Coques", keel + heel * Vector3(side * 2.75, 0, 0), Vector3(2.9, 3.0, 20.8), IVORY, heel)
	_put("Maconnerie", keel + heel * Vector3.UP * 1.15, Vector3(7.9, 0.77, 16.8), COPPER, heel)
	_put("Maconnerie", keel + heel * Vector3(0, 2.49, 0.2), Vector3(6.65, 1.92, 13.8), INK, heel)
	_put("Maconnerie", keel + heel * Vector3(0, 3.55, 0.2), Vector3(7.5, 0.32, 14.65), IVORY, heel)
	for z: float in [-5.8, -2.4, 1.0, 4.4]:
		for side: float in [-1.0, 1.0]:
			_put("Maconnerie", keel + heel * Vector3(side * 3.34, 2.47, z), Vector3(0.21, 1.9, 0.27), IVORY, heel)
	_put("Maconnerie", keel + heel * Vector3(0, 4.17, -3.8), Vector3(4.4, 1.13, 4.2), JADE, heel)
	_put("Maconnerie", keel + heel * Vector3(0, 4.83, -3.8), Vector3(4.85, 0.24, 4.7), IVORY, heel)
	_track_tide(Vector3.INF)

func _is_free(p: Vector2, margin := 0.0) -> bool:
	for plot in _occupied:
		if p.distance_squared_to(Vector2(plot.x,plot.y)) < pow(plot.z+margin,2.0):
			return false
	return true

func _path(points: Array, width: float) -> void:
	for i in points.size()-1:
		_street(points[i],points[i+1],width)

func _link_districts() -> void:
	# One continuous walk: west cape, promenade, south shore, palace, east hill,
	# north quarter, then up to the lighthouse and the semaphore.
	_path([Vector2(-156,16),Vector2(-168,30),Vector2(-188,38),CHAPEL+Vector2(9,1)],3.6)
	_path([Vector2(-126,-56),Vector2(-140,-39)],5.0)
	_path([Vector2(164,-36),Vector2(161,-58)],5.0)
	_path([Vector2(85,104),Vector2(82,88),Vector2(119,89)],4.2)
	_path([LIGHTHOUSE+Vector2(4,4),LIGHTHOUSE+Vector2(5,-6),Vector2(-146,-97),Vector2(-130,-103),SEMAPHORE+Vector2(-7,3)],2.2)
	_path([SEMAPHORE+Vector2(7,2),RIDGE_SUMMIT,Vector2(-84,-97),Vector2(-66,-92)],2.2)
	_path([Vector2(23,-70),Vector2(23,-49)],5.0)
	_path([Vector2(23,29),Vector2(14,35)],5.0)
	_path([Vector2(168,26),KIOSK+Vector2(-2,-6)],2.2)
	# A footbridge steps from the ferry quay to the south shore, beside the pontoon.
	var quay := Vector2(-33.0,87)
	var shore := Vector2(-41.5,107)
	var bearing := -(shore-quay).angle()
	walks.append([quay,shore])
	walks.append([Vector2(FERRY_LIGHT.x,40),Vector2(FERRY_LIGHT.x,92)])
	_block(_at((quay+shore)*0.5,SEA_Y+1.9),Vector3(quay.distance_to(shore),0.5,2.4),TIMBER,bearing)
	for side: float in [-1.1,1.1]:
		var rail := (shore-quay).normalized().orthogonal()*side
		_beam(_at(quay+rail,SEA_Y+3.0),_at(shore+rail,SEA_Y+3.0),0.12,IVORY)
	for i in 4:
		var pile := quay.lerp(shore,(i+0.5)/4.0)
		_beam(_at(pile,SEA_Y-14.0),_at(pile,SEA_Y+1.8),0.45,INK)
	# The causeway to the palace has lost its middle span since the wave.
	var start := Vector2(47,111)
	var end := Vector2(85,104)
	walks.append([start,end])
	var yaw := -(end-start).angle()
	for i in 5:
		var p := start.lerp(end,(i+0.5)/5.0)
		var tilt := Basis.IDENTITY
		var level := SEA_Y+1.9
		if i == 2:
			tilt = Basis(Vector3.RIGHT,0.19)
			level -= 3.4
			_track_tide(_at(p,level),Basis(Vector3.UP,yaw)*tilt.inverse()*Basis(Vector3.UP,-yaw),true,Vector3.UP*3.4)
		var turn := Basis(Vector3.UP,yaw)*tilt
		_put("Maconnerie",_at(p,level),Vector3(7.7,0.9,5.4),LIMESTONE,turn)
		for side: float in [-1.0,1.0]:
			_put("Maconnerie",_at(p,level)+turn*Vector3(0,0.85,side*2.5),Vector3(7.7,0.8,0.3),IVORY,turn)
		_track_tide(Vector3.INF)
	for i in 6:
		_block(_at(start.lerp(end,i/5.0),SEA_Y-5.0),Vector3(1.8,13.0,4.6),CONCRETE,yaw)

func _build_esplanade() -> void:
	# A planted axis joins both lobbies. After the flood only its palms show.
	var center := (Dimensions.AUBE_GROUND.end.x+Dimensions.HESPERIE_GROUND.position.x)*0.5
	walks.append([Vector2(center,-47),Vector2(center,28.2)])
	for i in 16:
		var z := -47.0+i*4.7
		_strip(Vector2(center,z),Vector2(center,z+4.7),Vector2.RIGHT,-9.0,9.0,LIMESTONE if i%2 else IVORY,0.22)
		_strip(Vector2(center,z),Vector2(center,z+4.7),Vector2.RIGHT,-1.3,1.3,JADE,0.27)
	for i in 8:
		for side: float in [-1.0,1.0]:
			var p := Vector2(center+side*6.3,-43.0+i*9.4)
			_block(_at(p,ground_height(p)+0.35),Vector3(2.4,0.8,2.4),CONCRETE)
			_palm(_at(p,ground_height(p)+0.5),7.6+0.5*sin(i*2.0+side),i*1.3+side)
	var basin := _at(Vector2(center,-10),ground_height(Vector2(center,-10)))
	_put("Colonnes",basin+Vector3.UP*0.5,Vector3(8.6,1.0,8.6),IVORY)
	_put("Colonnes",basin+Vector3.UP*0.95,Vector3(7.8,0.2,7.8),JADE)
	_put("Colonnes",basin+Vector3.UP*2.4,Vector3(1.0,3.6,1.0),LIMESTONE)
	_put("Coupoles",basin+Vector3.UP*4.6,Vector3(2.2,2.2,2.2),COPPER)

func _build_west_cape() -> void:
	# The sailors' chapel closes the dry west cape, above contour-built gardens.
	var floor_y := ground_height(CHAPEL)
	var base := _at(CHAPEL,floor_y)
	_occupied.append(Vector3(CHAPEL.x,CHAPEL.y,13.0))
	_block(base-Vector3.UP*1.2,Vector3(19,3.2,13),LIMESTONE)
	_block(base+Vector3.UP*3.2,Vector3(12,6.0,7.4),IVORY)
	_put("Toits",base+Vector3.UP*7.8,Vector3(8.4,3.4,12.8),COPPER,Basis(Vector3.UP,PI*0.5))
	_block(base+Vector3(-6.6,6.6,0),Vector3(3.8,12.8,3.8),IVORY)
	_put("Clochers",base+Vector3(-6.6,15.2,0),Vector3(5.2,4.8,5.2),JADE)
	_put("Balises",base+Vector3(-6.6,11.2,0),Vector3(4.2,1.1,1.1),Color("#ffda90"))
	for row in 6:
		var z := 20.0+row*7.5
		if absf(z-CHAPEL.y)<4.0:
			z += 5.0
		for step in 11:
			var p := Vector2(-202.0+step*5.6,z+2.2*sin(step*0.55+row))
			var ground := ground_height(p)
			if ground<SEA_Y-1.5 or not _is_free(p,1.5):
				continue
			var heading := atan2(-1.21*cos(step*0.55+row),5.6)
			_block(_at(p,ground+0.25),Vector3(5.9,1.3,0.7),LIMESTONE,heading)
			for vine in 3:
				var foot := p+Vector2((vine-1)*1.8,2.0)
				_put("Feuillages",_at(foot,ground_height(foot)+0.7),Vector3(1.5,1.5,1.5),FOLIAGE.lightened(0.07*vine))
			vegetation_count += 1

func _build_heights() -> void:
	# Two silhouettes answer the lighthouse: a semaphore on the ridge, a kiosk east.
	var base := _at(SEMAPHORE,ground_height(SEMAPHORE))
	_occupied.append(Vector3(SEMAPHORE.x,SEMAPHORE.y,11.0))
	_block(base+Vector3.UP*0.2,Vector3(11,5.0,9),CONCRETE,0.2)
	_block(base+Vector3.UP*5.2,Vector3(7.2,5.4,6.0),IVORY,0.2)
	_block(base+Vector3.UP*8.2,Vector3(8.6,0.6,7.4),COPPER,0.2)
	_beam(base+Vector3.UP*8.0,base+Vector3.UP*23.0,0.24,INK)
	for arm in 3:
		var height := 13.0+arm*3.6
		var reach := Vector3(3.8-arm*0.7,0.9*(arm-1),0.6)
		_beam(base+Vector3.UP*height-reach,base+Vector3.UP*height+reach,0.17,Color("#a94e39") if arm%2==0 else IVORY)
	_put("Balises",base+Vector3.UP*23.2,Vector3(0.9,0.9,0.9),Color("#ffda90"))
	var terrace := _at(KIOSK,ground_height(KIOSK))
	_occupied.append(Vector3(KIOSK.x,KIOSK.y,8.0))
	_put("Colonnes",terrace-Vector3.UP*0.6,Vector3(11,2.8,11),LIMESTONE)
	for i in 8:
		var angle := i*TAU/8.0
		_put("Colonnes",terrace+Vector3(cos(angle)*3.9,3.1,sin(angle)*3.9),Vector3(0.5,4.8,0.5),IVORY)
	_put("Colonnes",terrace+Vector3.UP*5.6,Vector3(9.4,0.6,9.4),IVORY)
	_put("Coupoles",terrace+Vector3.UP*5.8,Vector3(8.6,5.4,8.6),JADE)

func _build_beaches() -> void:
	# Holiday traces on the south sand, all below the later waterline.
	for i in 26:
		var p := Vector2(-88.0+i*4.7,134.0+3.0*sin(i*1.7))
		var ground := ground_height(p)
		if ground<SEA_Y-7.0 or not _is_free(p):
			continue
		_beam(_at(p,ground),_at(p,ground+2.5),0.10,IVORY)
		_put("Clochers",_at(p,ground+2.7),Vector3(3.4,0.9,3.4),[Color("#c75b43"),IVORY,JADE][i%3])
		_block(_at(p+Vector2(1.7,1.0),ground+0.3),Vector3(0.8,0.3,2.0),TIMBER)
	for i in 9:
		var p := Vector2(-86.0+i*4.4,122.0)
		var ground := ground_height(p)
		if not _is_free(p):
			continue
		_block(_at(p,ground+1.3),Vector3(2.8,3.0,3.0),[ROSE,IVORY,JADE][i%3])
		_put("Toits",_at(p,ground+3.4),Vector3(3.2,1.3,3.4),COPPER)

func _plant_groves() -> void:
	# Woods thicken away from the streets and leave the cape gardens open.
	for row in 40:
		for column in 58:
			var jitter := Vector2(sin(row*12.9+column*78.2),cos(row*39.3+column*11.7))*2.6
			var p := Vector2(-228.0+column*7.6,-150.0+row*7.6)+jitter
			var density := 0.5+0.28*sin(p.x*0.047+p.y*0.021)+0.28*cos(p.y*0.061-p.x*0.018)
			var ground := ground_height(p)
			if density<0.60 or ground<SEA_Y-1.0 or ground>SEA_Y+62.0 or not _is_free(p,1.5) or p.distance_to(LIGHTHOUSE)<17.0 or p.distance_to(PALACE)<44.0:
				continue
			if p.distance_to(RIDGE_SUMMIT)<9.0 or _distance_to_pad(p,Dimensions.AUBE_GROUND)<9.0 or _distance_to_pad(p,Dimensions.HESPERIE_GROUND)<9.0:
				continue
			var gradient := absf(ground_height(p+Vector2(2,0))-ground)+absf(ground_height(p+Vector2(0,2))-ground)
			if gradient>3.4:
				continue
			var height := 3.4+2.6*absf(sin(row*3.7+column*1.9))
			var base := _at(p,ground)
			_beam(base-Vector3.UP,base+Vector3.UP*height,0.30,TIMBER)
			var tint := FOLIAGE.lightened(0.08).darkened(0.05*((row+column)%4))
			_put("Feuillages",base+Vector3.UP*(height+0.4),Vector3(height*1.25,height*0.72,height*1.2),tint,Basis(Vector3.UP,row+column*0.7))
			if (row+column)%3==0:
				_put("Feuillages",base+Vector3(height*0.42,height*0.78,height*0.25),Vector3(height*0.8,height*0.5,height*0.8),tint.lightened(0.05))
			vegetation_count += 1

func _line_shore() -> void:
	# Cliffs guard the steep north and west; the south keeps open sand.
	for i in 190:
		var angle := i*TAU/190.0
		var ray := Vector2(cos(angle),sin(angle))
		var distance := 250.0
		while distance>90.0 and ground_height(Vector2(-13,-13)+ray*distance)<SEA_Y-9.5:
			distance -= 3.0
		var p := Vector2(-13,-13)+ray*distance
		var rise := ground_height(p-ray*14.0)-ground_height(p)
		# Long gaps between headlands keep the ring from reading as a fence.
		if sin(angle*11.0)+0.6*sin(angle*23.0+1.0)<-0.15 or rise<5.0 or p.y>60.0 and p.x<60.0 or p.distance_to(PALACE)<46.0 or not _is_free(p,2.0):
			continue
		for k in 2:
			var at := p-ray*(k*7.0-3.0*sin(i*4.1))+ray.orthogonal()*3.4*sin(i*2.7+k)
			var size := 2.6+5.2*pow(sin(i*1.31+k*2.0),2.0)
			_put("Basalte",_at(at,ground_height(at)+size*0.18),Vector3(size*1.5,size*(1.1+rise*0.05),size*1.2),
				Color("#7f8580").lerp(Color("#5c666b"),absf(sin(i*0.77))),Basis.from_euler(Vector3(0.13*sin(i),i*0.9,0.15*cos(i*1.7))))

func _build_lighthouse() -> void:
	var base_y := ground_height(LIGHTHOUSE)
	var base := _at(LIGHTHOUSE,base_y)
	_put("Colonnes",base-Vector3.UP*1.5,Vector3(16,7.0,16),CONCRETE)
	for i in range(5):
		var diameter := 8.0-i*0.51
		_put("Colonnes",base+Vector3.UP*(4.0+i*4.3),Vector3(diameter,4.4,diameter),
			IVORY if i%2==0 else Color("#a94e39"))
	_put("Colonnes",base+Vector3.UP*24,Vector3(9.0,1.4,9.0),INK)
	_put("Balises",base+Vector3.UP*26.1,Vector3(5.6,3.1,5.6),Color("#ffda90"))
	for j in range(8):
		var a := TAU*float(j)/8.0
		var pole := base+Vector3(cos(a)*2.8,26.1,sin(a)*2.8)
		_block(pole,Vector3(0.26,3.2,0.26),INK)
	_put("Clochers",base+Vector3.UP*28.4,Vector3(7.4,2.5,7.4),COPPER)
	var lodge := base+Vector3(-9,1.2,5.0)
	_block(lodge,Vector3(9.2,4.5,7.2),IVORY,0.30)
	_put("Toits",lodge+Vector3.UP*3.0,Vector3(10.2,2.3,8.5),COPPER,Basis(Vector3.UP,0.30))

func _build_palace() -> void:
	var base_y := SEA_Y + 0.7
	var origin := _at(PALACE,base_y)
	_block(origin - Vector3.UP * 7.4, Vector3(68, 12.0, 33), CONCRETE)
	for side in [-1,1]:
		var wing := origin+Vector3(side*20,5,0)
		_put("Facades",wing,Vector3(24,14,22),IVORY)
		_block(wing+Vector3.UP*7.0,Vector3(24.8,0.8,22.8),LIMESTONE)
		_put("Toits",wing+Vector3.UP*8.8,Vector3(24,3.0,22),JADE)
	_put("Facades",origin+Vector3.UP*7,Vector3(22,18,29),LIMESTONE)
	var apse := origin+Vector3(0,17,0)
	_put("Colonnes",apse,Vector3(18,5.2,18),IVORY)
	_put("Coupoles",apse+Vector3.UP*2.5,Vector3(19,13.5,19),JADE)
	_put("Colonnes",apse+Vector3.UP*9.0,Vector3(2.6,2.0,2.6),LIMESTONE)
	_put("Clochers",apse+Vector3.UP*11.0,Vector3(3.8,2.1,3.8),COPPER)
	for col in range(6):
		for front in [-16.0,15.7]:
			_put("Colonnes",origin+Vector3(-9+col*3.6,4.3,front),Vector3(1.0,8.2,1.0),IVORY)
	# Balcony over the sea, then the balustrade of the terrace.
	_block(origin+Vector3(0,8.6,15.6),Vector3(21,0.7,2.6),LIMESTONE)
	for side in [-1,1]:
		_block(origin+Vector3(side*22.0,-0.55,16.2),Vector3(23.4,1.7,0.35),IVORY)
	_put("Toits",origin+Vector3(0,9.2,-16),Vector3(23,2.7,7.8),IVORY)
	for i in range(5):
		_block(origin+Vector3(0,0.7-i*0.44,-17.0-i*1.45),Vector3(23,1.05,2.0),LIMESTONE)
	for i in range(8):
		var p := Vector2(PALACE.x + 26*(1 if i%2==0 else -1),PALACE.y-16-i/2*6)
		var ground := ground_height(p)
		if ground > SEA_Y-2.0:
			_palm(_at(p,ground),6.7+sin(i)*0.6,float(i))

func _palm(base: Vector3, height: float, phase: float) -> void:
	var bend := Vector3(cos(phase),0,sin(phase))*1.2
	var elbow := base+Vector3.UP*height*0.54+bend*0.2
	var crown := base+Vector3.UP*height+bend
	_beam(base,elbow,0.28,TIMBER)
	_beam(elbow,crown,0.20,TIMBER)
	for i in range(7):
		var angle := phase+i*TAU/7.0
		_put("Palmes",crown,Vector3(1.15,1.8,3.4 + 0.18*(i%3)),FOLIAGE.lightened(0.055*(i%3)),Basis(Vector3.UP,angle))
	vegetation_count += 1

func _plant_headland() -> void:
	# Salt-resistant scrub and pine crowns gather on the inhabited lee slope.
	for i in range(80):
		var x := -212.0 + fposmod(float(i)*77.54,286.0)
		var z := -151.0 + fposmod(float(i)*35.72,91.0)
		var p := Vector2(x,z)
		var ground := ground_height(p)
		if ground < SEA_Y+9.0 or ground > SEA_Y+55.0 or p.distance_to(LIGHTHOUSE)<15:
			continue
		var width := 3.2+fmod(i*0.89,4.0)
		var base := _at(p,ground)
		_beam(base-Vector3.UP,base+Vector3.UP*width,0.36,TIMBER)
		_put("Feuillages",base+Vector3.UP*width,Vector3(width*1.4,width*0.85,width*1.5),FOLIAGE.darkened(0.12+(i%4)*0.035),Basis(Vector3.UP,float(i)))
		vegetation_count+=1

func _leaf() -> ArrayMesh:
	# A frond bends under its weight and carries separate leaflets on both sides.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var t := i/8.0
		var a := _frond_spine(t)
		var b := _frond_spine(t+0.10)
		var reach := 0.10+0.42*sin(PI*(0.12+t*0.80))
		for side: float in [-1.0,1.0]:
			var tip := _frond_spine(t+0.21)+Vector3(side*reach,-0.11,0)
			for v: Vector3 in ([a,tip,b] if side<0.0 else [a,b,tip]):
				st.set_color(Color(1.05,1.18,0.80)*(0.95+0.55*t))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _frond_spine(t: float) -> Vector3:
	return Vector3(0,0.42*sin(t*2.1)-0.62*t*t,-t)

func _crown() -> ArrayMesh:
	# Foliage grows in rounded masses, with shade kept in the folds and below.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 7
	var columns := 12
	for row in rows+1:
		for col in columns+1:
			var ring := row*PI/rows
			var angle := (col%columns)*TAU/columns
			var ray := Vector3(sin(ring)*cos(angle),cos(ring),sin(ring)*sin(angle))
			var lobe := 0.0
			for k in 13:
				var level := 1.0-2.0*(k+0.5)/13.0
				var bud := Vector3(sqrt(1.0-level*level)*cos(k*2.4),level,sqrt(1.0-level*level)*sin(k*2.4))
				lobe = maxf(lobe,exp((ray.dot(bud)-1.0)*9.0)*(0.82+0.18*sin(k*4.7)))
			var point := ray*(0.33+0.20*lobe)
			point.y = maxf(point.y,-0.27+0.05*sin(angle*3.0))
			st.set_color(Color(1.02,1.18,0.74)*((0.34+0.80*lobe)*lerpf(0.55,1.12,smoothstep(-0.30,0.42,point.y))))
			st.set_normal((ray+point.normalized()*0.4+Vector3.UP*0.15).normalized())
			st.add_vertex(point)
	for row in rows:
		for col in columns:
			var a := row*(columns+1)+col
			for i: int in [a,a+columns+1,a+1,a+1,a+columns+1,a+columns+2]:
				st.add_index(i)
	return st.commit()

func _hull() -> ArrayMesh:
	# Slender bow, hard chines and a stern transom form a boat at oblique angles.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := [Vector3(-0.5,0.34,0.49),Vector3(-0.47,0.40,-0.15),Vector3(0,0.5,-0.5),
		Vector3(0.47,0.4,-0.15),Vector3(0.5,0.34,0.49)]
	for i in lines.size():
		var start: Vector3 = lines[i]
		var end: Vector3 = lines[(i+1)%lines.size()]
		var a := Vector3(start.x*0.62,-0.45,start.z*0.8)
		var b := Vector3(end.x*0.62,-0.45,end.z*0.8)
		for v: Vector3 in [start,end,a,a,end,b,Vector3(0,0.36,0),end,start]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _flush() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var pillar := CylinderMesh.new()
	pillar.top_radius=0.5
	pillar.bottom_radius=0.5
	pillar.height=1.0
	pillar.radial_segments=12
	pillar.rings=0
	var cone := CylinderMesh.new()
	cone.top_radius=0
	cone.bottom_radius=0.5
	cone.height=1.0
	cone.radial_segments=12
	cone.rings=0
	var globe := SphereMesh.new()
	globe.radius=0.5
	globe.height=1.0
	globe.radial_segments=32
	globe.rings=12
	var rock := SphereMesh.new()
	rock.radius=0.5
	rock.height=1.0
	rock.radial_segments=7
	rock.rings=3
	var roof := PrismMesh.new()
	roof.size = Vector3.ONE
	var basalt := CylinderMesh.new()
	basalt.top_radius=0.43
	basalt.bottom_radius=0.55
	basalt.height=1.0
	basalt.radial_segments=5
	basalt.rings=0
	var meshes := {"Basalte":basalt,"Maconnerie":box,"Facades":box,"Colonnes":pillar,"Clochers":cone,
		"Coupoles":globe,"Rochers":rock,"Feuillages":_crown(),"Toits":roof,"Palmes":_leaf(),"Coques":_hull(),"Balises":pillar}
	var masonry := StandardMaterial3D.new()
	masonry.vertex_color_use_as_albedo=true
	masonry.roughness=0.78
	masonry.cull_mode=BaseMaterial3D.CULL_DISABLED
	var beacon := StandardMaterial3D.new()
	beacon.vertex_color_use_as_albedo=true
	beacon.emission_enabled=true
	beacon.emission=Color("#f6ca77")
	beacon.emission_energy_multiplier=1.4
	_windows = ShaderMaterial.new()
	_windows.shader=RESORT_SHADER
	_windows.set_shader_parameter("sea_level_y", SEA_Y)
	_ashlar = _windows.duplicate()
	_ashlar.set_shader_parameter("cladding", 1)
	_tiles = _windows.duplicate()
	_tiles.set_shader_parameter("cladding", 2)
	for group: String in _transforms:
		var items: Array = _transforms[group]
		var tones: Array = _colours[group]
		var multi := MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.use_colors=true
		multi.mesh=meshes[group]
		multi.instance_count=items.size()
		for i in items.size():
			multi.set_instance_transform(i,items[i])
			multi.set_instance_color(i,(tones[i] as Color).srgb_to_linear())
		var holder := MultiMeshInstance3D.new()
		holder.name=group
		holder.multimesh=multi
		holder.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match group:
			"Facades": holder.material_override=_windows
			"Maconnerie", "Colonnes": holder.material_override=_ashlar
			"Toits": holder.material_override=_tiles
			"Balises": holder.material_override=beacon
			"Basalte", "Rochers": holder.material_override=_stone
			_: holder.material_override=masonry
		_landmarks.add_child(holder)
		for part: Dictionary in _tide_parts:
			if part.group == group:
				part["batch"] = multi
	_transforms.clear()
	_colours.clear()

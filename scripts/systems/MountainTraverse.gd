extends "res://scripts/systems/BaseMap.gd"

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const VIEWS := preload("res://assets/generated/backgrounds/traverse_faces.webp")
const Exposure := preload("res://scripts/systems/AlpineExposure.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const BRIDGE := preload("res://scripts/systems/SnowCrossing.gd")
const WEST_BED := [Vector2(0,738),Vector2(420,738),Vector2(920,750),Vector2(1360,812),Vector2(1730,869),Vector2(2140,923),Vector2(2420,956),Vector2(2800,934),Vector2(3130,924),Vector2(3330,891),Vector2(3510,891),Vector2(3880,849),Vector2(4350,795),Vector2(4790,751),Vector2(5240,718),Vector2(5660,699),Vector2(5880,699)]
const EAST_BED := [Vector2(0,700),Vector2(190,700),Vector2(565,733),
	# The lower cradle is a level stopping place, not part of the descent.
	Vector2(996,807),Vector2(1048,817),Vector2(1080,820),Vector2(1280,820),
	Vector2(1320,823),Vector2(1420,838),Vector2(1620,871),Vector2(2050,943),Vector2(2310,957),Vector2(2580,930),Vector2(2940,905),Vector2(3360,858),Vector2(3780,821),Vector2(4080,828),
	Vector2(4210,820),Vector2(4260,813),Vector2(4500,813),Vector2(4550,808),Vector2(4650,796),Vector2(5090,771),Vector2(5420,741),Vector2(5870,674),Vector2(6240,663)]
# Each strip can be passed underneath. Stone balconies end in a thin lip; timber spans bridge them.
const WEST_STRIPS := [
	["SnowCorbel",false,[Vector2(905,677),Vector2(1260,608),Vector2(1630,538),Vector2(1875,471)]],
	["PostWalk",true,[Vector2(1875,471),Vector2(2100,458),Vector2(2320,460)]],
	["BellSpan",true,[Vector2(2434,468),Vector2(2790,466),Vector2(3115,502)]],
	["WindTerrace",false,[Vector2(3115,502),Vector2(3640,533),Vector2(4190,554),Vector2(4590,598),Vector2(5050,656)]],
	["CatchBench",false,[Vector2(2160,646),Vector2(2480,661),Vector2(2780,745),Vector2(3135,842)]],
]
const EAST_STRIPS := [
	["HoistHead",true,[Vector2(1580,507),Vector2(1980,482),Vector2(2240,490)]],
	["Cornice",false,[Vector2(2240,490),Vector2(2630,467),Vector2(3020,416),Vector2(3355,424)]],
	["NorthBridge",true,[Vector2(3468,432),Vector2(3750,459),Vector2(4020,522)]],
	["IceTongue",false,[Vector2(4020,522),Vector2(4400,576),Vector2(4740,628),Vector2(5160,686)]],
	["MinerStair",false,[Vector2(2740,839),Vector2(3020,763),Vector2(3370,706),Vector2(3660,636),Vector2(3915,584)]]
]
@export var north := false
var bed: PackedVector2Array
var strips: Array
var sky: Sprite2D
var width: float
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
var _catch: Pennant

func _ready() -> void:
	bed=PackedVector2Array(EAST_BED if north else WEST_BED)
	strips=EAST_STRIPS if north else WEST_STRIPS
	width=bed[-1].x
	camera_limit_right=int(width)
	var floor_shape := bed.duplicate()
	floor_shape.append_array(PackedVector2Array([Vector2(width,1430),Vector2(0,1430)]))
	_mass("SnowBed",floor_shape)
	for x: float in [0.0,width-18]:
		_mass("EndButtress",PackedVector2Array([Vector2(x,-220),Vector2(x+18,-220),Vector2(x+18,1220),Vector2(x,1220)]))
	_build_sky()
	var shelves: Array[PackedVector2Array] = []
	for spec: Array in strips:
		_add_strip(spec)
		if not spec[1]: shelves.append(Exposure.cornice(PackedVector2Array(spec[2])))
	var bank := floor_shape if north else Exposure.past_frame(floor_shape, width)
	var ridge := Exposure.side_route("GlacierMaze" if north else "TestMap", bank, shelves)
	if not north:
		# The sheltered inn is the watershed between the frozen hollow and the timber col.
		preload("res://scripts/systems/SnowStrata.gd").divide_at(
				ridge.material, Patch.ICE, Patch.TRACK, Vector2(2820, 3820))
	add_child(ridge)
	_support_strips()
	_mark_catch()
	_place_bell()
	var scenery := Node2D.new()
	scenery.name="Cutaway"
	scenery.z_index=-2
	scenery.draw.connect(_draw_station.bind(scenery))
	add_child(scenery)
	if north:
		var hoist = preload("res://scenes/systems/CableCar.tscn").instantiate()
		hoist.name="Incline"
		hoist.position=Vector2(1180,surface_at(1180)+10)
		hoist.travel_offset=Vector2(1555,517)-hoist.position
		hoist.speed=154
		hoist.wait_time=2.2
		hoist.first_boarding_time=1.5
		hoist.pass_from_below=true
		hoist.await_rider=true
		hoist.wait_for_release=true
		add_child(hoist)
	_place_rest(4380 if north else 3420)
	_place_record()
	var defs: Array[Dictionary]=[]
	if north:
		_room(defs,"north_col","双尖峰北口","鞍口背面的双齿界碑",0,1570)
		_room(defs,"north_fan","冰碛扇","地下铸链厂的卸料轨",1570,3960)
		_room(defs,"north_foot","望星坡脚","雪峰方向的圆顶观象台",3960,width)
		_room(defs,"north_rail","悬斗冰檐","斜升斗与背阴冰唇",1500,3980,559)
		_middle_room(defs,"north_steps","矿工踏脊","沿冰碛斜切向高架的窄脊",559)
		_join(defs,"north_col","north_fan",Vector2(1570,surface_at(1570)-24),"right")
		_join(defs,"north_fan","north_foot",Vector2(3960,794),"right")
		_join(defs,"north_col","north_rail",Vector2(1180,surface_at(1180)-24),"up",Vector2(1600,479))
		_join(defs,"north_fan","north_steps",Vector2(2740,881),"up",Vector2(3040,731))
		_join(defs,"north_steps","north_rail",Vector2(3760,585),"up",Vector2(3860,461))
		_join(defs,"north_rail","north_foot",Vector2(3925,472),"right",Vector2(5155,659))
	else:
		_room(defs,"pack_yard","驮铃西场","山邮双齿路牌",0,1570)
		_room(defs,"pack_basin","石拱沉谷","桥腹的背风驿舍",1570,3920)
		_room(defs,"pack_col","枕木鞍口","通向北壁的一列旧枕木",3920,width)
		_room(defs,"pack_crown","驮铃高架","凌空石拱与断开的索栏",1570,4710,615)
		_middle_room(defs,"pack_shelf","接橇台","断口下的砾石缓台",615)
		_join(defs,"pack_yard","pack_basin",Vector2(1570,824),"right")
		_join(defs,"pack_basin","pack_col",Vector2(3920,816),"right")
		_join(defs,"pack_yard","pack_crown",Vector2(905,726),"up",Vector2(1620,518))
		_join(defs,"pack_basin","pack_shelf",Vector2(3140,896),"up",Vector2(2920,752))
		_join(defs,"pack_crown","pack_shelf",Vector2(2375,440),"down",Vector2(2375,638))
		_join(defs,"pack_crown","pack_col",Vector2(4650,581),"right",Vector2(5060,709))
	setup_map_rooms(defs)
	super._ready()
	_crosswind()
	if not north:
		preload("res://scripts/systems/PawTrail.gd").pass_snow(self)
	_refresh_room_membership()
	var cam := _player.get_node("Camera2D") as Camera2D
	cam.reset_smoothing()
	cam.force_update_scroll()


func _crosswind() -> void:
	const Depth := preload("res://scripts/patrol/PassDepth.gd")
	const Bell := preload("res://scripts/patrol/ClimbBell.gd")
	# The first three wayposts belong to the southern saddle, the last
	# two to the northern one. They share the profile of each local ridge.
	var markers := [[4, 2230], [5, 5420]] if north else [[1, 597], [2, 2510], [3, 3820]]
	for mark in markers:
		var x: float = mark[1]
		var bank := PackedVector2Array(strips[3][2]) if mark[0] == 3 else bed
		var at := Vector2(x, maxf(Ridge.height_at(bank, x - 20), Ridge.height_at(bank, x + 20)) + 7)
		var post := Depth.still(self, mark[0] - 1, at, 184, north)
		post.name = "Mile%d" % mark[0]
		post.modulate = Color("#a8bbcc")
		post.z_index = -3
	Depth.along(self, _player, 2 if north else 1, bed, 0, width, 126 if north else 8)
	Depth.Cable.span(self, _player, Vector2(width * 0.5, 268), width * 0.55, true, 7 if north else 22)
	var upper := PackedVector2Array(strips[1 if north else 3][2])
	# Leave snow on the west takeoff, before the first skill is earned.
	if north:
		# The bell hangs over the blue band; the returning skis run out on
		# ordinary snow before the north fire, even without parallel turns.
		Patch.place(self, _player, bed, 5120, 760, Patch.ICE)
	else:
		# The mail runners climb above the ice, then pick up again past
		# the inn. A missed jump drops onto the whole lee side of the bench.
		var climb := PackedVector2Array(WEST_STRIPS[0][2])
		var landing := PackedVector2Array(WEST_STRIPS[-1][2])
		Patch.place(self, _player, climb, 1290, 640, Patch.TRACK, true)
		Patch.place(self, _player, bed, 1620, 1040, Patch.ICE)
		Patch.place(self, _player, landing, 2575, 720, Patch.POWDER, true)
		Patch.place(self, _player, bed, 4370, 1040, Patch.TRACK)
	# Slide under the bell, then regain an edge before either station.
	var bell_x := 2500.0 if north else 3520.0
	Patch.place(self, _player, upper, bell_x, 460.0 if north else 600.0, Patch.ICE, not north)
	Bell.hang(self, _player, upper, bell_x, 5 if north else 3)
	Bell.hang(self, _player, bed, 4865 if north else 1376, 4 if north else 1)


func _room(defs: Array[Dictionary], id: String, title: String, mark: String, left: float, right: float, bottom:=1180.0, top:=-150.0) -> void:
	var box:=Rect2(left,top,right-left,bottom-top)
	var cam_left:=maxf(0,left-480)
	var cam_right:=minf(width,right+480)
	defs.append({"id":id,"name":title,"landmark":mark,"rect":box,"camera":Rect2(cam_left,-150,cam_right-cam_left,1330),"exits":[]})

func _middle_room(defs: Array[Dictionary], id: String, title: String, mark: String, top: float) -> void:
	var edge := PackedVector2Array(strips[-1][2])
	var box := PackedVector2Array([Vector2(edge[0].x,top),Vector2(edge[-1].x,top)])
	var low := top
	for i in range(edge.size()-1,-1,-1):
		box.append(edge[i]+Vector2.DOWN*15)
		low = maxf(low,box[-1].y)
	_room(defs,id,title,mark,edge[0].x,edge[-1].x,low,top)
	defs[-1].outline = box

func _place_bell() -> void:
	var line := PackedVector2Array(strips[-1][2]) if north else bed
	var x := 3120.0 if north else 5280.0
	var at := Vector2(x, Ridge.height_at(line, x))
	var pitch := atan2(Ridge.height_at(line, x + 54) - Ridge.height_at(line, x - 54), 108)
	var bell := preload("res://scripts/systems/HandoffBell.gd").new()
	bell.hang(self, at, pitch, north)


func _mark_catch() -> void:
	var gap: float = (strips[1][2][-1].x+strips[2][2][0].x)*0.5
	_catch = Pennant.new()
	_catch.name = "CatchPennant"
	_catch.position = Vector2(gap,Ridge.height_at(PackedVector2Array(strips[-1][2]),gap))
	_catch.trim = Pennant.Trim.OPEN
	_catch.z_index = -2
	add_child(_catch)

func _join(defs: Array[Dictionary], a: String, b: String, at: Vector2, dir: String, far:=Vector2.INF) -> void:
	var kind:="main" if dir=="right" else "branch"
	var back: String={"right":"left","up":"down","down":"up"}[dir]
	for r in defs:
		if r.id==a: r.exits.append(make_room_exit(a+"_"+b,at,dir,b,kind))
		if r.id==b: r.exits.append(make_room_exit(b+"_"+a,at if far==Vector2.INF else far,back,a,kind))

func surface_at(x: float) -> float:
	for i in range(1,bed.size()):
		if x<=bed[i].x: return remap(x,bed[i-1].x,bed[i].x,bed[i-1].y,bed[i].y)
	return bed[-1].y

func _mass(id: String, poly: PackedVector2Array) -> void:
	var body:=StaticBody2D.new()
	body.name=id
	var col:=CollisionPolygon2D.new()
	col.polygon=poly
	body.add_child(col)
	add_child(body)

func _add_strip(spec: Array) -> void:
	var pts:=PackedVector2Array(spec[2])
	if spec[1]:
		var bridge:=BRIDGE.new()
		bridge.name=spec[0]
		bridge.position=pts[0]
		for p in pts: bridge.profile.append(p-bridge.position)
		bridge.rope_rail=true
		bridge.z_index=-1
		add_child(bridge)
		return
	var shelf:=StaticBody2D.new()
	shelf.name=spec[0]
	for i in range(1,pts.size()):
		var col:=CollisionPolygon2D.new()
		col.one_way_collision=true
		col.polygon=PackedVector2Array([pts[i-1],pts[i],pts[i]+Vector2.DOWN*16,pts[i-1]+Vector2.DOWN*16])
		shelf.add_child(col)
	add_child(shelf)

func _build_sky() -> void:
	sky=Sprite2D.new()
	if north:
		var crop := AtlasTexture.new()
		crop.atlas = VIEWS
		var h := VIEWS.get_height() / 2.0
		crop.region = Rect2(1, h + 1, VIEWS.get_width() - 2, h - 2)
		crop.filter_clip = true
		sky.texture = crop
	else:
		sky.texture = preload("res://assets/generated/backgrounds/postal_divide.webp")
	sky.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sky.z_index=-15
	add_child(sky)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(_player): return
	var cam:=_player.get_node("Camera2D") as Camera2D
	# Let the safe catch come into view before the lip. The survey still
	# follows the rider, so looking into the drop never reveals a room.
	var at := _player.position
	var half_height := get_viewport_rect().size.y/(2.0*cam.zoom.y)
	var near := 1.0-smoothstep(90.0,380.0,absf(at.x-_catch.position.x))
	var rise := maxf(0.0, high_surface(_catch.position.x)-24.0-at.y)
	var reveal := _catch.position.y+52.0-at.y-half_height-cam.offset.y
	cam.position.y = near*(1.0-smoothstep(24,120,rise))*clampf(reveal,0,half_height*0.57)
	var center:=cam.get_screen_center_position()
	var span:=get_viewport_rect().size/cam.zoom
	var sky_size:=Vector2(maxf(1780,span.x+width*0.16+64),maxf(635,span.y+155))
	if north:
		sky.scale = sky_size / sky.texture.get_size()
		sky.position = Vector2(center.x+(width/2-center.x)*0.16,center.y+25+(600-center.y)*0.12)
	else:
		# Follow the upper and lower lines of the same valley. Keep both
		# ends of the panorama in reach without stretching the clock face.
		var size := sky.texture.get_size()
		sky.scale = Vector2.ONE * maxf(sky_size.x / size.x, sky_size.y / size.y)
		var travel := (center.x - span.x * 0.5) / maxf(1, width - span.x)
		var shift := (0.5 - clampf(travel, 0, 1)) * (size.x * sky.scale.x - span.x - 8)
		sky.position = center + Vector2(shift, 36 + (600 - center.y) * 0.09)

func _place_rest(x: float) -> void:
	var fire=preload("res://scenes/systems/SavePoint.tscn").instantiate()
	fire.name="TraverseRest"
	fire.position=Vector2(x,surface_at(x)-24)
	add_child(fire)

func high_surface(x: float) -> float:
	# The two survey plates and the gate share the same unbroken upper strip.
	return Ridge.height_at(PackedVector2Array(strips[1][2]),x)

func _place_record() -> void:
	var cache=preload("res://scenes/systems/HiddenCache.tscn").instantiate()
	cache.name="SurveyRecord"
	const Kit := preload("res://scripts/systems/TrailHardware.gd")
	var x := 3200.0 if north else 2140.0
	cache.position=Vector2(x,high_surface(x)-21)
	cache.cache_id=Kit.MOON_BEARING if north else Kit.SUN_BEARING
	cache.gold_reward=28
	cache.contributes_to_trail=false
	cache.interaction_radius=80
	add_child(cache)

# Split the longest spans at the edge of the catch, not in mid-air.
func _support_strips() -> void:
	var middle := PackedVector2Array(strips[-1][2])
	for spec: Array in strips:
		var roof := PackedVector2Array(spec[2])
		var left := roof[0].x
		var right := roof[-1].x
		var lower := roof == middle
		var joints: Array[float] = [left, right]
		if not lower:
			for end in [middle[0].x, middle[-1].x]:
				if end > left+210 and end < right-210:
					joints.insert(joints.size()-1, end)
		for i in range(1,joints.size()):
			var a := joints[i-1]
			var b := joints[i]
			var count := maxi(1,roundi((b-a)/535.0))
			for j in count:
				var x := lerpf(a,b,float(j)/count)
				var y := lerpf(a,b,float(j+1)/count)
				var course := PackedVector2Array([Vector2(x,Ridge.height_at(roof,x))])
				for p in roof:
					if p.x>x and p.x<y: course.append(p)
				course.append(Vector2(y,Ridge.height_at(roof,y)))
				var tile := Span.ICE if north else Span.GRANITE
				if spec[1]:
					tile = Span.TRESTLE if north else Span.POST
				elif not north and (lower or j%2==1):
					tile = Span.MASONRY
				elif north and lower:
					tile = Span.FOUNDRY
				var landing := bed if lower else Span.first_bank(course, bed, middle)
				Span.span(self, tile, course, landing, -5, j%2==1)

func _draw_station(c: Node2D) -> void:
	var x:=4380.0 if north else 3420.0
	var base:=Vector2(x,surface_at(x))
	Art.stamp(c,Art.HUT if north else Art.WEIGH,base+Vector2.DOWN*6,
		Vector2(112,136) if north else Vector2(148,116),Color("#ceced7"))

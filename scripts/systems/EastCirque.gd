extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const DOOR := preload("res://scenes/systems/RescueDoor.tscn")
const ROCK := preload("res://assets/generated/terrain/firn_section.webp")
const RETURN_FLAG := "cirque_passage_open"
const SERAC := [Vector2(4996,535),Vector2(5038,527),Vector2(5074,504),Vector2(5100,488)]
const VALLEY := [Vector2(3400,710),Vector2(3508,710),Vector2(3530,715),Vector2(3568,731),Vector2(3590,735),Vector2(3680,735),Vector2(3940,789),
	# Keep the level turn below the sample lip. At x=4476 the rider's
	# right edge reaches the rock at (4490,824); 48 px alone is a tight fit.
	Vector2(4160,862),Vector2(4220,883),Vector2(4260,892),Vector2(4468,892),
	Vector2(4530,899),Vector2(4590,914),Vector2(4760,960),Vector2(4870,997),Vector2(5090,1006),Vector2(5300,993),Vector2(5340,985),Vector2(5440,985),Vector2(5490,973),Vector2(5610,947),Vector2(5870,915),Vector2(6100,916),Vector2(6350,955),Vector2(6560,985),Vector2(6780,985),Vector2(7000,951),Vector2(7220,876),Vector2(7470,792),Vector2(7540,763),Vector2(7580,754),Vector2(7656,754),Vector2(7696,743),Vector2(7784,695),Vector2(7824,688),Vector2(7940,688),Vector2(7980,679),Vector2(8072,659),Vector2(8180,650),Vector2(8520,650),Vector2(8720,661)]
const RIDGE_W := [Vector2(3350,170),Vector2(3540,170),Vector2(3780,202),Vector2(4020,259),Vector2(4300,302),Vector2(4620,383),Vector2(4780,434),Vector2(4920,465)]
const RIDGE_M := [Vector2(5100,488),Vector2(5270,493),Vector2(5550,463),Vector2(5880,398),Vector2(6140,375),Vector2(6365,375)]
const RIDGE_E := [Vector2(6520,381),Vector2(6790,360),Vector2(6900,371),
	# Give an untrained rider a full braking and turning shelf at the basket.
	Vector2(6940,373),Vector2(7130,373),Vector2(7175,385),Vector2(7215,408),
	Vector2(7386,518),Vector2(7426,540),Vector2(7466,546),Vector2(7530,543),
	Vector2(7650,541),Vector2(7780,542)]
const BENCH := [Vector2(3710,638),Vector2(3890,620),Vector2(4180,572),Vector2(4430,547),Vector2(4660,550),
	# Keep a full skier and a little headroom beneath the upturned nose of the serac.
	Vector2(4770,565),Vector2(4840,581),Vector2(4908,604),Vector2(4930,611),Vector2(4984,612),
	Vector2(5030,620),Vector2(5110,644),Vector2(5212,676),Vector2(5260,685),Vector2(5350,687),
	Vector2(5390,695),Vector2(5460,724)]
const CORE := [Vector2(4350,790),Vector2(4490,800),Vector2(4650,802),Vector2(4760,800)]

func _ready() -> void:
	_mass("BasinSnow",VALLEY,350)
	_mass("LockSpur",RIDGE_W,54)
	_mass("BlueArete",RIDGE_M,72)
	_mass("LaunchSpur",RIDGE_E,55)
	var west_bench := BENCH.slice(0, 4)
	var east_bench := BENCH.slice(4)
	_mass("LateralMoraine",west_bench,48)
	preload("res://scripts/systems/BreakableIcePlatform.gd").bridge(self, BENCH[3], BENCH[4])
	_mass("MoraineLip",east_bench,48)
	_mass("CorePocket",CORE,24)
	_mass("FallenSerac",SERAC,15)
	# The sample shelf sits between the inner legs of the two arches.
	# Leave the breakable ice and the wind shaft open.
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var floor_line := PackedVector2Array(VALLEY)
	var bench := PackedVector2Array(BENCH)
	Span.span(self, Span.PRISM, PackedVector2Array(RIDGE_W), bench, -7)
	Span.span(self, Span.ICE, PackedVector2Array(RIDGE_M), floor_line, -7)
	Span.span(self, Span.PRISM, PackedVector2Array(RIDGE_E), floor_line, -7, true)
	Span.span(self, Span.ICE, PackedVector2Array(west_bench), floor_line, -7)
	Span.span(self, Span.ICE, PackedVector2Array(east_bench), floor_line, -7, true)
	Span.span(self, Span.ICE, PackedVector2Array(SERAC), bench, -7, true)
	var west := _door("WestSnowDoor",Vector2(3456,710),false)
	var case := preload("res://scripts/systems/PatrolChest.gd").new()
	case.name = "PatrolChest"
	var seat: float = $Matches.position.x
	case.position = Vector2(seat, _valley_y(seat) + 4.0)
	case.rotation = Vector2(260, -16).angle()
	add_child(case)
	var east := _door("PassSnowDoor",Vector2(8140,653),true)
	if not GameManager.has_story_flag("boss1_defeated"):
		var stop := preload("res://scripts/patrol/PostBuffer.gd").new()
		stop.name = "PassBuffer"
		stop.mount(self, east.rider, PackedVector2Array(VALLEY), east.position.x, 1, "boss1_defeated", true)
	west.other = east
	west.park_on_arrival = true
	east.other = west
	_build_cloud_station()
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	Relics.lay(self,Relics.PIN_FLAG,"HaulPin",Vector2(10454,-460))
	Relics.lay(self,"coat_oilskin","WeatherCloth",Vector2(11234,-662))
	var balloon := preload("res://scripts/systems/SurveyBalloon.gd").new()
	balloon.name = "SoundingBalloon"
	balloon.docks = PackedVector2Array([Vector2(7020,_height(RIDGE_E,7020)),Vector2(10040,-500)])
	balloon.rider = get_parent().get_node("Player")
	var hint := Label.new()
	hint.name = "PromptLabel"
	balloon.add_child(hint)
	balloon.z_index = -1
	add_child(balloon)
	# Striped scraps from the envelope mark its fuel, lift, and landing.
	for x in [5070,6360,6825,7760,10160]:
		var sock := preload("res://scripts/systems/SoundingSock.gd").new()
		sock.updraft = x == 6360
		var ground := _valley_y(x) if x<6800 else (_height(RIDGE_E,x) if x<9000 else -498.0)
		if x == 7760:
			sock.name = "SaddleSock"
			sock.at_saddle(balloon.rider)
		sock.position = Vector2(x,ground+5)
		sock.z_index = -1
		add_child(sock)
	var details := Node2D.new()
	details.z_index = -2
	details.draw.connect(_landmarks.bind(details))
	add_child(details)
	var rockwork := MeshInstance2D.new()
	rockwork.name = "IceVeil"
	rockwork.z_index = -9
	rockwork.texture = ROCK
	rockwork.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rockwork(rockwork)
	add_child(rockwork)

func fit_bench(player: CharacterBody2D) -> void:
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	const Flag := preload("res://scripts/systems/CoursePennant.gd")
	# The first jump lands on snow. The second half of the bench carries
	# speed onto the breakable crossing without painting over its cracks.
	var west := PackedVector2Array(BENCH.slice(0, 4))
	var east := PackedVector2Array(BENCH.slice(4))
	Patch.place(self, player, west, 4270, 300, Patch.ICE, true).z_index = -1
	Patch.place(self, player, PackedVector2Array(RIDGE_W), 4705, 390, Patch.ICE, true).z_index = -1
	Patch.place(self, player, east, 5060, 740, Patch.POWDER, true).z_index = -1
	var basin := PackedVector2Array(VALLEY)
	$Chimney.between(to_global(RIDGE_M[-1]), to_global(RIDGE_E[0]))
	var lip := preload("res://scripts/systems/SoundingSock.gd").new()
	lip.name = "WellSock"
	lip.position = RIDGE_M[-1] + Vector2(-46, 4)
	lip.updraft = true
	lip.z_index = -1
	add_child(lip)
	$Chimney.process_physics_priority = player.process_physics_priority + 1
	preload("res://scripts/patrol/QuartzStair.gd").cirque(self, player, basin)
	preload("res://scripts/systems/TentRope.gd").span(self, player)
	Patch.place(self, player, basin, 4340, 680, Patch.POWDER).z_index = -1
	# The chimney and the return post both have a full snow approach.
	Patch.place(self, player, basin, 7025, 470, Patch.ICE).z_index = -1
	for x in [3840, 4320, 4780, 5290]:
		var flag := Flag.new()
		flag.position = Vector2(x, _height(BENCH, x))
		flag.z_index = -1
		flag.trim = Flag.Trim.OPEN
		add_child(flag)


func _build_cloud_station() -> void:
	var summit := preload("res://scripts/systems/RidgeContour.gd").new()
	summit.name = "StationRidge"
	summit.position = Vector2(9510,-500)
	summit.profile = PackedVector2Array([Vector2(0,-188),Vector2(100,-188),Vector2(230,-103),Vector2(430,0),
		Vector2(640,0),Vector2(860,42),Vector2(960,40),Vector2(1120,0),Vector2(1400,-125),
		Vector2(1640,-125),Vector2(1780,-183),Vector2(1850,-224),Vector2(1950,-224)])
	summit.stone = summit.Stone.WIND
	summit.thickness = 174
	summit.valley_floor = PackedVector2Array([Vector2(0,220),Vector2(1950,220)])
	add_child(summit)
	Art.place(self,"WeatherTower",Art.TOWER,Vector2(10910,-579),Vector2(202,283),Color("#b0c6da"),-4)
	for x: float in [80.0,1870.0]:
		var wall := CollisionShape2D.new()
		var face := RectangleShape2D.new()
		face.size = Vector2(24,1420)
		wall.shape = face
		wall.position = Vector2(x,-705)
		summit.add_child(wall)
		# End the shelf in ice at the actual contact plane. The west
		# tooth stays below the balloon's path on both crossings.
		var west := x == 80
		var side := -1.0 if west else 1.0
		var edge := x - side * face.size.x * 0.5
		var foot := Vector2(edge, summit.surface_y(edge))
		var size := Vector2(194, 207) if west else Vector2(234, 298)
		var serac := Art.place(summit, "WestIce" if west else "EastIce", Art.SERAC,
				foot + Vector2(size.x * 0.215 * side, 44), size, Color("#c3dcf4"), -1)
		serac.flip_h = not west

func _mass(id: String, edge: Array, depth: float) -> void:
	var outline := PackedVector2Array(edge)
	for i in range(edge.size()-1,-1,-1):
		var p: Vector2 = edge[i]
		if i+1<edge.size():
			outline.append(p.lerp(edge[i+1],0.52)+Vector2.DOWN*(depth*(1.0+0.31*sin(i*2.7))))
		outline.append(p+Vector2.DOWN*depth)
	var body := StaticBody2D.new()
	body.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = outline
	body.add_child(col)
	add_child(body)

func _door(id: String, at: Vector2, opens: bool) -> Area2D:
	var door := DOOR.instantiate()
	door.name = id
	door.position = at
	door.unlock_flag = RETURN_FLAG
	door.timber_hatch = true
	door.opens_from_here = opens
	# A snowdoor crosses the pass immediately, without the cave fade.
	door.add_to_group("chart_gate")
	door.rider = get_parent().get_node("Player")
	add_child(door)
	return door

func append_rooms(map: Node, rooms: Array[Dictionary]) -> void:
	var mouth := "cirque_mouth"
	var core := "cirque_core"
	var bench := "cirque_moraine"
	var spur := "cirque_lock_spur"
	var crest := "cirque_arete"
	var shelter := "cirque_bivouac"
	var chimney := "cirque_chimney"
	var balloon := "cirque_balloon"
	var approach := "cirque_ascent"
	var pass_id := "cirque_pass"
	# A jumper touching the cliff from below is still on the saddle.
	var lip: Vector2 = RIDGE_E[-1]
	var valley_exit := Vector2(lip.x, _height(VALLEY, lip.x))
	var specs := [
		[mouth,"东冰斗口","风雪工棚，雪门上刻着风向标",Rect2(3400,-180,1480,1340),[
			map.make_room_exit("mouth_workshop",Vector2(3400,710),"left","first_lock_antechamber","main"),map.make_room_exit("mouth_bench",Vector2(3710,638),"up",bench,"branch"),
			map.make_room_exit("mouth_core",Vector2(4350,790),"up",core,"branch"),map.make_room_exit("mouth_camp",Vector2(4880,997),"right",shelter,"main"),
			map.make_room_exit("mouth_pass",$WestSnowDoor.global_position,"right",pass_id,"shortcut","",RETURN_FLAG).merged({"passage_peer":$PassSnowDoor.global_position})]],
		[core,"蓝冰取样龛","侧碛背阴处的蓝冰透镜",Rect2(4340,739,439,100),[
			map.make_room_exit("core_mouth",Vector2(4350,790),"left",mouth,"branch")]],
		[bench,"侧碛长台","蓝冰龛顶上的灰色窄脊",Rect2(3700,190,1760,545),[
			map.make_room_exit("bench_mouth",Vector2(3710,638),"left",mouth,"main"),map.make_room_exit("bench_crest",Vector2(5100,488),"up",crest,"branch"),
			map.make_room_exit("bench_camp",Vector2(5460,724),"down",shelter,"main")]],
		[spur,"换索长坡","门廊下的长下坡",Rect2(3400,-180,1630,675),[
			map.make_room_exit("spur_lynx",Vector2(3400,170),"left","lynx_lock_room","main"),
			map.make_room_exit("spur_crest",Vector2(4920,465),"right",crest,"main"),map.make_room_exit("spur_bench",Vector2(4920,465),"down",bench,"branch")]],
		[crest,"云刃分水脊","白雪勾出的蓝冰刃",Rect2(5030,-180,1410,700),[
			map.make_room_exit("crest_spur",Vector2(5100,488),"left",spur,"main"),map.make_room_exit("crest_bench",Vector2(5100,488),"down",bench,"branch"),
			map.make_room_exit("crest_chimney",Vector2(6365,375),"down",chimney,"branch"),map.make_room_exit("crest_balloon",Vector2(6440,372),"right",balloon,"main")]],
		[shelter,"背风宿营地","谷腹的赤色救援帐篷",Rect2(4880,-180,1200,1340),[
			map.make_room_exit("camp_mouth",Vector2(4880,997),"left",mouth,"main"),map.make_room_exit("camp_bench",Vector2(5460,724),"up",bench,"branch"),
			map.make_room_exit("camp_chimney",Vector2(6080,916),"right",chimney,"main")]],
		[chimney,"鸣风井","白练悬在谷底之上",Rect2(6080,-180,850,1340),[
			map.make_room_exit("chimney_camp",Vector2(6080,916),"left",shelter,"main"),map.make_room_exit("chimney_balloon",Vector2(6440,376),"up",balloon,"branch"),
			map.make_room_exit("chimney_crest",Vector2(6365,375),"up",crest,"branch"),map.make_room_exit("chimney_ascent",Vector2(6930,959),"right",approach,"main")]],
		[balloon,"探空台","系在崖边的赭红色气球",Rect2(6440,-180,lip.x-6440,740),[
			map.make_room_exit("balloon_crest",Vector2(6440,372),"left",crest,"main"),map.make_room_exit("balloon_chimney",Vector2(6510,381),"down",chimney,"branch"),
			map.make_room_exit("balloon_flight",Vector2(7020,370),"up","cirque_cloud","branch","","cirque_burner_lit"),map.make_room_exit("balloon_pass",lip,"right",pass_id,"main")]],
		[approach,"冰斗东坡","外坡尽头的风蚀岩肩",Rect2(6930,560,lip.x-6930,600),[
			map.make_room_exit("ascent_chimney",Vector2(6930,959),"left",chimney,"main"),map.make_room_exit("ascent_pass",valley_exit,"right",pass_id,"main")]],
		[pass_id,"东风鞍口","风廊石门与高地界碑",Rect2(lip.x,-180,8700-lip.x,1340),[
			map.make_room_exit("pass_ridge",lip,"up",balloon,"branch"),map.make_room_exit("pass_ascent",valley_exit,"left",approach,"main"),map.make_room_exit("pass_mouth",$PassSnowDoor.global_position,"left",mouth,"shortcut").merged({"passage_peer":$WestSnowDoor.global_position}),
			map.make_room_exit("pass_highland",Vector2(8480,650),"right","blizzard_highlands","portal","","boss1_defeated")]]]
	var cloud := Rect2(9530,-1320,1910,1180)
	rooms.append({"id":"cirque_cloud","name":"云上测风所","landmark":"半埋的风塔",
		"rect":cloud,"camera":cloud,"exits":[map.make_room_exit("cloud_return",Vector2(10040,-500),"down",balloon,"branch")]})
	for row: Array in specs:
		var r: Rect2 = row[3]
		var left := maxf(2850,r.position.x-560)
		var right := minf(8700,r.end.x+560)
		rooms.append({"id":row[0],"name":row[1],"landmark":row[2],"rect":r,
			"camera":Rect2(left,-180,right-left,1340),"exits":row[4]})
		if row[0] == bench:
			# A jump to the sample pocket passes under the middle shelf.
			# Follow the broken bridge and the sloping east lip, not their bounding box.
			var outline := PackedVector2Array([Vector2(r.position.x, _height(RIDGE_W, r.position.x) + 6)])
			for p: Vector2 in RIDGE_W:
				if p.x > r.position.x:
					outline.append(p + Vector2.DOWN * 6)
			# Between the two upper banks a low hop onto the serac still
			# belongs to the moraine; a jump across the high gap clears it.
			outline.append_array(PackedVector2Array([Vector2(4940,390), Vector2(5028,390),
					Vector2(5030,500), Vector2(r.end.x,500)]))
			for i in range(BENCH.size() - 1, -1, -1):
				outline.append(BENCH[i] + Vector2.DOWN * 6)
			rooms[-1].outline = outline

func _landmarks(c: Node2D) -> void:
	Art.stamp(c,Art.HUT,Vector2(11152,-607),Vector2(188,246))
	var foot := Vector2(5360,_valley_y(5360)+6)
	Art.stamp(c,Art.TENT,foot,Vector2(236,175),Color("#dbe7ed"))
	for x: float in [3830,7650,8240]:
		c.draw_texture_rect_region(Art.SHEET,Rect2(x-10,_valley_y(x)-52,46,57),Art.PENNANT)

func _rockwork(c: MeshInstance2D) -> void:
	# The off-plane cirque wall is continuous. Glacial arches expose the sky between spurs.
	var approach := [Vector2(540,666),Vector2(600,538),Vector2(685,536),Vector2(763,462),
		Vector2(846,456),Vector2(945,371),Vector2(986,374),Vector2(1042,281),Vector2(1370,285),
		Vector2(1470,311),Vector2(1570,436),Vector2(1670,285),Vector2(1848,282),Vector2(1990,410),
		Vector2(2110,280),Vector2(2330,281),Vector2(2400,303),Vector2(2450,365),
		Vector2(2567,304),Vector2(2638,306),Vector2(2795,242),Vector2(2840,248),Vector2(2910,403)]
	# Sample the recessed wall separately from the skiable collision edge. Rounded
	# saddles leave the sorting hatch and the sagging patrol bridge open to sky.
	var bowls: Array = []
	for i in range(approach.size()-1):
		var a: Vector2 = approach[i]
		var b: Vector2 = approach[i+1]
		var count := ceili((b.x-a.x)/15.0)
		for j in count:
			var t := float(j)/count
			bowls.append(Vector2(lerpf(a.x,b.x,t),lerpf(a.y,b.y,smoothstep(0,1,t))))
	bowls.append(approach[-1])
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var coords := PackedVector2Array()
	var faces := PackedInt32Array()
	# The old concave polygon joined distant corners with long triangles. Both
	# tint and projected ice now run in short strips with a feather on all exposed edges.
	const ROWS := [0.0,0.18,0.40,0.62,0.80,0.92,1.0]
	for data in [[bowls,[[1180,354],[1650,328],[2110,277],[2650,210]]],[RIDGE_W,[[3980,440],[4680,150]]],[BENCH,[[4805,320]]],
			[RIDGE_M,[[5630,370],[6260,145]]],[RIDGE_E,[[7240,365]]],[CORE,[]],[SERAC,[]]]:
		var ridge: Array = data[0]
		var first: float = ridge[0].x
		var last: float = ridge[-1].x
		var steps := ceili((last-first)/14.0)
		for i in range(steps+1):
			var u := float(i)/steps
			var x := lerpf(first,last,u)
			var roof := _height(ridge,x)
			var floor_y := 1040.0 if x<3000 else _valley_y(x)+54.0
			var depth := floor_y-roof
			for arch: Array in data[1]:
				var t := (x-float(arch[0]))/float(arch[1])
				if absf(t)<1:
					depth = minf(depth,lerpf(floor_y-roof,82.0,sqrt(1.0-t*t)))
			var exposure := minf(x-first,last-x)
			var fracture := sin(x/45.0)*15 + cos(x/18.0)*6 + sin(x/11.0)*4
			depth = lerpf(17.0,maxf(55,depth+fracture),smoothstep(0,195,exposure))
			for j in ROWS.size():
				var v: float = ROWS[j]
				var y := roof + depth * v
				var alpha := (0.61-0.22*smoothstep(0,205,y-roof))*smoothstep(0,115,exposure)
				alpha *= 1.0 - smoothstep(0.27,1.0,v)
				vertices.append(Vector2(x,y))
				colors.append(Color(Color("#97aec1"),alpha))
				coords.append(Vector2(0.06+0.88*u,0.31+0.65*clampf((y-170.0)/912.0,0,1)))
				if i>0 and j>0:
					var d := vertices.size()-1
					var a := d-ROWS.size()-1
					faces.append_array(PackedInt32Array([a,a+1,d,a,d,d-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	c.mesh = mesh

func _valley_y(x: float) -> float:
	return _height(VALLEY,x)

func _height(edge: Array,x: float) -> float:
	for i in range(1,edge.size()):
		if x<=edge[i].x:
			return remap(x,edge[i-1].x,edge[i].x,edge[i-1].y,edge[i].y)
	return edge[-1].y

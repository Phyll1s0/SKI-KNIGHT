extends Node2D

const ART := preload("res://scripts/systems/MapVisualHelper.gd")
const DOOR := preload("res://scenes/systems/RescueDoor.tscn")
const SONDE := preload("res://assets/sprites/cirque_weather_sonde.svg")
const ROCK := preload("res://assets/generated/terrain/glacier_cracked_surface.png")
const RETURN_FLAG := "cirque_passage_open"
const VALLEY := [Vector2(3400,710),Vector2(3520,710),Vector2(3680,735),Vector2(3940,789),Vector2(4270,865),Vector2(4590,943),Vector2(4870,997),Vector2(5090,1006),Vector2(5350,990),Vector2(5610,947),Vector2(5870,915),Vector2(6100,916),Vector2(6350,955),Vector2(6560,985),Vector2(6780,985),Vector2(7000,951),Vector2(7220,876),Vector2(7500,789),Vector2(7730,710),Vector2(7980,665),Vector2(8180,650),Vector2(8520,650),Vector2(8720,661)]
const RIDGE_W := [Vector2(3350,170),Vector2(3540,170),Vector2(3780,202),Vector2(4020,259),Vector2(4300,302),Vector2(4620,383),Vector2(4780,434),Vector2(4920,465)]
const RIDGE_M := [Vector2(5100,488),Vector2(5270,493),Vector2(5550,463),Vector2(5880,398),Vector2(6140,375),Vector2(6365,375)]
const RIDGE_E := [Vector2(6520,381),Vector2(6790,360),Vector2(7090,378),Vector2(7310,415),Vector2(7510,482),Vector2(7780,542)]
const BENCH := [Vector2(3710,638),Vector2(3890,620),Vector2(4180,572),Vector2(4430,547),Vector2(4660,550),Vector2(4880,584),Vector2(5090,619),Vector2(5270,667),Vector2(5460,724)]
const CORE := [Vector2(4350,790),Vector2(4490,800),Vector2(4650,802),Vector2(4760,800)]
const TIMBER := Color("#645953")
const ICE := Color("#7ba8b0")
const SNOW := Color("#e2eff0")
const CLOTH := Color("#bb6854")

func _ready() -> void:
	_mass("BasinSnow",VALLEY,350,Color("#7697a5"))
	_mass("LockSpur",RIDGE_W,54,ICE)
	_mass("BlueArete",RIDGE_M,72,ICE)
	_mass("LaunchSpur",RIDGE_E,55,ICE)
	_mass("LateralMoraine",BENCH,48,Color("#8a9a9d"))
	_mass("CorePocket",CORE,24,Color("#7899a3"))
	_mass("FallenSerac",[Vector2(4970,535),Vector2(5026,527),Vector2(5074,504),Vector2(5100,488)],15,ICE)
	var west := _door("WestSnowDoor",Vector2(3510,710),false)
	var east := _door("PassSnowDoor",Vector2(8140,653),true)
	west.other = east
	east.other = west
	var vista := Node2D.new()
	vista.position.x = 3370
	add_child(vista)
	ART.add_painterly_backdrop(vista,"res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png","EasternDivide",5400,423,1480,Color("#d0dde0"),-35)
	var details := Node2D.new()
	details.z_index = -2
	details.draw.connect(_landmarks.bind(details))
	add_child(details)
	var rockwork := Node2D.new()
	rockwork.z_index = -9
	rockwork.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	rockwork.draw.connect(_rockwork.bind(rockwork))
	add_child(rockwork)

func _mass(id: String, edge: Array, depth: float, tint: Color) -> void:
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
	var face := Polygon2D.new()
	face.name = "Visual"
	face.polygon = outline
	face.color = tint
	face.z_index = -1
	body.add_child(face)
	add_child(body)

func _door(id: String, at: Vector2, opens: bool) -> Area2D:
	var door := DOOR.instantiate()
	door.name = id
	door.position = at
	door.unlock_flag = RETURN_FLAG
	door.opens_from_here = opens
	door.caption = "通风廊的门闩在东山口。"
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
	var specs := [
		[mouth,"东冰斗口","两扇门上刻着同一只风向标","沿谷底入山，或从西端跳上侧碛",Rect2(3400,-180,1480,1340),[
			map.make_room_exit("mouth_workshop",Vector2(3400,710),"left","first_lock_antechamber","main"),map.make_room_exit("mouth_bench",Vector2(3710,638),"up",bench,"branch"),
			map.make_room_exit("mouth_core",Vector2(4350,790),"up",core,"branch"),map.make_room_exit("mouth_camp",Vector2(4880,997),"right",shelter,"main"),
			map.make_room_exit("mouth_pass",Vector2(3510,710),"right",pass_id,"shortcut","",RETURN_FLAG)]],
		[core,"蓝冰取样龛","侧碛背阴处的蓝冰透镜","从西唇跳入，沿台面取冰芯",Rect2(4340,739,439,100),[
			map.make_room_exit("core_mouth",Vector2(4350,790),"left",mouth,"branch")]],
		[bench,"侧碛长台","蓝冰龛顶上的灰色窄脊","过裂口接上高脊，或从台尾回到暖棚",Rect2(3700,500,1760,205),[
			map.make_room_exit("bench_mouth",Vector2(3710,638),"left",mouth,"main"),map.make_room_exit("bench_crest",Vector2(5100,488),"up",crest,"branch"),
			map.make_room_exit("bench_camp",Vector2(5460,724),"down",shelter,"main")]],
		[spur,"守锁者归坡","从雪豹拱门延伸出去的长下坡","守锁者让路后向东放坡，断口下方是侧碛",Rect2(3400,-180,1630,675),[
			map.make_room_exit("spur_lynx",Vector2(3400,170),"left","lynx_lock_room","boss","","boss1_defeated"),
			map.make_room_exit("spur_crest",Vector2(4920,465),"right",crest,"main"),map.make_room_exit("spur_bench",Vector2(4920,465),"down",bench,"branch")]],
		[crest,"云刃分水脊","白雪勾出的蓝冰刃","沿高脊到风井，缺口下有接落的山台",Rect2(5030,-180,1410,700),[
			map.make_room_exit("crest_spur",Vector2(5100,488),"left",spur,"main"),map.make_room_exit("crest_bench",Vector2(5100,488),"down",bench,"branch"),
			map.make_room_exit("crest_chimney",Vector2(6365,375),"down",chimney,"branch"),map.make_room_exit("crest_balloon",Vector2(6440,372),"right",balloon,"main")]],
		[shelter,"背风宿营地","谷腹的赤色救援帐篷","休息、补给，再从帐篷东口去风井",Rect2(4880,-180,1200,1340),[
			map.make_room_exit("camp_mouth",Vector2(4880,997),"left",mouth,"main"),map.make_room_exit("camp_bench",Vector2(5460,724),"up",bench,"branch"),
			map.make_room_exit("camp_chimney",Vector2(6080,916),"right",chimney,"main")]],
		[chimney,"鸣风井","白练悬在谷底之上","从井底起跳搭风上脊；贴雪走可直接通过",Rect2(6080,-180,850,1340),[
			map.make_room_exit("chimney_camp",Vector2(6080,916),"left",shelter,"main"),map.make_room_exit("chimney_balloon",Vector2(6440,376),"up",balloon,"branch"),
			map.make_room_exit("chimney_crest",Vector2(6365,375),"up",crest,"branch"),map.make_room_exit("chimney_ascent",Vector2(6930,959),"right",approach,"main")]],
		[balloon,"探空台","系在崖边的赭红色气球","取下尾签，沿东坡滑回山口",Rect2(6440,-180,1340,740),[
			map.make_room_exit("balloon_crest",Vector2(6440,372),"left",crest,"main"),map.make_room_exit("balloon_chimney",Vector2(6510,381),"down",chimney,"branch"),
			map.make_room_exit("balloon_ascent",Vector2(7770,542),"down",approach,"main")]],
		[approach,"冰斗东坡","外坡尽头的风蚀岩肩","从气球崖下方爬出冰斗",Rect2(6930,-180,870,1340),[
			map.make_room_exit("ascent_chimney",Vector2(6930,959),"left",chimney,"main"),map.make_room_exit("ascent_pass",Vector2(7800,695),"right",pass_id,"main")]],
		[pass_id,"东风鞍口","风廊石门与高地界碑","从内侧解闩可直返工坊；第一锁解除后方可过境",Rect2(7800,-180,900,1340),[
			map.make_room_exit("pass_ascent",Vector2(7800,695),"left",approach,"main"),map.make_room_exit("pass_mouth",Vector2(8140,653),"left",mouth,"shortcut","",RETURN_FLAG),
			map.make_room_exit("pass_highland",Vector2(8480,650),"right","blizzard_highlands","portal","","boss1_defeated")]]]
	for row: Array in specs:
		var r: Rect2 = row[4]
		var left := maxf(2850,r.position.x-560)
		var right := minf(8700,r.end.x+560)
		rooms.append({"id":row[0],"name":row[1],"landmark":row[2],"challenge":row[3],"rect":r,
			"camera":Rect2(left,-180,right-left,1340),"exits":row[5]})

func _landmarks(c: Node2D) -> void:
	for entry in [[3510,710],[8140,653]]:
		var foot := Vector2(entry[0],entry[1])
		c.draw_colored_polygon(PackedVector2Array([foot+Vector2(-66,0),foot+Vector2(-59,-73),foot+Vector2(-33,-104),foot+Vector2(32,-107),foot+Vector2(60,-70),foot+Vector2(65,0)]),Color("#667a7d"))
		c.draw_colored_polygon(PackedVector2Array([foot+Vector2(-34,0),foot+Vector2(-33,-56),foot+Vector2(-15,-77),foot+Vector2(16,-77),foot+Vector2(35,-57),foot+Vector2(35,0)]),Color("#354953"))
		c.draw_polyline(PackedVector2Array([foot+Vector2(-64,-74),foot+Vector2(-32,-107),foot+Vector2(33,-110),foot+Vector2(62,-73)]),SNOW,8,true)
	var base := Vector2(5380,985)
	c.draw_colored_polygon(PackedVector2Array([base+Vector2(-127,0),base+Vector2(-80,-86),base+Vector2(38,-103),base+Vector2(128,0)]),Color("#975e4c"))
	c.draw_colored_polygon(PackedVector2Array([base+Vector2(2,0),base+Vector2(38,-100),base+Vector2(98,0)]),Color("#684e47"))
	c.draw_colored_polygon(PackedVector2Array([base+Vector2(28,0),base+Vector2(41,-67),base+Vector2(72,0)]),Color("#f0bd7e"))
	c.draw_polyline(PackedVector2Array([base+Vector2(-113,-32),base+Vector2(-79,-89),base+Vector2(37,-106),base+Vector2(81,-57)]),SNOW,7,true)
	for dx in [-1,1]:
		c.draw_line(base+Vector2(38,-102),base+Vector2(dx*153,0),TIMBER,2,true)
	for dx in [-73,-43,-13]:
		c.draw_line(base+Vector2(dx,-81),base+Vector2(dx-33,-4),Color("#bf8469"),2,true)
		c.draw_line(base+Vector2(dx-24,-16),base+Vector2(dx-31,-13),TIMBER,2,true)
	c.draw_rect(Rect2(base+Vector2(-105,-18),Vector2(36,16)),TIMBER)
	c.draw_line(base+Vector2(-110,-2),base+Vector2(-64,-2),Color("#cfab83"),3,true)
	# The same vermilion balloon is visible from the lower basin and the ridge.
	var basket := Vector2(7010,365)
	var bag := basket+Vector2(-39,-136)
	c.draw_texture_rect(SONDE,Rect2(bag-Vector2(61,75),Vector2(122,150)),false)
	for side in [-1,1]:
		c.draw_line(bag+Vector2(side*21,51),basket+Vector2(side*11,-9),TIMBER,2,true)
	c.draw_rect(Rect2(basket-Vector2(17,12),Vector2(34,22)),TIMBER)
	for slat in 5:
		c.draw_line(basket+Vector2(-14+slat*6,-10),basket+Vector2(-13+slat*6,8),Color("#b39170"),2,true)
	c.draw_line(basket,Vector2(7090,376),TIMBER,2,true)
	for x: float in [3830,4890,6200,6670,7650,8350]:
		var p := Vector2(x,_valley_y(x))
		c.draw_line(p,p+Vector2(-4,-45),TIMBER,4,true)
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-44),p+Vector2(23,-39),p+Vector2(-2,-29)]),CLOTH)

func _rockwork(c: Node2D) -> void:
	# The off-plane cirque wall is continuous. Glacial arches expose the sky between spurs.
	for data in [[RIDGE_W,[[3980,440],[4680,150]]],[BENCH,[[4505,320]]],
			[RIDGE_M,[[5630,370],[6260,145]]],[RIDGE_E,[[7240,365]]],[CORE,[]]]:
		var ridge: Array = data[0]
		var first: float = ridge[0].x
		var last: float = ridge[-1].x
		var steps := ceili((last-first)/27.0)
		var outline := PackedVector2Array(ridge)
		for i in range(steps,-1,-1):
			var x := lerpf(first,last,float(i)/steps)
			var roof := _height(ridge,x)
			var floor_y := _valley_y(x)+54.0
			var depth := floor_y-roof
			for arch: Array in data[1]:
				var u := (x-float(arch[0]))/float(arch[1])
				if absf(u)<1:
					depth = minf(depth,lerpf(floor_y-roof,82.0,sqrt(1.0-u*u)))
			var taper := smoothstep(0,195,minf(x-first,last-x))
			outline.append(Vector2(x,roof+lerpf(17.0,depth,taper)))
		var uv := PackedVector2Array()
		for p in outline:
			uv.append(p/Vector2(1230,900))
		c.draw_colored_polygon(outline,Color("#a5b8bf"),uv,ROCK)
		c.draw_colored_polygon(outline,Color(0.32,0.43,0.50,0.45))

func _valley_y(x: float) -> float:
	return _height(VALLEY,x)

func _height(edge: Array,x: float) -> float:
	for i in range(1,edge.size()):
		if x<=edge[i].x:
			return remap(x,edge[i-1].x,edge[i].x,edge[i-1].y,edge[i].y)
	return edge[-1].y

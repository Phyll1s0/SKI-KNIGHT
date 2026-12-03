extends Node2D

const MOUTH := preload("res://scripts/systems/WellMouth.gd")
const PLATES := preload("res://assets/generated/backgrounds/mountain_wells.webp")
const ROCK := preload("res://assets/generated/terrain/back_mountain_schist.webp")
const WIDTH := 1880
# The cutaways share the rescue galleries' sheltered depth plane, not their doors.
# Ports: floor index, outdoor room, outdoor sole, indoor sole.
const ROUTES := {
	"BlizzardHighlands": {
		"mark":MOUTH.Mark.VANE, "key":"vane", "origin":Vector2(2020,-1680),
		"cache":Vector2(1130,382.5),
		"names":["风车底仓","回风叶道","帆轴天窗"], "landmark":"赭色六叶风轮",
		"ports":[[0,"gauge_basin",Vector2(5740,985),Vector2(200,951)],
			[2,"gauge_traverse",Vector2(5350,483.26),Vector2(1480,351)]],
		"bed":[Vector2(0,951),Vector2(270,951),Vector2(810,988),Vector2(1420,960),Vector2(WIDTH,960)],
		"ledges":[[Vector2(320,620),Vector2(760,658),Vector2(1230,700),Vector2(1680,700)],
			[Vector2(380,530),Vector2(825,433),Vector2(1320,351),Vector2(1700,351)]],
		"turns":[[Vector2(1440,960),Vector2(1440,700)],[Vector2(400,627),Vector2(400,526)]]
	},
	"IceCave": {
		"mark":MOUTH.Mark.ICE, "key":"prism", "origin":Vector2(320,-1680),
		"cache":Vector2(615,377.4),
		"names":["青晶潭","悬瀑腰洞","三晶天井"], "landmark":"三棱蓝晶与冰瀑",
		"ports":[[0,"buried_river",Vector2(1410,1553.54),Vector2(1680,948)],
			[1,"inspection_walk",Vector2(2370,1356.33),Vector2(965,676)],
			[2,"black_square_maze",Vector2(1870,322),Vector2(260,342)]],
		"bed":[Vector2(0,980),Vector2(520,980),Vector2(970,1000),Vector2(1520,948),Vector2(WIDTH,948)],
		"ledges":[[Vector2(376,722),Vector2(710,706),Vector2(965,676),Vector2(1410,624),Vector2(1690,624)],
			[Vector2(120,342),Vector2(400,342),Vector2(880,421),Vector2(1290,511),Vector2(1550,530)]],
		"turns":[[Vector2(445,980),Vector2(386,722)],[Vector2(1490,624),Vector2(1490,526)]],
		"runout":[Vector2(1740,322),Vector2(1930,322),Vector2(2070,356),Vector2(2170,428)]
	},
	"SnowyPeak": {
		"mark":MOUTH.Mark.MOON, "key":"lune", "origin":Vector2(3600,-1680),
		"cache":Vector2(1330,362.5),
		"names":["藏月门","星仪回廊","月弧天台"], "landmark":"镂空的铜月与天窗",
		"ports":[[0,"pilgrimage_ridge",Vector2(902,822),Vector2(190,959)],
			[2,"crown_steps",Vector2(1680,346),Vector2(1660,324)]],
		"bed":[Vector2(0,959),Vector2(340,959),Vector2(870,998),Vector2(1180,975),Vector2(WIDTH,946)],
		"ledges":[[Vector2(1050,895),Vector2(1330,832),Vector2(1530,751),Vector2(1740,751)],
			[Vector2(365,547),Vector2(710,570),Vector2(1130,622),Vector2(1460,665),Vector2(1600,670)],
			[Vector2(445,456),Vector2(750,426),Vector2(1000,416)],
			[Vector2(1104,407),Vector2(1410,347),Vector2(1570,324),Vector2(1790,324)]],
		"turns":[[Vector2(1530,751),Vector2(1530,668)],[Vector2(493,556),Vector2(493,451)]],
		"runout":[Vector2(1260,475),Vector2(1410,414),Vector2(1530,357),Vector2(1570,346),Vector2(1780,346),Vector2(1860,362),Vector2(1980,391),Vector2(2140,458),Vector2(2260,532),Vector2(2310,558)]
	}
}

var route: Dictionary
var rider: CharacterBody2D
var plate: Sprite2D
var turn_marks: Node2D
var clock := 0.0

func build(map: Node2D, rooms: Array[Dictionary], design: Dictionary) -> void:
	route = design
	position = route.origin
	rider = map.get_node("Player")
	_background()
	var shell := PackedVector2Array(route.bed)
	shell.append_array(PackedVector2Array([Vector2(WIDTH,1410),Vector2(0,1410)]))
	_mass("Bed",shell)
	for x in [0,WIDTH-18]:
		_mass("Wall",PackedVector2Array([Vector2(x,-50),Vector2(x+18,-50),Vector2(x+18,1230),Vector2(x,1230)]))
	for pts: Array in route.ledges:
		_shelf(pts)
	if route.has("runout"):
		_shelf(route.runout, -position)
		var arch := Node2D.new()
		arch.position = -position
		arch.z_index = -6
		arch.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		arch.draw.connect(_draw_buttress.bind(arch))
		add_child(arch)
	if route.mark == MOUTH.Mark.ICE:
		var lift = preload("res://scenes/systems/CableCar.tscn").instantiate()
		lift.name = "GlacierLift"
		lift.position = Vector2(445,992)
		lift.travel_offset = Vector2(348,732) - lift.position
		lift.pass_from_below = true
		lift.speed = 126
		lift.wait_time = 2.1
		add_child(lift)
	elif route.mark == MOUTH.Mark.VANE:
		var wind = preload("res://scenes/systems/WindColumn.tscn").instantiate()
		wind.position = Vector2(1440,868)
		wind.scale = Vector2(1.95,0.74)
		wind.lift_speed = -407
		add_child(wind)
	turn_marks = Node2D.new()
	turn_marks.z_index = -2
	turn_marks.draw.connect(_draw_turns)
	add_child(turn_marks)
	var cache = preload("res://scenes/systems/HiddenCache.tscn").instantiate()
	cache.name = "RefitCache"
	cache.cache_id = "well_%s_part" % route.key
	cache.position = route.cache + Vector2.UP * 21
	cache.cache_title = route.names[2]
	cache.cache_description = ["风帆的银线，仍带着余温。", "冰瀑磨亮了这一片晶石。", "月光下，旧雪服的银衬依然完好。"][route.mark]
	cache.gold_reward = 10
	cache.interaction_radius = 76
	cache.contributes_to_trail = false
	add_child(cache)
	_register_rooms(map,rooms)

func _register_rooms(map: Node2D, rooms: Array[Dictionary]) -> void:
	var prefix := "rescue_" + String(route.key) + "_"
	var camera := Rect2(position, Vector2(WIDTH,1270))
	var cuts := [706,500] if route.mark==MOUTH.Mark.MOON else [751,539]
	var limits := [1270,cuts[0],cuts[1],0]
	for i in 3:
		var id := prefix + str(i)
		var box := Rect2(position + Vector2(0,limits[i+1]),Vector2(WIDTH,limits[i]-limits[i+1]))
		var exits := []
		if i>0:
			exits.append(map.make_room_exit(id+"_down",position+route.turns[i-1][1],"down",prefix+str(i-1),"branch"))
		if i<2:
			exits.append(map.make_room_exit(id+"_up",position+route.turns[i][0],"up",prefix+str(i+1),"branch"))
		rooms.append({"id":id,"name":route.names[i],"rect":box,"camera":camera,
			"show_title":false,"landmark":route.landmark,"exits":exits})
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	if map.is_inside_tree():
		survey.collect(map,[])
	for port: Array in route.ports:
		var level := str(port[0])
		var outside := _mouth("Trail"+level,port[2]-position)
		var inside := _mouth("Well"+level,port[3])
		for mouth in [inside,outside]:
			mouth.global_position.y = survey.nearest_floor(mouth.global_position,32)
			mouth.sill = survey.threshold(mouth.global_position,mouth.width()*0.5)
		outside.peer = inside
		inside.peer = outside
		for room in rooms:
			var entering: bool = room.id==port[1]
			if not entering and room.id!=prefix+level:
				continue
			var door := outside if entering else inside
			var goal: String = prefix+level if entering else port[1]
			var edge: Dictionary = map.make_room_exit(room.id+"_to_"+goal,door.global_position,
				"up" if entering else "down",goal,"branch")
			edge.passage_peer = door.peer.global_position
			room.exits.append(edge)

func _mouth(id: String, at: Vector2) -> Area2D:
	var door := MOUTH.new()
	door.name = id
	door.position = at
	door.rider = rider
	door.mark = route.mark
	var label := Label.new()
	label.name = "PromptLabel"
	door.add_child(label)
	add_child(door)
	return door

func _background() -> void:
	plate = Sprite2D.new()
	var strip := AtlasTexture.new()
	strip.atlas = PLATES
	var height := PLATES.get_height()/3.0
	strip.region = Rect2(1,height*route.mark+3,PLATES.get_width()-2,height-6)
	strip.filter_clip = true
	plate.texture = strip
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate.z_index = -8
	plate.position = Vector2(WIDTH*0.5,635)
	add_child(plate)

func _process(dt: float) -> void:
	if not is_instance_valid(rider):
		return
	var at := to_local(rider.global_position)
	if at.y<0 or at.y>1270 or at.x<0 or at.x>WIDTH:
		return
	var cam := rider.get_node("Camera2D") as Camera2D
	var center := to_local(cam.get_screen_center_position())
	var span := get_viewport_rect().size / cam.zoom
	var size := Vector2(maxf(1660,span.x+460),maxf(670,span.y+175))
	plate.scale = size / plate.texture.get_size()
	plate.position = center + (Vector2(WIDTH*0.5,630)-center)*Vector2(0.43,0.12)
	clock += dt
	turn_marks.queue_redraw()

func _mass(id: String, poly: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = poly
	body.add_child(col)
	add_child(body)
	if id=="Bed":
		_paint(body,poly,PackedVector2Array(route.bed))

func _shelf(points: Array, offset := Vector2.ZERO) -> void:
	var body := StaticBody2D.new()
	body.position = offset
	body.name = "UpperRunout" if offset!=Vector2.ZERO else "SnowLedge"
	add_child(body)
	var top := PackedVector2Array(points)
	for i in range(1,top.size()):
		var a := top[i-1]
		var b := top[i]
		var col := CollisionPolygon2D.new()
		col.one_way_collision = true
		col.polygon = PackedVector2Array([a,b,b+Vector2.DOWN*14,a+Vector2.DOWN*14])
		body.add_child(col)
	var shell := top.duplicate()
	for i in range(top.size()-1,0,-1):
		shell.append(top[i]+Vector2.DOWN*18)
		shell.append(top[i].lerp(top[i-1],0.54)+Vector2.DOWN*(55+12*(i%3)))
	shell.append(top[0]+Vector2.DOWN*15)
	_paint(body,shell,top)

func _paint(body: Node2D, shell: PackedVector2Array, top: PackedVector2Array) -> void:
	body.z_index = -3
	body.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	body.draw.connect(_draw_ledge.bind(body,shell,top))

func _draw_ledge(c: Node2D, shell: PackedVector2Array, top: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	for p in shell:
		uv.append(p/Vector2(692,461))
	var slate: Color = MOUTH.SLATE[route.mark]
	c.draw_colored_polygon(shell,Color.WHITE,uv,ROCK)
	c.draw_colored_polygon(shell,Color(slate.darkened(0.27),0.61))
	for i in range(1,top.size()):
		var a := top[i-1]
		var b := top[i]
		var center := a.lerp(b,0.47)
		c.draw_colored_polygon(PackedVector2Array([a,b,center+Vector2.DOWN*54]),Color(slate,0.47))
		if route.mark==MOUTH.Mark.ICE:
			for j in 6:
				var root := a.lerp(b,0.29+j*0.061)+Vector2.DOWN*9
				c.draw_colored_polygon(PackedVector2Array([root-Vector2(6,0),root+Vector2(5,0),
					root+Vector2(3,15+27*absf(sin(root.x)))]),Color("#69abc5"))
		elif route.mark==MOUTH.Mark.MOON:
			c.draw_line(a+Vector2.DOWN*15,b+Vector2.DOWN*15,Color("#c0956a"),2,true)
		var crust := PackedVector2Array([a,b,b+Vector2.DOWN*8,center+Vector2.DOWN*14,a+Vector2.DOWN*8])
		c.draw_colored_polygon(crust,Color("#aac9d3"))
	c.draw_polyline(top,Color("#f5faff"),4.2,true)

func _draw_buttress(c: Node2D) -> void:
	# Behind both ski lines. Keep a clear arch of daylight over the lower trail.
	var mass := PackedVector2Array(route.runout)
	var underside := PackedVector2Array([Vector2(2185,682),Vector2(2080,697),Vector2(2034,551),
		Vector2(1970,487),Vector2(1890,478),Vector2(1840,506),Vector2(1780,622),
		Vector2(1760,763),Vector2(1570,802),Vector2(1540,524),Vector2(1470,487),
		Vector2(1400,495),Vector2(1340,528),Vector2(1260,518)])
	if route.mark==MOUTH.Mark.ICE:
		underside = PackedVector2Array([Vector2(2070,491),Vector2(2000,420),Vector2(1940,400),
			Vector2(1882,438),Vector2(1860,496),Vector2(1770,496)])
	mass.append_array(underside)
	var uv := PackedVector2Array()
	for p in mass: uv.append(p/Vector2(420,566))
	c.draw_colored_polygon(mass,Color("#a5afc5"),uv,ROCK)
	c.draw_colored_polygon(mass,Color("#394261a1"))
	c.draw_polyline(underside,Color("#525772"),5,true)
	if route.mark==MOUTH.Mark.MOON:
		for x in [1610,1690]:
			c.draw_line(Vector2(x,406),Vector2(x-13,751),Color("#34394f"),22,true)
			c.draw_line(Vector2(x+12,406),Vector2(x-1,751),Color("#a88b78"),2,true)

func _draw_turns() -> void:
	for pair: Array in route.turns:
		var base: Vector2 = pair[0]
		var end: Vector2 = pair[1]
		var side := 1 if base.x>WIDTH/2 else -1
		var foot := base+Vector2(47*side,0)
		turn_marks.draw_line(foot,foot+Vector2.UP*53,Color("#624f46"),5,true)
		MOUTH.emblem(turn_marks,foot+Vector2.UP*55,route.mark,0.84,clock)
		for j in 5:
			var t := fmod(clock*0.56+j*0.2,1.0)
			var p := base.lerp(end,t)+Vector2(10*sin(8*t),-10)
			var color: Color = MOUTH.LIGHT[route.mark]
			turn_marks.draw_line(p,p+Vector2.UP*6,Color(color,sin(t*PI)),2.5,true)
	if route.mark==MOUTH.Mark.ICE:
		turn_marks.draw_line(Vector2(445,956),Vector2(348,677),Color("#6da8ba"),4,true)

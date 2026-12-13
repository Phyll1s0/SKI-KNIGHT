extends Node2D

const SnowCrossing := preload("res://scripts/systems/SnowCrossing.gd")
const MOUTH := preload("res://scripts/systems/WellMouth.gd")
const PLATES := preload("res://assets/generated/backgrounds/mountain_wells.webp")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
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
			[Vector2(380,505),Vector2(825,433),Vector2(1320,351),Vector2(1700,351)]],
		"turns":[[Vector2(1440,960),Vector2(1440,700)],[Vector2(400,627),Vector2(400,502)]]
	},
	"IceCave": {
		"mark":MOUTH.Mark.ICE, "key":"prism", "origin":Vector2(320,-1680),
		"cache":Vector2(615,377.4),
		"names":["青晶潭","悬瀑腰洞","三晶天井"], "landmark":"三棱蓝晶与冰瀑",
		"ports":[[0,"buried_river",Vector2(1410,1553.54),Vector2(1680,948)],
			[1,"inspection_walk",Vector2(2370,1277),Vector2(965,676)],
			[2,"black_square_maze",Vector2(1870,322),Vector2(260,342)]],
		"bed":[Vector2(0,980),Vector2(520,980),Vector2(970,1000),Vector2(1520,948),Vector2(WIDTH,948)],
		"ledges":[[Vector2(376,722),Vector2(710,706),Vector2(965,676),Vector2(1410,624),Vector2(1690,624)],
			[Vector2(120,342),Vector2(400,342),Vector2(880,421),Vector2(1290,511),Vector2(1550,530)]],
		"turns":[[Vector2(445,980),Vector2(386,722)],[Vector2(1490,624),Vector2(1490,526)]],
		"runout":[Vector2(1740,322),Vector2(1930,322),Vector2(2070,356),Vector2(2170,428)]
	},
	"SnowyPeak": {
		"mark":MOUTH.Mark.MOON, "key":"lune", "origin":Vector2(3600,-1680),
		"cache":Vector2(1330,362.5), "supply":Vector2(1110,624),
		"names":["藏月门","星仪回廊","月弧天台"], "landmark":"镂空的铜月与天窗",
		"ports":[[0,"pilgrimage_ridge",Vector2(902,822),Vector2(190,959)],
			[2,"crown_steps",Vector2(1680,346),Vector2(1660,324)]],
		"bed":[Vector2(0,959),Vector2(340,959),Vector2(870,998),Vector2(1180,975),Vector2(WIDTH,946)],
		"ledges":[[Vector2(1050,895),Vector2(1330,832),Vector2(1530,785),Vector2(1740,785)],
			[Vector2(365,547),Vector2(710,570),Vector2(1130,622),Vector2(1460,665),Vector2(1720,665)],
			[Vector2(445,434),Vector2(750,426),Vector2(1000,416)],
			[Vector2(1104,407),Vector2(1410,347),Vector2(1570,324),Vector2(1790,324)]],
		"turns":[[Vector2(1530,785),Vector2(1530,665)],[Vector2(493,556),Vector2(493,433)]],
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
	_support_galleries()
	if route.has("runout"):
		var runout := _shelf(route.runout, -position)
		_support_runout(map,runout)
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
	_seat_turn_marks()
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
	if route.has("supply"):
		var supply := preload("res://scenes/systems/SupplyPoint.tscn").instantiate()
		supply.name = "GallerySupply"
		supply.position = route.supply
		supply.display_name = route.names[1] + "补给点"
		supply.cooldown_seconds = 18.0
		add_child(supply)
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
		var sole: Vector2 = port[2]
		if port[1] == "inspection_walk":
			var walk: SnowCrossing = map.get_node("UnderIceWorks/EastGallery")
			var local := walk.to_local(map.to_global(sole))
			sole.y = map.to_local(walk.to_global(Vector2(local.x, walk.surface_y(local.x)))).y
		var outside := _mouth("Trail"+level,sole-position)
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

func _shelf(points: Array, offset := Vector2.ZERO) -> StaticBody2D:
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
	var outside := offset != Vector2.ZERO
	var lip := 4.0 if outside else 15.0
	var shell := top.duplicate()
	# Vary the undercut independently of the collision segments.
	for i in range(top.size()-1,0,-1):
		var steps := ceili((top[i].x-top[i-1].x)/18.0)
		for k in steps:
			var p := top[i].lerp(top[i-1],float(k)/steps)
			var width := smoothstep(0,65 if outside else 105,minf(p.x-top[0].x,top[-1].x-p.x))
			var depth := lip+width*(30+12*sin(p.x*0.025)+6*sin(p.x*0.12))
			shell.append(p+Vector2.DOWN*depth)
	shell.append(top[0]+Vector2.DOWN*lip)
	_paint(body,shell,top)
	return body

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
	c.draw_colored_polygon(shell,Color(slate.darkened(0.22),0.44))
	var tint: Color = [Color("#f5e7da"), Color("#bce5ff"), Color("#ffe6d7")][route.mark]
	preload("res://scripts/systems/Firn.gd").crest(c,top,41.0,tint,true)

func _support_galleries() -> void:
	var bed := PackedVector2Array(route.bed)
	var lower := PackedVector2Array(route.ledges[0])
	var upper := PackedVector2Array(route.ledges[1])
	match route.mark:
		MOUTH.Mark.VANE:
			Span.span(self, Span.TRESTLE, lower.slice(0,2), bed)
			Span.span(self, Span.TRESTLE, lower.slice(1), bed, -5, true)
			Span.span(self, Span.TRESTLE, upper.slice(0,2), lower, -5, true)
			Span.span(self, Span.TRESTLE, upper.slice(1), lower)
		MOUTH.Mark.ICE:
			Span.span(self, Span.PRISM, lower, bed)
			Span.span(self, Span.PRISM, upper, lower, -5, true)
		MOUTH.Mark.MOON:
			Span.span(self, Span.GRANITE, lower, bed)
			# The east pier rests on the rising spur; the west pier on the lakebed.
			var landing := bed.slice(0,3)
			landing.append_array(lower)
			Span.span(self, Span.MOON, upper, landing)
			for i in [2,3]:
				Span.span(self, Span.MASONRY, PackedVector2Array(route.ledges[i]), upper, -5, i==3)

# The runout is outside the cave. Its local coordinates match the outdoor
# trails, so the piers can follow the real snowbed without adding collision.
func _support_runout(map: Node2D, runout: StaticBody2D) -> void:
	var edge := PackedVector2Array(route.runout)
	if route.mark == MOUTH.Mark.ICE:
		var lower: SnowCrossing = map.get_node("MeltGalleryEast")
		Span.span(runout, Span.PRISM, edge, lower.transform * lower.profile, -3)
	else:
		var spine: CollisionPolygon2D = map.get_node("SummitSpine/Profile")
		var bed := spine.polygon.slice(0,-2)
		const Contour := preload("res://scripts/systems/RidgeContour.gd")
		var roof := edge.slice(0,-3)
		var center: Vector2 = route.ports[-1][2]
		var end := center.x * 2.0 - edge[0].x
		roof.append(Vector2(end, Contour.height_at(edge,end)))
		Span.span(runout, Span.MOON, roof, bed, -3)
		# The right arch gives way to rock where the two trails merge.
		var bank := Node2D.new()
		bank.z_index = -4
		runout.add_child(bank)
		bank.draw.connect(Contour.draw_wall.bind(bank, edge.slice(-4), bed,
			Contour.Stone.WIND, Color("#98a6c5"), Rect2(1810,359,530,347)))

var _turn_feet := PackedVector2Array()

func _seat_turn_marks() -> void:
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	var floors: Array = route.ledges.slice(0,2) if route.mark == MOUTH.Mark.MOON else [route.bed, route.ledges[0]]
	for i in route.turns.size():
		var base: Vector2 = route.turns[i][0]
		var x := base.x + (47 if base.x>WIDTH/2 else -47)
		_turn_feet.append(Vector2(x,Contour.height_at(PackedVector2Array(floors[i]),x)))

func _draw_turns() -> void:
	for i in route.turns.size():
		var base: Vector2 = route.turns[i][0]
		var end: Vector2 = route.turns[i][1]
		var foot := _turn_feet[i]
		turn_marks.draw_line(foot,foot+Vector2.UP*53,Color("#624f46"),5,true)
		MOUTH.emblem(turn_marks,foot+Vector2.UP*55,route.mark,0.84,clock)
		for j in 5:
			var t := fmod(clock*0.56+j*0.2,1.0)
			var p := base.lerp(end,t)+Vector2(10*sin(8*t),-10)
			var color: Color = MOUTH.LIGHT[route.mark]
			turn_marks.draw_line(p,p+Vector2.UP*6,Color(color,sin(t*PI)),2.5,true)

extends Node2D

const BRIDGE := preload("res://scripts/systems/SnowCrossing.gd")
const CACHE := preload("res://scenes/systems/HiddenCache.tscn")
const LIFT := preload("res://scenes/systems/CableCar.tscn")
const ROCK := preload("res://assets/generated/terrain/back_mountain_schist.webp")
const GALLERIES := preload("res://assets/generated/backgrounds/back_mountain_galleries.webp")
const PLATE_ROW := {"mail":0,"thaw":1,"sail":2,"echo":3,"crown":4}
const ROUTES := {
	"mail":{"names":["炭窑背道","烘袋斜廊"],"mark":"烟道下的红砖烘床","tint":Color("#9e7963"),
		"bed":[Vector2(0,566),Vector2(385,580),Vector2(740,646),Vector2(1110,665),Vector2(1460,565),Vector2(1700,554)],
		"decks":[[Vector2(310,528),Vector2(550,495),Vector2(890,438),Vector2(1100,436)]],
		"prize":Vector2(987,437),"item":"熏黑的邮戳","desc":"旧邮袋烘干以后，先在背面盖一道煤印，才放行下一班。"},
	"thaw":{"names":["蓝冰背槽","融水量台"],"mark":"带水垢的斜行升斗","tint":Color("#6ca0ab"),
		"bed":[Vector2(0,590),Vector2(360,636),Vector2(820,678),Vector2(1230,675),Vector2(1600,615),Vector2(1930,570)],
		"decks":[[Vector2(700,389),Vector2(1020,379),Vector2(1330,395)],[Vector2(1420,495),Vector2(1560,506)]],
		"prize":Vector2(1050,381),"item":"第一枚水尺","desc":"铜片背后的刻度是反的：测的不是水有多深，是冰还要融多少。"},
	"sail":{"names":["背风折廊","收帆横梁"],"mark":"逆着来风绷紧的三幅旧帆","tint":Color("#8c9890"),"reverse":true,
		"bed":[Vector2(0,572),Vector2(300,607),Vector2(735,692),Vector2(1130,686),Vector2(1510,643),Vector2(1900,599),Vector2(2120,595)],
		"decks":[[Vector2(596,414),Vector2(840,413),Vector2(1030,436),Vector2(1320,478),Vector2(1580,535),Vector2(1830,550)]],
		"prize":Vector2(830,413),"item":"收帆梭","desc":"最后一幅帆没有升上桅杆。帆角的磨痕说明，它替伤员挡过整夜的风。"},
	"echo":{"names":["层岩鸣井","第二听音台"],"mark":"上下错开的双层听音架","tint":Color("#778cac"),
		"bed":[Vector2(0,592),Vector2(395,627),Vector2(750,670),Vector2(1130,702),Vector2(1430,686),Vector2(1820,598),Vector2(2040,603)],
		"decks":[[Vector2(290,523),Vector2(520,511),Vector2(760,515)],[Vector2(635,420),Vector2(900,405),Vector2(1250,392)]],
		"prize":Vector2(1130,396),"item":"一对听音叉","desc":"两支音叉高低只差一点。矿工不用看见对面，也能听出是谁在回信。"},
	"crown":{"names":["山背观星隙","缺月栈"],"mark":"断栈上仍朝村庄开的窄窗","tint":Color("#a19b96"),
		"bed":[Vector2(0,564),Vector2(400,587),Vector2(782,640),Vector2(1090,673),Vector2(1470,604),Vector2(1850,543)],
		"decks":[[Vector2(345,515),Vector2(600,488),Vector2(865,450)],[Vector2(966,448),Vector2(1200,438),Vector2(1370,456)]],
		"prize":Vector2(1200,438),"item":"不指王座的星盘","desc":"黄铜圆盘只有一道划线。从缺月栈看去，它正好指着村庄的灯。"}
}

var route: Dictionary
var bed: PackedVector2Array
var material_tint: Color
var station: String
var distant_wall: Sprite2D
var rider: CharacterBody2D

func build(path: Node2D, map: Node2D, rooms: Array[Dictionary], hall: String, loft: String) -> void:
	station = path.design.id
	route = ROUTES[station]
	bed = PackedVector2Array(route.bed)
	material_tint = route.tint
	var width := bed[-1].x
	position = Vector2(0,-1650)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var shell := bed.duplicate()
	shell.append_array(PackedVector2Array([Vector2(width,1100),Vector2(0,1100)]))
	_static_mass("Bedrock",shell)
	for x: float in [0.0,width-12]:
		_static_mass("EndRock",PackedVector2Array([Vector2(x,-180),Vector2(x+12,-180),Vector2(x+12,960),Vector2(x,960)]))
	var view := Sprite2D.new()
	distant_wall = view
	rider = map.get_node("Player")
	var plate := AtlasTexture.new()
	plate.atlas = GALLERIES
	var strip := GALLERIES.get_height()/5.0
	plate.region = Rect2(1,ceilf(PLATE_ROW[station]*strip)+2,GALLERIES.get_width()-2,floorf(strip)-5)
	plate.filter_clip = true
	view.texture = plate
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.position = Vector2(width/2,425)
	view.scale = Vector2(maxf(1490,width*0.76),625)/plate.get_size()
	view.modulate = Color("#c4c9cc")
	view.z_index = -9
	add_child(view)
	var cuts := Node2D.new()
	cuts.z_index = -5
	cuts.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	cuts.draw.connect(_paint_cutaway.bind(cuts,shell))
	add_child(cuts)
	for segment: Array in route.decks:
		var deck := BRIDGE.new()
		deck.position = segment[0]
		for p: Vector2 in segment: deck.profile.append(p-deck.position)
		deck.rope_rail = station in ["thaw","sail","crown"]
		deck.z_index = -1
		add_child(deck)
	if station=="thaw":
		var lift = LIFT.instantiate()
		lift.name = "GaugeBasket"
		lift.position = Vector2(416,_height(416)+10)
		lift.travel_offset = Vector2(682,399)-lift.position
		lift.speed = 124.0
		lift.pass_from_below = true
		lift.wait_time = 2.0
		add_child(lift)
	var prize = CACHE.instantiate()
	prize.name = "Keepsake"
	prize.position = route.prize+Vector2.UP*21
	prize.cache_id = "back_mountain_"+station
	prize.cache_title = route.item
	prize.cache_description = route.desc
	prize.contributes_to_trail = false
	prize.gold_reward = 24
	prize.interaction_radius = 78
	add_child(prize)

	var lower := "rescue_%s_back" % station
	var upper := lower+"_ledge"
	var origin_x := float(path.design.width)*0.23
	var hall_door = path._mouth("DeepMouth",Vector2(origin_x,path._surface(origin_x)),"山腹深处",map)
	var loft_door = path._mouth("LoftMouth",Vector2(float(path.design.width)*0.69,path.design.upper),"夹层背口",map)
	var entry_x := width-110 if route.get("reverse",false) else 110.0
	var exit_x := width-entry_x
	var inner_entry = path._mouth("RearEntry",position+Vector2(entry_x,_height(entry_x)),"回前廊",map)
	var inner_exit = path._mouth("RearExit",position+Vector2(exit_x,_height(exit_x)),"上夹层",map)
	hall_door.other = inner_entry
	inner_entry.other = hall_door
	loft_door.other = inner_exit
	inner_exit.other = loft_door
	var to_low := _exit(map,hall,lower,hall_door,inner_entry)
	var to_high := _exit(map,loft,lower,loft_door,inner_exit)
	for room in rooms:
		if room.id==hall: room.exits.append(to_low)
		if room.id==loft: room.exits.append(to_high)
	var deck_region := Rect2(global_position+route.prize-Vector2(185,170),Vector2(370,205))
	var camera := Rect2(global_position,Vector2(width,1000))
	rooms.append({"id":lower,"name":route.names[0],"landmark":route.mark,"rect":camera,"camera":camera,"challenge":"沿山腹换到夹层，或寻路上架",
		"exits":[_exit(map,lower,hall,inner_entry,hall_door),_exit(map,lower,loft,inner_exit,loft_door),
		map.make_room_exit(lower+"_up",global_position+route.prize+Vector2.DOWN*115,"up",upper,"branch")]})
	rooms.append({"id":upper,"name":route.names[1],"landmark":route.item,"rect":deck_region,"camera":camera,"challenge":"取走旧物，再落回底道",
		"challenge_flag":prize.cache_id,"exits":[map.make_room_exit(upper+"_down",global_position+route.prize,"down",lower,"branch")]})

func _exit(map: Node, from: String, to: String, here: Node2D, there: Node2D) -> Dictionary:
	var edge: Dictionary = map.make_room_exit(from+"_to_"+to,here.global_position,"up" if here.global_position.y>there.global_position.y else "down",to,"branch")
	edge.passage_peer = there.global_position
	return edge

func _process(_dt: float) -> void:
	if not is_instance_valid(rider) or not is_instance_valid(distant_wall):
		return
	var p := to_local(rider.global_position)
	if p.y < 0 or p.y > 1000: return
	var middle := bed[-1].x*0.5
	distant_wall.position.x = middle + clampf(p.x-middle,-middle,middle)*0.56
	distant_wall.position.y = 420.0 + clampf(p.y-485,-160,270)*0.55

func _height(x: float) -> float:
	for i in range(1,bed.size()):
		if x <= bed[i].x: return remap(x,bed[i-1].x,bed[i].x,bed[i-1].y,bed[i].y)
	return bed[-1].y

func _static_mass(id: String, outline: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = outline
	body.add_child(col)
	add_child(body)

func _paint_cutaway(c: Node2D, shell: PackedVector2Array) -> void:
	var width := bed[-1].x
	var roof := PackedVector2Array([Vector2(0,-30),Vector2(width,-30)])
	for i in range(18,-1,-1):
		var x := width*i/18.0
		roof.append(Vector2(x,226+68*sin(3.6+i*0.73)+21*cos(i*2.4)))
	for outline: PackedVector2Array in [roof,shell]:
		var uv := PackedVector2Array()
		for p in outline: uv.append(p/Vector2(740,640))
		c.draw_colored_polygon(outline,material_tint,uv,ROCK)
		var shade := material_tint.darkened(0.60)
		shade.a = 0.68
		c.draw_colored_polygon(outline,shade)
	c.draw_polyline(bed,material_tint.lightened(0.56),4,true)
	for segment: Array in route.decks:
		for p: Vector2 in segment:
			var h := _height(p.x)
			var inward := -1 if p==segment[-1] else 1
			c.draw_line(p,Vector2(p.x+8,h),material_tint.darkened(0.45),8,true)
			c.draw_line(p+Vector2(0,46),p+Vector2(47*inward,3),material_tint.darkened(0.26),4,true)
			c.draw_line(p+Vector2(-4,10),p+Vector2(6,10),Color("#bb9f83"),3,true)
	var at: Vector2 = route.prize+Vector2.UP*42
	match station:
		"mail":
			for i in 4:
				var chimney := at+Vector2(-115+i*46,-16-i%2*20)
				c.draw_rect(Rect2(chimney,Vector2(30,71)),Color("#7a5547"))
				c.draw_rect(Rect2(chimney+Vector2(5,10),Vector2(20,28)),Color("#d59b66"))
				c.draw_rect(Rect2(chimney+Vector2(-3,-4),Vector2(36,6)),Color("#a58a71"))
				for j in 4: c.draw_line(chimney+Vector2(0,42+j*7),chimney+Vector2(29,42+j*7),Color("#634c45"),1.3,true)
		"thaw":
			for i in 3:
				var base := at+Vector2(-85+i*55,50)
				c.draw_line(base,base+Vector2.UP*136,Color("#a48c71"),5,true)
				for j in 9: c.draw_line(base+Vector2.UP*14*j,base+Vector2(9,-14*j),Color("#d9d8bd"),2,true)
		"sail":
			for i in 3:
				var tip := at+Vector2(-115+i*82,-94+i*8)
				c.draw_line(tip,tip+Vector2.DOWN*144,Color("#695d52"),5,true)
				var cloth := PackedVector2Array([tip,tip+Vector2(-17,31),tip+Vector2(-42,61),tip+Vector2(-64,79),tip+Vector2(-28,69),tip+Vector2(-6,58)])
				var dye := Color("#ad826d").darkened(i*0.09)
				c.draw_polygon(cloth,PackedColorArray([dye.lightened(0.2),dye,dye.darkened(0.12),dye.lightened(0.22),dye.darkened(0.18),dye]))
				c.draw_polyline(cloth,Color("#d6b69a"),1.4,true)
				c.draw_line(tip+Vector2(-18,34),tip+Vector2(-5,37),Color("#94715f"),1.2,true)
				c.draw_line(cloth[3],tip+Vector2(-85,111),Color("#b6ad99"),1.5,true)
		"echo":
			for i in 5:
				var top := at+Vector2(-74+i*31,-122)
				c.draw_line(top,top+Vector2.DOWN*36,Color("#b49c83"),2,true)
				c.draw_line(top+Vector2.DOWN*36,top+Vector2.DOWN*(65+i*11),Color("#b0c9cb"),6,true)
		"crown":
			c.draw_circle(at+Vector2.UP*30,55,Color("#162b37"),true,-1,true)
			c.draw_arc(at+Vector2.UP*30,55,0,TAU,44,Color("#d6b68c"),4,true)
			var hub := at+Vector2.UP*30
			c.draw_line(hub+Vector2(-33,49),hub+Vector2(-44,76),Color("#907b64"),5,true)
			c.draw_line(hub+Vector2(34,49),hub+Vector2(45,76),Color("#907b64"),5,true)
			for i in 36:
				var ray := Vector2.from_angle(i*TAU/36.0)
				c.draw_line(hub+ray*48,hub+ray*52,Color("#ba9d7c"),1.2,true)
			c.draw_line(hub-Vector2(22,33),hub+Vector2(22,33),Color("#d0a879"),2,true)
			for i in 8:
				var star := at+Vector2.UP*30+Vector2.from_angle(i*2.4)*(12+i*4)
				c.draw_circle(star,2,Color("#e1e7d8"))

extends Node2D

const BRIDGE := preload("res://scripts/systems/SnowCrossing.gd")
const CACHE := preload("res://scenes/systems/HiddenCache.tscn")
const LIFT := preload("res://scenes/systems/CableCar.tscn")
const Exposure := preload("res://scripts/systems/AlpineExposure.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const GALLERIES := preload("res://assets/generated/backgrounds/back_mountain_galleries.webp")
const PLATE_ROW := {"mail":0,"thaw":1,"sail":2,"echo":3,"crown":4}
const ROUTES := {
	"mail":{"names":["炭窑背道","烘袋斜廊"],"mark":"烟道下的红砖烘床","tint":Color("#9e7963"),
		"bed":[Vector2(0,566),Vector2(385,580),Vector2(740,646),Vector2(1110,665),Vector2(1460,565),Vector2(1700,554)],
		"field":{"kind":Patch.POWDER,"x":890,"width":640},
		"decks":[[Vector2(310,528),Vector2(550,495),Vector2(890,438),Vector2(1100,436)]],
		"prize":Vector2(987,437)},
	"thaw":{"names":["蓝冰背槽","融水量台"],"mark":"带水垢的斜行升斗","tint":Color("#6ca0ab"),
		# Level snow at the basket and east door lets a beginner turn back
		# after overshooting, without sliding straight into the frozen basin.
		"bed":[Vector2(0,590),Vector2(270,624.5),Vector2(350,641),Vector2(510,641),
			Vector2(820,678),Vector2(1230,675),Vector2(1600,615),Vector2(1750,585),Vector2(1930,585)],
		"field":{"kind":Patch.ICE,"x":1120,"width":640},
		"decks":[[Vector2(700,389),Vector2(1020,379),Vector2(1330,395)],[Vector2(1420,495),Vector2(1560,506)]],
		"prize":Vector2(1050,381)},
	"sail":{"names":["背风折廊","收帆横梁"],"mark":"岩檐下卷起的旧挡风布","tint":Color("#8c9890"),"reverse":true,
		"bed":[Vector2(0,572),Vector2(300,607),Vector2(735,692),Vector2(1130,686),Vector2(1510,643),Vector2(1900,599),Vector2(2120,595)],
		"field":{"kind":Patch.SCREE,"x":1030,"width":660},
		"decks":[[Vector2(596,414),Vector2(840,413),Vector2(1030,436),Vector2(1320,478),Vector2(1580,535),Vector2(1830,550)]],
		"prize":Vector2(830,413)},
	"echo":{"names":["层岩鸣井","第二听音台"],"mark":"上下错开的双层听音架","tint":Color("#778cac"),
		# The blue floor ends before the listening bell, leaving snow to stop on.
		"field":{"kind":Patch.ICE,"x":652.5,"width":565},
		"bed":[Vector2(0,592),Vector2(395,627),Vector2(750,670),Vector2(1130,702),Vector2(1430,686),Vector2(1820,598),Vector2(2040,603)],
		"decks":[[Vector2(290,523),Vector2(520,511),Vector2(760,515)],[Vector2(635,420),Vector2(900,405),Vector2(1250,392)]],
		"prize":Vector2(1130,396)},
	"crown":{"names":["山背观星隙","缺月栈"],"mark":"断栈上仍朝村庄开的窄窗","tint":Color("#a19b96"),
		"field":{"kind":Patch.ICE,"x":950,"width":1060},
		"bed":[Vector2(0,564),Vector2(400,587),Vector2(782,640),Vector2(1090,673),Vector2(1470,604),Vector2(1850,543)],
		"decks":[[Vector2(345,515),Vector2(600,488),Vector2(865,450)],[Vector2(966,448),Vector2(1200,438),Vector2(1370,456)]],
		"prize":Vector2(1200,438)}
}

var route: Dictionary
var bed: PackedVector2Array
var material_tint: Color
var station: String
var distant_wall: Sprite2D
const WORKS := preload("res://scripts/systems/RescueWorks.gd")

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
	var plate := AtlasTexture.new()
	plate.atlas = GALLERIES
	var strip := GALLERIES.get_height()/5.0
	var region := Rect2(1,ceilf(PLATE_ROW[station]*strip)+2,GALLERIES.get_width()-2,floorf(strip)-5)
	if station == "sail":
		plate.atlas = preload("res://assets/generated/backgrounds/leeward_rock_cut.webp")
		region = Rect2(Vector2.ZERO,plate.atlas.get_size())
	var field := Vector2(width+8,810)
	var crop := Vector2(minf(region.size.x,region.size.y*field.aspect()),minf(region.size.y,region.size.x/field.aspect()))
	plate.region = Rect2(region.get_center()-crop*0.5,crop)
	plate.filter_clip = true
	view.texture = plate
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.position = Vector2(width/2,445)
	view.scale = field/plate.get_size()
	view.modulate = Color("#c4c9cc")
	view.z_index = -9
	add_child(view)
	var cuts := Node2D.new()
	cuts.z_index = -5
	cuts.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var face := Exposure.side_route(map.scene_file_path.get_file().get_basename(), shell, [], -4)
	add_child(face)
	# Only the basin changes underfoot. The two doorways, the basket and
	# the collectible walk above it all keep their ordinary snow.
	var basin: Dictionary = route.field
	preload("res://scripts/systems/SnowStrata.gd").district(face.material, basin.kind)
	var snow := Patch.place(self, map.get_node("Player"), bed, basin.x, basin.width, basin.kind)
	snow.z_index = face.z_index + 1
	cuts.draw.connect(_paint_roof.bind(cuts,face.texture))
	add_child(cuts)
	for segment: Array in route.decks:
		var deck := BRIDGE.new()
		deck.position = segment[0]
		for p: Vector2 in segment: deck.profile.append(p-deck.position)
		deck.rope_rail = station in ["thaw","sail","crown"]
		deck.z_index = -1
		add_child(deck)
		var tile: int = {"mail":Span.POST,"thaw":Span.FOUNDRY,"sail":Span.TIMBER,
			"echo":Span.TRESTLE,"crown":Span.MASONRY}[station]
		var count := maxi(1,roundi((segment.size()-1)/2.5))
		for i in count:
			var a := roundi((segment.size()-1)*float(i)/count)
			var b := roundi((segment.size()-1)*float(i+1)/count)
			var roof := PackedVector2Array(segment.slice(a,b+1))
			var bank := bed
			if station=="echo" and segment==route.decks[1]:
				bank = Span.first_bank(roof,bed,PackedVector2Array(route.decks[0]))
			Span.span(self,tile,roof,bank,-5,i%2==1)
	if station=="thaw":
		var lift = LIFT.instantiate()
		lift.name = "GaugeBasket"
		lift.position = Vector2(416,_height(416)+10)
		lift.travel_offset = Vector2(682,399)-lift.position
		lift.speed = 124.0
		lift.pass_from_below = true
		lift.wait_time = 2.0
		add_child(lift)
	_mount_fixture()
	var prize = CACHE.instantiate()
	prize.name = "Keepsake"
	prize.position = route.prize+Vector2.UP*21
	prize.cache_id = "back_mountain_"+station
	prize.contributes_to_trail = false
	prize.gold_reward = {"mail": 6, "thaw": 9}.get(station, 24)
	prize.interaction_radius = 78
	add_child(prize)
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	if station == "mail":
		Relics.lay(self,"coat_batting","WoolRoll",Vector2(636,481))
	if station == "thaw":
		Relics.lay(self,"coat_copper","CopperSpool",Vector2(1288,393))

	var lower := "rescue_%s_back" % station
	var upper := lower+"_ledge"
	var origin_x := float(path.design.width) * 0.23
	if station == "mail":
		# The sorting ramp used to cross the kiln doorway at head height.
		origin_x = path.get_node("MailChute").position.x - 108.0
	var hall_door = path._mouth("DeepMouth",Vector2(origin_x,path._surface(origin_x)),map)
	var loft_door = path._mouth("LoftMouth",Vector2(float(path.design.width)*0.69,path.design.upper),map)
	var entry_x := width-110 if route.get("reverse",false) else 110.0
	var exit_x := width-entry_x
	var inner_entry = path._mouth("RearEntry",position+Vector2(entry_x,_height(entry_x)),map)
	var inner_exit = path._mouth("RearExit",position+Vector2(exit_x,_height(exit_x)),map)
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
	rooms.append({"id":lower,"hidden":true,"name":route.names[0],"landmark":route.mark,"rect":camera,"camera":camera,
		"exits":[_exit(map,lower,hall,inner_entry,hall_door),_exit(map,lower,loft,inner_exit,loft_door),
		map.make_room_exit(lower+"_up",global_position+route.prize+Vector2.DOWN*115,"up",upper,"branch")]})
	rooms.append({"id":upper,"hidden":true,"name":route.names[1],"landmark":prize.cache_title,"rect":deck_region,"camera":camera,
		"challenge_flag":prize.cache_id,"exits":[map.make_room_exit(upper+"_down",global_position+route.prize,"down",lower,"branch")]})

func _exit(map: Node, from: String, to: String, here: Node2D, there: Node2D) -> Dictionary:
	var edge: Dictionary = map.make_room_exit(from+"_to_"+to,here.global_position,"up" if here.global_position.y>there.global_position.y else "down",to,"branch")
	edge.passage_peer = there.global_position
	return edge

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

func _paint_roof(c: Node2D, wall: Texture2D) -> void:
	var width := bed[-1].x
	var roof := PackedVector2Array([Vector2(0,-30),Vector2(width,-30)])
	for i in range(18,-1,-1):
		var x := width*i/18.0
		roof.append(Vector2(x,226+68*sin(3.6+i*0.73)+21*cos(i*2.4)))
	var uv := PackedVector2Array()
	for p in roof: uv.append(Vector2(p.x/1320.0,0.86-p.y/590.0))
	c.draw_colored_polygon(roof,material_tint,uv,wall)
	var shade := material_tint.darkened(0.65)
	shade.a = 0.65
	c.draw_colored_polygon(roof,shade)

func _mount_fixture() -> void:
	# Leave a clear approach to the collectible; mount the fixture on the same deck.
	var offsets := {"thaw": -209.0, "sail": 207.0, "echo": -187.0}
	if not offsets.has(station): return
	var ledge := PackedVector2Array(route.decks[-1] if station == "echo" else route.decks[0])
	var x: float = route.prize.x + offsets[station]
	for i in range(1, ledge.size()):
		var a := ledge[i-1]
		var b := ledge[i]
		if x < a.x or x > b.x: continue
		var equipment := WORKS.new()
		equipment.station = station
		equipment.z_index = -2
		equipment.position = Vector2(x, remap(x, a.x, b.x, a.y, b.y) + 3.0)
		equipment.rotation = (b-a).angle()
		add_child(equipment)
		return

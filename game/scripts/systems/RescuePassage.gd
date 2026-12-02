extends Node2D

const DATA := preload("res://scripts/systems/RescueRouteData.gd").ROUTES
const DOOR := preload("res://scenes/systems/RescueDoor.tscn")
const NOTE := preload("res://scenes/systems/PaperNote.tscn")
const LIFT := preload("res://scenes/systems/CableCar.tscn")
const BRIDGE := preload("res://scripts/systems/SnowCrossing.gd")
const SURVEY := preload("res://scripts/ui/TerrainSurvey.gd")
const PLATES := {
	"depot":preload("res://assets/generated/backgrounds/rescue_depot.webp"),
	"ice":preload("res://assets/generated/backgrounds/rescue_iceworks.webp"),
	"summit":preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png"),
}
const TOP := -1630.0
var design: Dictionary
var floor_line := PackedVector2Array()

func build(map: Node2D, definitions: Array[Dictionary]) -> void:
	design = DATA[map.scene_file_path.get_file().get_basename()]
	var width := float(design.width)
	position = Vector2(clampf(design.west.x-280.0,0,maxf(0,map.camera_limit_right-width)),TOP)
	var west: Vector2 = design.west
	var east: Vector2 = design.east
	if map.is_inside_tree():
		var survey := SURVEY.new()
		survey.collect(map,[])
		west.y = _closest_surface(survey.runs.get("",[]),west)
		east.y = _closest_surface(survey.runs.get("",[]),east)
	for i in design.floor.size():
		floor_line.append(Vector2(width*i/(design.floor.size()-1), design.floor[i]))
	var shell := floor_line.duplicate()
	shell.append(Vector2(width,1040))
	shell.append(Vector2(0,1040))
	_solid("SnowBed",shell)
	for x: float in [0.0,width-12]:
		_solid("Buttress",PackedVector2Array([Vector2(x,-160),Vector2(x+12,-160),Vector2(x+12,946),Vector2(x,946)]))
	var backdrop := Sprite2D.new()
	backdrop.texture = PLATES[design.plate]
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.position = Vector2(width/2,401)
	backdrop.scale = Vector2(width+64,1120)/backdrop.texture.get_size()
	backdrop.modulate = Color("#bec5c7")
	backdrop.z_index = -8
	add_child(backdrop)

	var upper := float(design.upper)
	var ledge_a := roundf(width*0.45)
	var ledge_b := roundf(width*0.73)
	var landing := Vector2(ledge_a,upper)
	var shelf_end := Vector2(ledge_b,upper)
	var framing := Node2D.new()
	framing.name = "GalleryFrame"
	framing.z_index = -3
	framing.draw.connect(_draw_frame.bind(framing,landing,shelf_end))
	add_child(framing)
	_walkway("WatchGallery",landing,shelf_end,true)
	for edge: Vector2 in [landing,shelf_end]:
		var sign_x := -1.0 if edge == landing else 1.0
		var x := edge.x+sign_x*66
		var depth := _surface(x)-upper
		if depth > 278:
			var middle := upper+depth*0.54
			_walkway("CatchLedge",Vector2(x-69,middle+4),Vector2(x+69,middle),false)
	var works := preload("res://scripts/systems/RescueWorks.gd").new()
	works.name = "Station"
	works.station = design.id
	works.position = landing.lerp(shelf_end,0.77)
	works.z_index = -2
	add_child(works)
	var access_pos := landing
	match design.access:
		"lift":
			var foot := Vector2(ledge_a-170,_surface(ledge_a-170)+19)
			var lift = LIFT.instantiate()
			lift.name = "Basket"
			lift.position = foot
			lift.travel_offset = landing+Vector2(-92,10)-foot
			lift.pass_from_below = true
			lift.speed = 116
			lift.wait_time = 1.8
			add_child(lift)
			access_pos = foot
		"ramp":
			access_pos = Vector2(ledge_a-530,_surface(ledge_a-530)-52)
			_walkway("MailChute",access_pos,landing,false)
		"return_ramp":
			access_pos = Vector2(ledge_b+520,_surface(ledge_b+520)-44)
			_walkway("Foldback",shelf_end,access_pos,false)

	var latch := "rescue_%s_latch" % design.id
	var hall := "rescue_%s_hall" % design.id
	var loft := "rescue_%s_loft" % design.id
	var inner_w := Vector2(110,_surface(110))
	var inner_e := Vector2(width-120,_surface(width-120))
	var ext_w := _mouth("TrailMouth",west-position,design.mark,map)
	var ext_e := _mouth("Shutter",east-position,"旧道侧闩",map,latch)
	var in_w := _mouth("WayBack",inner_w,"回到来路",map)
	var in_e := _mouth("InsideLatch",inner_e,"回到主路",map,latch,true)
	ext_w.other = in_w
	in_w.other = ext_w
	ext_e.other = in_e
	in_e.other = ext_e
	var note = NOTE.instantiate()
	note.name = "Witness"
	note.position = Vector2((ledge_a+ledge_b)*0.5,upper-25)
	note.entry_id = "rescue_%s_record" % design.id
	note.entry_title = design.title
	note.log_source = design.loft
	note.note_text = design.letter
	note.signature_text = "旧救援道 · %s" % design.object
	note.prompt_action_text = "查看%s" % design.object
	add_child(note)

	var camera := Rect2(position+Vector2(0,-70),Vector2(width,1020))
	var loft_rect := Rect2(position+Vector2(ledge_a-22,-60),Vector2(ledge_b-ledge_a+44,upper+72))
	var access_hint: String = {"lift":"搭升斗上夹层","ramp":"跳上矮木槽去投递窗","return_ramp":"从东侧矮搭板折回夹层"}[design.access]
	var hall_exits := [_paired(map.make_room_exit(hall+"_west",position+inner_w,"left",design.rooms[0],"branch"),west),
		_paired(map.make_room_exit(hall+"_east",position+inner_e,"right",design.rooms[1],"shortcut","",latch),east),
		map.make_room_exit(hall+"_up",position+access_pos,"up",loft,"branch")]
	definitions.append({"id":hall,"name":design.hall,"landmark":design.landmark,"rect":Rect2(position+Vector2(0,-100),Vector2(width,1120)),"camera":camera,
		"challenge":"沿底道到东端抬闩；%s" % access_hint,"challenge_flag":latch,"exits":hall_exits})
	definitions.append({"id":loft,"name":design.loft,"landmark":design.object,"rect":loft_rect,"camera":camera,
		"challenge":"读过留下的记录，再落回下层雪道","challenge_flag":StoryLogManager.get_read_flag(note.entry_id),
		"exits":[map.make_room_exit(loft+"_down",position+Vector2(ledge_a+12,upper-20),"down",hall,"branch")]})
	for room in definitions:
		if room.id == design.rooms[0]:
			room.exits.append(_paired(map.make_room_exit(hall+"_in",west,"up",hall,"branch"),position+inner_w))
		if room.id == design.rooms[1]:
			room.exits.append(_paired(map.make_room_exit(hall+"_return",east,"up",hall,"shortcut","",latch),position+inner_e))
	var rear := preload("res://scripts/systems/BackMountain.gd").new()
	rear.name = "BackMountain"
	add_child(rear)
	rear.build(self,map,definitions,hall,loft)

func _paired(exit: Dictionary, other_end: Vector2) -> Dictionary:
	exit["passage_peer"] = other_end
	return exit

func _closest_surface(runs: Array, hint: Vector2) -> float:
	var best := INF
	var height := hint.y
	for run: Array in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		if run[2] or hint.x < minf(a.x,b.x) or hint.x > maxf(a.x,b.x):
			continue
		var y := remap(hint.x,a.x,b.x,a.y,b.y)
		if absf(y-hint.y) < best:
			best = absf(y-hint.y)
			height = y
	return height

func _surface(x: float) -> float:
	for i in range(1,floor_line.size()):
		if x <= floor_line[i].x:
			return remap(x,floor_line[i-1].x,floor_line[i].x,floor_line[i-1].y,floor_line[i].y)
	return floor_line[-1].y

func _mouth(id: String, at: Vector2, caption: String, map: Node2D, flag := "", opens := false) -> Area2D:
	var door = DOOR.instantiate()
	door.name = id
	door.position = at
	door.caption = caption
	door.unlock_flag = flag
	door.opens_from_here = opens
	door.rider = map.get_node("Player")
	door.into_wall = true
	door.depth_marks = 2 if id in ["DeepMouth","LoftMouth","RearEntry","RearExit"] else 1
	door.passage_verb = "深入" if id in ["DeepMouth","LoftMouth"] else ("出洞" if id in ["RearEntry","RearExit","WayBack","InsideLatch"] else "入洞")
	door.stone = Color("#967b66") if design.plate=="depot" else Color("#728d96")
	add_child(door)
	return door

func _solid(id: String, shape: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.name = id
	body.z_index = -1
	var col := CollisionPolygon2D.new()
	col.polygon = shape
	body.add_child(col)
	var face := Polygon2D.new()
	face.polygon = shape
	face.color = Color("#344e5c") if design.plate != "depot" else Color("#524848")
	body.add_child(face)
	add_child(body)

func _walkway(id: String, a: Vector2, b: Vector2, rail: bool) -> void:
	var bridge := BRIDGE.new()
	bridge.name = id
	bridge.position = a
	bridge.profile = PackedVector2Array([Vector2.ZERO,b-a])
	bridge.rope_rail = rail
	bridge.z_index = -1
	add_child(bridge)

func _draw_frame(frame: Node2D, a: Vector2, b: Vector2) -> void:
	var wood := Color("#5c554f")
	var light := Color("#aa9173")
	var peak := a.lerp(b,0.57)+Vector2.UP*207
	var left := a+Vector2(18,-155)
	var right := b+Vector2(-18,-167)
	frame.draw_colored_polygon(PackedVector2Array([left,peak,right,right+Vector2.UP*11,peak+Vector2.UP*14,left+Vector2.UP*10]),wood)
	frame.draw_polyline(PackedVector2Array([left,peak,right]),light,3,true)
	for t: float in [0.035,0.35,0.67,0.965]:
		var post := a.lerp(b,t)
		var root := Vector2(post.x+3,_surface(post.x))
		frame.draw_line(post,root,wood,10,true)
		frame.draw_line(root,root+Vector2(16,0),light,5,true)
		frame.draw_line(post+Vector2(0,61),post+Vector2(52,-1),wood,6,true)
		frame.draw_circle(post+Vector2(1,18),3,light)
	for edge: Vector2 in [left,right]:
		frame.draw_line(edge,Vector2(edge.x,a.y),wood,8,true)
		frame.draw_line(edge+Vector2(1,2),Vector2(edge.x+1,a.y-4),light,2,true)
	frame.draw_line(left.lerp(peak,0.5),Vector2(left.lerp(peak,0.5).x,left.y),wood,4,true)
	frame.draw_line(left,right,wood,5,true)

func _draw() -> void:
	if floor_line.is_empty():
		return
	for i in range(1,floor_line.size()):
		var a := floor_line[i-1]
		var b := floor_line[i]
		draw_polygon(PackedVector2Array([a,b,b+Vector2(0,155),a+Vector2(0,155)]),
			PackedColorArray([Color("#8aa7ad"),Color("#8aa7ad"),Color(0.20,0.32,0.37,0),Color(0.20,0.32,0.37,0)]))
		draw_colored_polygon(PackedVector2Array([a,b,b+Vector2(0,14),a+Vector2(0,16)]),Color("#a4c4cb"))
	draw_polyline(floor_line,Color("#e1ecdf"),5,true)

extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Kit := preload("res://scripts/systems/TrailHardware.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Lift := preload("res://scenes/systems/CableCar.tscn")
const Cache := preload("res://scenes/systems/HiddenCache.tscn")
const ORIGIN := Vector2(150,-11600)
# Left edge, snowline and usable width. The crown's fourth gap has a moving saddle.
const TRAINING := [
	Vector3(0,600,480), Vector3(575,535,285), Vector3(970,592,240),
	Vector3(1325,510,275), Vector3(1710,450,225), Vector3(2070,520,490)]
const CROWN := [
	Vector3(0,610,470), Vector3(605,520,185), Vector3(965,598,165),
	Vector3(1265,515,185), Vector3(1605,555,200), Vector3(1940,468,180),
	Vector3(2300,565,160), Vector3(2600,480,175), Vector3(2935,422,490)]
var rider: CharacterBody2D
var course: Array
var advanced := false
var room_id: String
var last_safe := 0
var width: float
var backdrop: Sprite2D

static func install(map: Node2D, rooms: Array[Dictionary], hard: bool) -> void:
	var run := new()
	run.name = "FlagRun"
	run.position = ORIGIN
	run.rider = map._player
	run.advanced = hard
	run.course = CROWN if hard else TRAINING
	run.room_id = "rescue_crown_run" if hard else "rescue_flag_run"
	run.width = run.course[-1].x + run.course[-1].z
	map.add_child(run)
	var host := "pilgrimage_ridge" if hard else "lake_inlet"
	var mouth := Vector2(660,867) if hard else Vector2(4020,840)
	var start := ORIGIN + Vector2(144,run.course[0].y)
	var finish := ORIGIN + Vector2(run.width-124,run.course[-1].y)
	var entry := run._door(map,"RunMouth",mouth,"入谷")
	var back := run._door(map,"RunReturn",start,"返回")
	var exit := run._door(map,"RunFinish",finish,"返回")
	entry.other = back
	back.other = entry
	exit.other = entry
	run._flag(map,mouth + Vector2(96,0),true)
	for room in rooms:
		if room.id == host:
			var link: Dictionary = map.make_room_exit(run.room_id+"_in",mouth,"up",run.room_id,"branch")
			link.passage_peer = start
			room.exits.append(link)
	var bounds := Rect2(ORIGIN,Vector2(run.width,1080))
	rooms.append({"id":run.room_id,"name":"悬星旗脊" if hard else "风标练习谷",
		"rect":bounds,"camera":bounds,"show_title":false,"challenge_flag":run.room_id+"_prize",
		"exits":[map.make_room_exit(run.room_id+"_back",start,"down",host,"branch"),
			map.make_room_exit(run.room_id+"_out",finish,"down",host,"branch")]})

func _door(map: Node, id: String, at: Vector2, verb: String) -> Area2D:
	var door := Door.instantiate()
	door.name = id
	door.rider = rider
	door.into_wall = true
	door.position = at
	door.passage_verb = verb
	map.add_child(door)
	return door

func _flag(parent: Node, at: Vector2, seat := false) -> void:
	var gate := Kit.new()
	gate.part = Kit.Part.GATE
	gate.position = at + Vector2.DOWN*3
	gate.grounded = seat
	gate.z_index = -1
	parent.add_child(gate)

func _ready() -> void:
	backdrop = Sprite2D.new()
	backdrop.texture = load("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png" if advanced else "res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png")
	backdrop.z_index = -8
	backdrop.scale = Vector2.ONE*maxf(2000.0/backdrop.texture.get_width(),1120.0/backdrop.texture.get_height())
	backdrop.modulate = Color("#9faec1") if advanced else Color("#a9bdd1")
	add_child(backdrop)
	for i in course.size():
		var d: Vector3 = course[i]
		var foot := Vector2(d.x,d.y)
		if advanced and i == 4:
			var lift := Lift.instantiate()
			lift.name = "Saddle"
			lift.position = foot + Vector2(d.z*0.5,10)
			lift.travel_offset = Vector2(0,-68)
			lift.pass_from_below = true
			lift.speed = 60
			lift.wait_time = 0.7
			add_child(lift)
			Art.place(self,"Hoist",Art.TIMBER_PIER,foot+Vector2(100,620),Vector2(155,818),Color("#839bb0"),-4)
			continue
		var ridge := Ridge.new()
		ridge.name = "Landing%d" % i
		ridge.position = foot
		ridge.profile = PackedVector2Array([Vector2.ZERO,Vector2(d.z,0)])
		ridge.stone = Ridge.Stone.ICE if advanced else Ridge.Stone.WIND
		ridge.thickness = 58
		add_child(ridge)
		var span := int(ceil(d.z/245.0))
		for j in span:
			var support := Art.CRAG if advanced or span > 1 else Art.STONE_PIER
			Art.place(ridge,"Spur%d"%j,support,Vector2(d.z*(j+0.5)/span,700),
				Vector2(d.z/span*1.05,692),Color("#9eb2c9"),-2)
		_flag(ridge,Vector2(d.z-64 if i < course.size()-1 else 35,0))
	var prize := Cache.instantiate()
	prize.name = "Prize"
	prize.position = Vector2(width-312,course[-1].y)
	prize.cache_id = room_id+"_prize"
	prize.contributes_to_trail = false
	prize.cache_title = "归途罗盘" if advanced else "领滑员的罗盘"
	prize.cache_description = "针尖指向山脚。背面多了一行小字：这次换你领路。" if advanced else "背面刻着两道并排的滑痕，和师父旧雪板上的一样。"
	prize.prompt_action_text = "取下罗盘"
	prize.gold_reward = 110 if advanced else 55
	add_child(prize)

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var x := to_local(cam.get_screen_center_position()).x
	backdrop.position = Vector2(lerpf(x,width*0.5,0.16),540)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(rider) or rider.is_traversing_depth(): return
	var p := to_local(rider.global_position)
	if p.y < 0 or p.y > 1080:
		last_safe = 0
		return
	if p.y > 735 or p.x < 0 or p.x > width:
		var d: Vector3 = course[last_safe]
		rider.travel_rescue_passage(to_global(Vector2(d.x+d.z*0.5,d.y-26)))
		var cam := rider.get_node_or_null("Camera2D") as Camera2D
		if cam: cam.reset_smoothing()
	elif rider.is_on_floor():
		for i in course.size():
			if advanced and i == 4: continue
			var d: Vector3 = course[i]
			if p.x > d.x+12 and p.x < d.x+d.z-12 and absf(p.y+24-d.y)<5:
				last_safe = i
				break

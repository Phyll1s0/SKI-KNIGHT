extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Flag := preload("res://scripts/systems/CoursePennant.gd")
const SPURS := preload("res://assets/generated/foregrounds/flag_buttresses.webp")
const Kit := preload("res://scripts/systems/TrailHardware.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Lift := preload("res://scenes/systems/CableCar.tscn")
const Cache := preload("res://scenes/systems/HiddenCache.tscn")
const ORIGIN := Vector2(150,-11600)
# Left edge, snowline, usable width. Twin flags mark a backflip climb.
const TRAINING := [
	Vector3(0,600,480), Vector3(575,535,285), Vector3(970,592,240),
	Vector3(1325,510,255), Vector3(1710,450,205), Vector3(2060,528,200),
	Vector3(2385,452,165), Vector3(2700,515,490)]
const CROWN := [
	Vector3(0,610,470), Vector3(605,520,185), Vector3(965,598,165),
	Vector3(1360,406,185), Vector3(1720,500,200), Vector3(2070,424,174),
	Vector3(2420,530,169), Vector3(2707,450,155), Vector3(3030,551,200),
	Vector3(3380,510,164), Vector3(3765,321,156), Vector3(4100,414,490)]
const HIGH_JUMPS := [2,9]
var rider: CharacterBody2D
var course: Array
var advanced := false
var room_id: String
var last_safe := -1
var _flags: Dictionary[int, Array] = {}
var _marker: Flag
var _lifts: Array[Node2D] = []
var _inside := false
var _leave_mode := CharacterBody2D.PLATFORM_ON_LEAVE_ADD_VELOCITY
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
	run._marker = Flag.new()
	run._marker.name = "TrialPennant"
	run._marker.position = Vector2(71, -86)
	run._marker.scale = Vector2.ONE * 0.88
	entry.add_child(run._marker)
	if GameManager.has_story_flag(run.room_id + "_prize"):
		run._marker.cross_gate(true)
	GameManager.story_flag_changed.connect(run._on_reward)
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

func _on_reward(id: String, collected: bool) -> void:
	if id != room_id + "_prize": return
	if collected: _marker.cross_gate(true)
	else: _marker.reset()

func _door(map: Node, id: String, at: Vector2, verb: String) -> Area2D:
	var door := Door.instantiate()
	door.name = id
	door.rider = rider
	door.into_wall = true
	door.wayfinder = true
	door.position = at
	door.passage_verb = verb
	map.add_child(door)
	return door

func _flag(index: int, parent: Node2D, x: float) -> void:
	var flag := Flag.new()
	flag.position = Vector2(x, 1)
	flag.z_index = -1
	parent.add_child(flag)
	if not _flags.has(index): _flags[index] = []
	_flags[index].append(flag)

func _claim(index: int) -> void:
	if last_safe == index: return
	if last_safe >= 0:
		for flag: Flag in _flags[last_safe]: flag.reset()
	last_safe = index
	if index >= 0:
		for flag: Flag in _flags[index]: flag.cross_gate(true)

func _outcrop(ridge: Node2D, index: int, d: Vector3) -> void:
	var pattern := [1, 2, 0, 2, 1] if advanced else [0, 0, 1, 0, 1]
	var cell: int = pattern[index % pattern.size()]
	var crag := Sprite2D.new()
	crag.name = "Outcrop"
	crag.texture = SPURS
	crag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crag.region_enabled = true
	crag.region_filter_clip_enabled = true
	crag.region_rect = Rect2(724 * cell + 7, 10, 708, 692)
	crag.z_index = -4
	crag.flip_h = index % 2 == 1
	# Centre each snow cap on the narrow crown, not on the flared foot.
	var span := d.z * 1.56
	var height := 1110.0 - d.y
	crag.scale = Vector2(span, height) / crag.region_rect.size
	crag.position = Vector2(d.z * 0.5 + (0.135 if crag.flip_h else -0.135) * span, height * 0.5 + 4)
	crag.self_modulate = Color("#dbcbd2") if advanced else Color("#b7cde4")
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://scripts/effects/SpurMist.gdshader")
	crag.material = veil
	ridge.add_child(crag)

func _moving(i: int) -> bool:
	return i in [4,8] if advanced else i == 5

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
		if _moving(i):
			var lift := Lift.instantiate()
			lift.name = "Saddle%d" % i
			lift.position = foot + Vector2(d.z*0.5,10)
			lift.travel_offset = Vector2(0,-68 if advanced else -42)
			lift.pass_from_below = true
			lift.speed = 74 if advanced else 46
			lift.wait_time = 0.5 if advanced else 0.85
			add_child(lift)
			_lifts.append(lift)
			lift.set_physics_process(false)
			var top: float = d.y + lift.travel_offset.y - 124.0
			Art.place(self,"Hoist%d"%i, Art.TIMBER_PIER, Vector2(d.x+d.z*0.5,1110),
				Vector2(130,1110-top),Color("#8d9fb2"),-4)
			continue
		var ridge := Ridge.new()
		ridge.name = "Landing%d" % i
		ridge.position = foot
		ridge.profile = PackedVector2Array([Vector2.ZERO,Vector2(d.z,0)])
		ridge.stone = Ridge.Stone.SCHIST if advanced else Ridge.Stone.WIND
		ridge.thickness = 54
		ridge.valley_floor = PackedVector2Array([Vector2(0,242),Vector2(d.z,242)])
		ridge.self_modulate = Color("#ffe6d7") if advanced else Color("#d9edff")
		add_child(ridge)
		_outcrop(ridge, i, d)
		_flag(i, ridge, d.z-64 if i < course.size()-1 else 35)
		if advanced and i in HIGH_JUMPS:
			_flag(i, ridge, 24)
	var prize := Cache.instantiate()
	prize.name = "Prize"
	prize.position = Vector2(width-312,course[-1].y)
	prize.cache_id = GameManager.HOME_COMPASS if advanced else GameManager.GUIDE_COMPASS
	prize.contributes_to_trail = false
	prize.cache_title = "归途罗盘" if advanced else "领滑员的罗盘"
	prize.cache_description = "守锁者收招时，首次命中恢复 3% 生命。\n针尖指向山脚。「这次换你领路。」" if advanced else "生命上限永久 +%d。\n盘背的两道滑痕，和师父旧雪板上的一样。" % GameManager.GUIDE_VITALITY
	prize.prompt_action_text = "取下罗盘"
	prize.gold_reward = 110 if advanced else 55
	add_child(prize)
	var cradle := Kit.new()
	cradle.name = "CompassCradle"
	cradle.position = prize.position
	cradle.part = Kit.Part.CRADLE
	cradle.grounded = true
	cradle.z_index = -1
	add_child(cradle)

func _process(_delta: float) -> void:
	if not _inside: return
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var x := to_local(cam.get_screen_center_position()).x
	backdrop.position = Vector2(lerpf(x,width*0.5,0.16),540)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(rider): return
	var p := to_local(rider.global_position)
	var inside := p.y >= 0 and p.y <= 1080
	if _inside != inside:
		_inside = inside
		# Height still changes the arc. Don't also add the hoist's full
		# vertical velocity to a jump made from the very same spot.
		if inside:
			_leave_mode = rider.platform_on_leave
			rider.platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
		else:
			rider.platform_on_leave = _leave_mode
		for lift in _lifts: lift.set_physics_process(inside)
		_claim(0 if inside else -1)
	if not inside or rider.is_traversing_depth(): return
	if p.y > 707 or p.x < 0 or p.x > width:
		var d: Vector3 = course[last_safe]
		rider.return_to_flag(to_global(Vector2(d.x+d.z*0.5,d.y-24.5)))
	elif rider.is_on_floor():
		for i in course.size():
			if _moving(i): continue
			var d: Vector3 = course[i]
			if p.x > d.x+12 and p.x < d.x+d.z-12 and absf(p.y+24-d.y)<5:
				_claim(i)
				break

extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Flag := preload("res://scripts/systems/CoursePennant.gd")
const SPURS := preload("res://assets/generated/foregrounds/flag_buttresses.webp")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Kit := preload("res://scripts/systems/TrailHardware.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Lift := preload("res://scenes/systems/CableCar.tscn")
const Cache := preload("res://scenes/systems/HiddenCache.tscn")
const ORIGIN := Vector2(150,-11600)
# Left edge, snowline, usable width. Twin flags mark a backflip climb.
const WIND_END := Vector3(6600,449,820)
const CROWN_END := Vector3(9484,427,820)
# Three longer, recognisable landings break up the short jumps.
# Keep the start, ledge, compass and keeper in their original places.
const Way := preload("res://scripts/systems/FlagWay.gd")
const TRAINING := [
	Vector3(0,600,480), Vector3(604,531,242), Vector3(1022,605,990),
	Vector3(2175,542,205), Vector3(2550,489,952), Vector3(3668,535,933),
	Vector3(4778,585,954), Vector3(5880,545,202), Vector3(6254,505,176), WIND_END]
const CROWN := [
	Vector3(0,610,470), Vector3(636,520,173), Vector3(997,598,163),
	Vector3(1410,406,184), Vector3(1782,500,200), Vector3(2147,415,164),
	Vector3(2514,541,148), Vector3(2928,362,160), Vector3(3272,493,200),
	Vector3(3652,444,182), Vector3(4037,569,169), Vector3(4465,375,154),
	Vector3(4806,499,155), Vector3(5164,580,212), Vector3(5551,531,156),
	Vector3(5977,343,164), Vector3(6342,469,208), Vector3(6726,404,141),
	Vector3(7071,510,157), Vector3(7502,336,154), Vector3(7867,461,200),
	Vector3(8278,530,168), Vector3(8718,353,170), Vector3(9094,508,206), CROWN_END]
const HIGH_JUMPS := [2,6,10,14,18,21]
const WIND_PATH := "rescue_flag_run"
const CROWN_PATH := "rescue_crown_run"
const WIND_LANDING := "rescue_flag_roost"
const CROWN_LANDING := "rescue_crown_roost"
const WIND_BELL := ORIGIN + Vector2(WIND_END.x+WIND_END.z-147,WIND_END.y)
const CROWN_BELL := ORIGIN + Vector2(CROWN_END.x+CROWN_END.z-147,CROWN_END.y)
var rider: CharacterBody2D
var course: Array
var advanced := false
var room_id: String
var way: Way
var lit := -1
var _started := false
var _home_door: Area2D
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
	if not hard: run.way = Way.new()
	run.room_id = CROWN_PATH if hard else WIND_PATH
	run.width = run.course[-1].x + run.course[-1].z
	map.add_child(run)
	var host := "snow_king_arena" if hard else "wind_spur"
	var home := "snow_king_arena" if hard else "second_lock_wind_gate"
	var ledge := CROWN_LANDING if hard else WIND_LANDING
	var mouth := Vector2(3070,320) if hard else Vector2(9484,481)
	var apron := Vector2(3304,320) if hard else Vector2(3280,220)
	var end: Vector3 = run.course[-1]
	var start := ORIGIN + Vector2(144,run.course[0].y)
	var last := ORIGIN + Vector2(end.x+18,end.y)
	var finish := ORIGIN + Vector2(end.x+126,end.y)
	var entry := run._door(map,"RunMouth",mouth,"入谷")
	if not hard:
		const Links := preload("res://scripts/patrol/PatrolLinks.gd")
		var place := "风轮修院" if Links.needs_pass("WindAbbey") else "回风旗谷"
		entry.approach_name = place
		entry.passage_verb = "入谷 · " + place
		entry._refresh()
	var back := run._door(map,"RunReturn",start,"返回" if hard else "返回冰湖")
	var exit := run._door(map,"RunFinish",finish,"下山" if hard else "出谷回营地")
	var bypass := run._door(map,"RunBypass",apron,"上山" if hard else "直达守风台")
	entry.other = back
	back.other = entry
	exit.other = bypass
	bypass.other = exit
	run._home_door = bypass
	if hard:
		# Leave room for the master crank, even after it is locked open.
		exit.right_reach = 64.0
		# Two adjacent doors at the crest: sunrise at the start of the run,
		# the broken crown at the far landing. Both returns overlook the pass.
		const North := preload("res://assets/generated/backgrounds/aurora_spire.png")
		entry.mouth.glimpse(run.backdrop.texture, Vector2(0.42,0.41), Vector2(0.34,0.58))
		bypass.mouth.glimpse(run.backdrop.texture, Vector2(0.80,0.38), Vector2(0.28,0.55))
		for door in [back,exit]:
			door.mouth.glimpse(North, Vector2(0.62,0.26), Vector2(0.39,0.47))
	else:
		# The timber exit leads back to the shelter, not into the keeper's hall.
		const Hearth := preload("res://assets/generated/backgrounds/dawn_refuge.png")
		const Ridge := preload("res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png")
		entry.mouth.glimpse(run.backdrop.texture, Vector2(0.32,0.42), Vector2(0.28,0.56))
		back.mouth.glimpse(Ridge, Vector2(0.26,0.38), Vector2(0.27,0.48))
		exit.mouth.glimpse(Hearth, Vector2(0.11,0.36), Vector2(0.18,0.55))
		bypass.mouth.glimpse(run.backdrop.texture, Vector2(0.82,0.27), Vector2(0.19,0.54))
	run._marker = Flag.new()
	run._marker.name = "TrialPennant"
	run._marker.position = Vector2(71, -86)
	run._marker.scale = Vector2.ONE * 0.88
	entry.add_child(run._marker)
	var crossed := run.room_id + "_crossed"
	# A previously collected compass or a dead keeper proves access on older saves.
	if GameManager.has_story_flag(run.room_id+"_prize") or GameManager.has_story_flag(
			"final_boss_defeated" if hard else "boss2_defeated"):
		GameManager.set_story_flag(crossed,true)
	run._on_reward(crossed,GameManager.has_story_flag(crossed))
	GameManager.story_flag_changed.connect(run._on_reward)
	for room in rooms:
		if room.id == host:
			var link: Dictionary = map.make_room_exit(run.room_id+"_in",mouth,"up",run.room_id,"main")
			link.passage_peer = start
			room.exits.append(link)
		if room.id == home:
			var link: Dictionary = map.make_room_exit(run.room_id+"_lift",apron,"up",ledge,"shortcut","",crossed)
			link.passage_peer = finish
			room.exits.append(link)
	var bounds := Rect2(ORIGIN,Vector2(run.width,1080))
	rooms.append({"id":run.room_id,"name":"悬星旗脊" if hard else "回风旗谷",
		"rect":bounds,"camera":bounds,"show_title":false,"challenge_flag":crossed,
		"exits":[map.make_room_exit(run.room_id+"_back",start,"down",host,"main").merged({"passage_peer":mouth}),
			map.make_room_exit(run.room_id+"_last",last,"right",ledge,"main")]})
	rooms.append({"id":ledge,"name":"王冠尽头" if hard else "守风台",
		"rect":Rect2(ORIGIN+Vector2(end.x,0),Vector2(end.z,1080)),"camera":bounds,
		"show_title":false,"challenge_flag":run.room_id+"_prize",
		"exits":[map.make_room_exit(run.room_id+"_ledge",last,"left",run.room_id,"main"),
			map.make_room_exit(run.room_id+"_out",finish,"down",home,"shortcut","",crossed).merged({"passage_peer":apron})]})

func _on_reward(id: String, unlocked: bool) -> void:
	if id != room_id + "_crossed": return
	_home_door.visible = unlocked
	_home_door.rider = rider if unlocked else null
	if unlocked: _marker.cross_gate(true)
	else: _marker.reset()

func _door(map: Node, id: String, at: Vector2, verb: String) -> Area2D:
	var door := Door.instantiate()
	door.name = id
	door.rider = rider
	door.into_wall = true
	door.timber_hatch = id == "RunFinish" or id == "RunBypass"
	door.wayfinder = not door.timber_hatch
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

func _mark(index: int) -> void:
	if lit == index: return
	if _flags.has(lit):
		for flag: Flag in _flags[lit]: flag.reset()
	lit = index
	if _flags.has(lit):
		for flag: Flag in _flags[lit]: flag.cross_gate(true)

func _outcrop(ridge: Node2D, index: int, d: Vector3) -> void:
	if advanced:
		_crown_bed(ridge, index, d)
		return
	var pattern := [0, 0, 1, 0, 1]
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
	crag.self_modulate = Color("#b7cde4")
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://scripts/effects/SpurMist.gdshader")
	crag.material = veil
	ridge.add_child(crag)

func _crown_bed(ridge: Ridge, index: int, d: Vector3) -> void:
	ridge.externally_skinned = true
	var width := d.z
	var wide := index == 0 or index == course.size() - 1
	# Ice veins follow the twin flags. Only the last fixed pier bears
	# the compass, just before the moving saddle and the crown landing.
	var cell := 2 if index in HIGH_JUMPS else (1 if index in [3, 9, 12, 17] else 0)
	if index == course.size() - 3: cell = 3
	if wide:
		cell = 0 if index == 0 else 1
		Slate.bed(ridge, ridge.profile, 178, Slate.STRATA, 338, index == 0)
		if index > 0:
			Slate.bed(ridge, ridge.profile, width - 187, Slate.NEEDLE, 298, true)
	Slate.crown(ridge, cell, wide, width, 1120.0 - d.y)

func _moving(i: int) -> bool:
	return i in [4,8,13,16,20,23] if advanced else i in [3,7]

func _ready() -> void:
	backdrop = Sprite2D.new()
	_paint(load("res://assets/generated/backgrounds/crown_daybreak.webp" if advanced else "res://assets/generated/backgrounds/wind_abutment.webp"))
	backdrop.z_index = -8
	backdrop.position = Vector2(1120,540)
	backdrop.modulate = Color("#9faec1") if advanced else Color("#a9bdd1")
	add_child(backdrop)
	for i in course.size():
		var d: Vector3 = course[i]
		var foot := Vector2(d.x,d.y)
		if _moving(i):
			var lift := Lift.instantiate()
			lift.name = "Saddle%d" % i
			lift.position = foot + Vector2(d.z*0.5,10)
			lift.scale.x = d.z/200.0
			lift.travel_offset = Vector2(0,-68 if advanced else -48)
			lift.pass_from_below = true
			lift.observatory_rail = advanced
			lift.speed = 74 if advanced else 46
			lift.wait_time = 0.5 if advanced else 0.85
			add_child(lift)
			_lifts.append(lift)
			lift.set_physics_process(false)
			if advanced: continue
			var top: float = d.y + lift.travel_offset.y - 124.0
			Art.place(self,"Hoist%d"%i, Art.TIMBER_PIER, Vector2(d.x+d.z*0.5,1110),
				Vector2(130,1110-top),Color("#8d9fb2"),-4)
			continue
		var ridge := Ridge.new()
		ridge.name = "Landing%d" % i
		ridge.position = foot
		ridge.profile = PackedVector2Array([Vector2.ZERO,Vector2(d.z,0)])
		if way: ridge.profile = Way.deck(i, d.z)
		ridge.stone = Ridge.Stone.SCHIST if advanced else Ridge.Stone.WIND
		ridge.thickness = 54
		ridge.valley_floor = PackedVector2Array([Vector2(0,242),Vector2(d.z,242)])
		ridge.self_modulate = Color("#ffe6d7") if advanced else Color("#d9edff")
		add_child(ridge)
		if way and i in Way.BRIDGES:
			way.span(ridge, i)
		else:
			_outcrop(ridge, i, d)
		_flag(i, ridge, d.z-64 if i < course.size()-1 else 35)
		if advanced and i in HIGH_JUMPS:
			_flag(i, ridge, 24)
	if way: way.rig(self)
	var prize := Cache.instantiate()
	prize.name = "Prize"
	prize.position = Vector2(width-414,course[-1].y)
	prize.cache_id = GameManager.HOME_COMPASS if advanced else GameManager.GUIDE_COMPASS
	if advanced:
		prize.interaction_radius = 78.0
	prize.contributes_to_trail = false
	prize.prompt_action_text = "摘取" if advanced else "取领滑罗盘"
	prize.gold_reward = 54 if advanced else 32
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
	var travel := clampf((x-480.0)/(width-960.0),0.0,1.0)
	var range_x := maxf(0,backdrop.texture.get_width()*backdrop.scale.x-1460.0)
	backdrop.position = Vector2(x+(0.5-travel)*range_x,540)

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
			# The high trailhead may be several rooms behind us. Only the
			# actual return to the surface moves camp, never a jump or prize.
			if _home_door.visible and _home_door.global_position.distance_to(rider.global_position) < 90.0:
				var shore := _home_door.global_position + Vector2.UP*24.5
				if not GameManager.respawn_position.is_equal_approx(shore) or GameManager.respawn_scene != get_parent().scene_file_path:
					GameManager.respawn_position = shore
					GameManager.respawn_scene = get_parent().scene_file_path
					SaveSystem.save()
		for lift in _lifts: lift.set_physics_process(inside)
		_started = false
		if way: way.reset()
		_mark(-1)
	if not inside or rider.is_traversing_depth(): return
	if way: way.gust.assist(self, rider)
	if p.y > 707 or p.x < 0 or p.x > width:
		# The court sits near the outer edge. A run-out past an earned bell
		# is not a failed jump; misses between pennants still restart the run.
		var first: Vector3 = course[0]
		var retry := to_global(Vector2(first.z*0.5,first.y-24.5))
		if p.x > width and GameManager.has_story_flag(room_id+"_crossed"):
			retry = (CROWN_BELL if advanced else WIND_BELL) + Vector2.UP*24.5
		elif way and _started and way.last >= 0:
			retry = way.restart()
			_mark(-1)
			rider.return_to_flag(retry)
			return
		_started = false
		_mark(-1)
		rider.return_to_flag(retry)
	elif rider.is_on_floor():
		for i in course.size():
			if _moving(i): continue
			var d: Vector3 = course[i]
			if p.x < d.x or p.x > d.x + d.z: continue
			var y := d.y
			if way: y += get_node("Landing%d" % i).surface_y(p.x - d.x)
			if absf(p.y + 24 - y) < 5:
				_mark(i)
				if i == 0: _started = true
				if way and _started: way.landed(i)
				if i == course.size()-1 and _started and not GameManager.has_story_flag(room_id+"_crossed"):
					GameManager.set_story_flag(room_id+"_crossed",true)
					SaveSystem.save()
				break


func _paint(view: Texture2D) -> void:
	backdrop.texture = view
	backdrop.scale = Vector2.ONE*maxf(3140.0/view.get_width(),1100.0/view.get_height())


func light_pass(view: Texture2D, sky: ShaderMaterial) -> void:
	_paint(view)
	backdrop.material = sky
	for gate in ["RunReturn","RunFinish","RunMouth","RunBypass"]:
		get_parent().get_node(gate).mouth.glimpse(view,Vector2(0.62,0.24),Vector2(0.39,0.47))

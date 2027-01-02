extends "res://scripts/systems/BaseMap.gd"

const _ENDING_VILLAGE_INTRO_FLAG := "ending_village_intro_seen"
const _TRAIL_COMPLETE_FLAG := "hidden_cache_trail_complete"
const _MENTOR_ACTION_COMPLETE_FLAG := "mentor_action_line_complete"
const _LOCKKEEPER_COMPLETE_FLAG := "three_lockkeeper_records_complete"
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const Song := preload("res://scripts/systems/RimSong.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const _RETURN_LAMP := preload("res://scripts/systems/ReturnLamp.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Foothills := preload("res://scripts/systems/FoothillVista.gd")
const Friends := preload("res://scripts/systems/PassFriends.gd")
const _HOME_LIGHT := "门虚掩着。炉火的光落在我的两块雪板之间。"
const POSTS := Vector2(48, 436)

var _reply: Tween
var _lamps: Array[_RETURN_LAMP] = []
var _crew: Array[Friends] = []

func _ready() -> void:
	# The village bell answers a real cut. The ambient trail loop would
	# keep moving it before contact and fight the return stroke.
	$AnswerBell/AnimationPlayer.stop()
	get_tree().paused = false
	GameManager.heal(GameManager.player_max_hp)
	# Kitchen and street share the same doorstep, before and after the descent.
	if GameManager.has_story_flag("village_departure") or GameManager.has_story_flag("descent_homecoming_complete"):
		area_title = ""
	else:
		GameManager.set_story_flag("village_departure")
	$ReturnToPass.chapter_entry = not GameManager.is_room_discovered($ReturnToPass.target_scene, "training_yard")
	super._ready()
	$Player/Camera2D.limit_left = -1420
	$Player/Camera2D.reset_smoothing()
	preload("res://scripts/systems/SignalArch.gd").village_gate($ReturnToPass)
	GameManager.enter_room(scene_file_path, "ending_village", "山脚村庄")
	var vista := Foothills.new()
	vista.name = "Foothills"
	vista.surface = $Ground/Col.polygon.slice(0, -2)
	vista.homeward = GameManager.has_story_flag("descent_homecoming_complete")
	vista.reunion = Foothills.aurora_visible()
	if vista.reunion:
		$Background/Sky.color = Color("#0e2041")
		$HomeDoor/Cabin.self_modulate = Color("#d1d6fd")
	elif vista.homeward:
		$HomeDoor/Cabin.self_modulate = Color("#ece9ff")
	vista.z_index = -7
	add_child(vista)
	_seat_village(vista)
	# Visible from the very first departure. This is the same enamel
	# plate sewn to the end of the old flag, with no additional prompt.
	var plate = preload("res://scripts/effects/DoorLight.gd").signboard($HomeDoor, Vector2(0, -116), 2, 25)
	plate.z_index = -3
	# The child's sled travels only between the cabin and the chart stall.
	# Its runners follow this village's own surface, including the brow.
	var sled := ParcelSled.new()
	sled.name = "ParcelSled"
	sled.snow = vista.surface
	sled.rider = $Player
	add_child(sled)
	var rack := preload("res://scripts/systems/AfterlightRack.gd").new()
	rack.name = "AfterlightRack"
	rack.snow = vista.surface
	rack.rider = $Player
	add_child(rack)
	$ReplyLedger/TrailProp.hide()
	_hang_station_lamps()
	if not GameManager.has_story_flag("descent_homecoming_complete"):
		$ReplyLedger.queue_free()
		$AnswerBell.position.x = 741
		_player.attack_performed.connect(_try_call)
		if SceneManager.get_spawn_point_name() == "FromHome" and not GameManager.is_room_discovered($ReturnToPass.target_scene, "training_yard"):
			var practice := preload("res://scripts/ui/IntroCabinTutorial.gd").new()
			practice.outdoors = true
			add_child(practice)
		var has_lights := _RETURN_LAMP.FLAGS.any(GameManager.has_story_flag)
		if GameManager.has_story_flag("boss1_defeated") or has_lights:
			$GuideNpc.dialogue_text = ("山腰亮起灯那会儿，村里人都推开了窗。" if has_lights else "第一道锁松开那会儿，山口的风都轻了。") + "路上风大，歇口气再走。"
			$SmithNpc.dialogue_text = "带了山上的旧料子？放案上，我替你顺顺刃口。"
			if not has_lights:
				$ChildNpc.dialogue_text = "第一道锁松开啦？我守着窗子呢，山腰一亮灯就喊你！"
		else:
			$GuideNpc.dialogue_text = "你师父出门那会儿，锅里的汤还没开呢。"
			$SmithNpc.dialogue_text = "板刃刚磨过。回来时，我听听它过雪的声音。"
			$ChildNpc.dialogue_text = "山上要是有人回铃，在这里也听得见吗？"
		for npc in [$GuideNpc,$SmithNpc,$ChildNpc]: npc.response_flag = ""
		if GameManager.has_story_flag("first_village_chime") and not has_lights:
			$ChildNpc.dialogue_text = "刚刚那两声，我听见啦！"
		return
	_welcome_crew(vista.reunion)
	const Fate := preload("res://scripts/systems/SummitFate.gd")
	if GameManager.has_story_flag(Fate.NIGHT):
		for npc in [$GuideNpc,$SmithNpc,$ChildNpc]: npc.response_flag = ""
		_refresh_guide()
		StoryLogManager.entry_read.connect(_refresh_guide.unbind(1))
		$SmithNpc.dialogue_text = "炉火正旺。你瞧，我每敲一下，铁砧上的极光就颤一下。"
		$ChildNpc.dialogue_text = "极光照到咱家啦！你屋里的相机，能把咱们一起拍进去吗？" if not GameManager.has_story_flag(Fate.PRINT) else "我也在那张相片里吗？我明明踮了脚呀！"
	else:
		var word := "\n" + Fate.trail_word()
		$GuideNpc.dialogue_text += word
		$GuideNpc.response_dialogue += word
	_player.attack_performed.connect(_try_call)
	var revised := _write_rescue_reply()
	_refresh_collection_memorials()
	_remember_homecoming.call_deferred(revised)


class ParcelSled extends "res://scripts/systems/InteractionTarget.gd":
	const Post := preload("res://scripts/patrol/SideContours.gd")
	const Goods := preload("res://scripts/patrol/SideGoods.gd")
	const Wood := preload("res://scripts/patrol/Timber.gd")
	const Land := preload("res://scripts/patrol/Relief.gd")
	const Light := preload("res://scripts/systems/PassLantern.gd")
	const START := -670.0
	const END := -354.0
	const SPOTS := {
		"sled_lantern": Vector3(35, -20, 40), "sled_float": Vector3(-41, -15, 32),
		"sled_kite": Vector3(-32, -65, 55), "sled_gear": Vector3(-7, -8, 23),
		"sled_flag": Vector3(12, -20, 76),
	}
	var rider: CharacterBody2D
	var snow: PackedVector2Array
	var parts := {}
	var cord: Line2D
	var tow: Line2D
	var lens: PointLight2D
	var distance := 0.0
	var speed := 0.0
	var back := false
	var camera: Camera2D
	var rest_x := 0.0
	var pending: Array[String] = []

	func _init() -> void:
		var cue := Label.new()
		cue.name = "PromptLabel"
		add_child(cue)
		collision_layer = 0
		collision_mask = 0
		z_index = -1

	func _ready() -> void:
		set_physics_process(false)
		var sled := Sprite2D.new()
		sled.name = "Juniper"
		sled.texture = preload("res://assets/generated/foregrounds/juniper_sledge.png")
		sled.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sled.centered = false
		sled.offset = Vector2(-1012, -721)
		sled.scale = Vector2.ONE * 0.063
		add_child(sled)
		var hook := Wood.plant(get_parent(), Wood.BUFFER, Land.foot(snow, START - 112) + Vector2.DOWN * 5, 47)
		hook.name = "SledHitch"
		tow = _thread()
		for post: Dictionary in Post.PARCELS.values():
			if not GameManager.has_story_flag(post.part):
				continue
			if not GameManager.has_story_flag(post.service):
				pending.append(post.waiting)
				continue
			var seat: Vector3 = SPOTS[post.part]
			var piece := Goods.at(self, post.art,
					Vector2(seat.x, seat.y), seat.z, 1)
			piece.name = post.part
			parts[post.part] = piece
			match post.part:
				"sled_lantern":
					lens = Light.spill(self, piece.position + Vector2.UP * 28, Vector2(128, 115), Light.AMBER, 0.6)
				"sled_kite":
					cord = _thread()
				"sled_gear":
					piece.position.y -= seat.z * 0.5
					piece.offset = Vector2.ZERO
		_pose()
		approach_name = "孩子的小橇"
		prompt_label.text = "试橇" if parts.size() == SPOTS.size() else "读小橇上的纸条"
		if GameManager.has_story_flag("post_ice_reply"):
			var letter := preload("res://scripts/effects/PaperSwallow.gd").new()
			letter.name = "WhitePostReply"
			add_child(letter)
			if not parts.is_empty():
				letter.scale *= 0.72
			letter.pose(Vector2(-6, -28), 0.9, -0.23, 0.76)

	func _thread() -> Line2D:
		var string := Line2D.new()
		string.default_color = Color("#764836")
		string.width = 1.7
		string.antialiased = true
		string.z_index = -1
		add_child(string)
		return string

	func calls_ahead() -> bool:
		# Let the first downhill brake lesson run through the toy's reach.
		# A press can still stop here. Once braking, show the note as usual.
		return not is_physics_processing() and InteractionFocus.idle_caption.is_empty()

	func can_focus() -> bool:
		if is_physics_processing() or not is_instance_valid(rider) or not rider.is_on_floor():
			return false
		var gap := to_local(rider.global_position)
		return absf(gap.x) < 94 and absf(gap.y + 24) < 44

	func use_focused() -> void:
		if not can_focus():
			return
		if parts.size() == SPOTS.size():
			camera = rider.get_node("Camera2D")
			rest_x = camera.position.x
			set_physics_process(true)
			SoundManager.play_narrative_chime()
			return
		if not pending.is_empty():
			read_aloud(rider, "橇上的纸条", "\n".join(pending))
			return
		var words := "我把小橇拴在家门口。谁上灯油坡，帮我捎盏小灯呀。"
		if not parts.is_empty():
			if not parts.has("sled_lantern"):
				words = "天暗了我就找不着橇。灯油坡上，还挂着小灯吗？"
			elif not parts.has("sled_float"):
				words = "上回滑进水里，手都冻红了。烟柱坡上有多的浮圈吗？"
			elif not parts.has("sled_kite"):
				words = "风从西边来。要是有拨云西翼的纸鸢，橇能跟着飞吗？"
			elif not parts.has("sled_gear"):
				words = "绳子收不回来啦。旧磅道上，说不定有合用的轮子。"
			else:
				words = "橇比雪堆还矮。折返火线上的旧旗角，给我一小块就好。"
		elif GameManager.has_story_flag("post_ice_reply"):
			words = "回信到了！我把它折成纸燕，系在了橇上。\n" + words
		elif GameManager.has_story_flag("post_bridge_return") or preload("res://scripts/patrol/SwallowPost.gd").stamps() > 0:
			words = "替我把信带去白信坡吧。收信人就在坡尽头。"
		elif not GameManager.has_story_flag("post_sled_away"):
			words = "我的小橇拴好啦。坏的是山上分拨场那架红邮橇。\n你路过苍松口时，能跳上石桥，帮我捎封信去白信坡吗？"
		read_aloud(rider, "橇上的纸条", words)

	func _physics_process(dt: float) -> void:
		if back:
			speed = move_toward(speed, -125, 385 * dt)
		else:
			# Gravity along the road, then tension from the unwinding line.
			var pull := 920.0 * sin(rotation)
			speed += (pull - maxf(0.0, distance - 215.0) * 15.0 - speed * 0.24) * dt
		distance = clampf(distance + speed * cos(rotation) * dt, 0.0, END - START)
		if not back and (distance >= END - START or speed <= 0.0 and distance > 215.0):
			speed = 0.0
			back = true
		elif back and distance <= 0.0:
			speed = 0.0
			back = false
			set_physics_process(false)
		_pose()
		# Let the camera follow the sled a little if the player stayed by
		# the hitch. Skating away returns control to the rider at once.
		var near := 1.0 - smoothstep(85.0, 245.0, absf(rider.position.x - START))
		camera.position.x = rest_x + near * smoothstep(0.0, 290.0, distance) * 99.0

	func _pose() -> void:
		var x := START + distance
		var left := Land.foot(snow, x - 53)
		var right := Land.foot(snow, x + 53)
		position = (left + right) * 0.5
		rotation = (right - left).angle()
		var anchor := to_local(Land.foot(snow, START - 112) + Vector2.UP * 28)
		var knot := Vector2(-58, -9)
		tow.points = PackedVector2Array([anchor, anchor.lerp(knot, 0.5) + Vector2.DOWN * (3 if back else 8), knot])
		if parts.has("sled_gear"):
			parts.sled_gear.rotation = distance / 14.0
		if cord:
			var kite: Sprite2D = parts.sled_kite
			var rise := smoothstep(0.0, 120.0, distance)
			kite.position = Vector2(-32, -65).lerp(Vector2(-123, -126), rise)
			kite.rotation = -0.32 - 0.28 * rise
			cord.points = PackedVector2Array([knot, kite.position])


func _welcome_crew(aurora: bool) -> void:
	for craft in [true, false]:
		var friend := preload("res://scenes/systems/EndingNpc.tscn").instantiate()
		friend.name = "ForgeFriend" if craft else "PostFriend"
		friend.position = $ReplyBalcony.position + Vector2(61 if craft else 425, 0)
		friend.interaction_radius = 66
		friend.display_name = Friends.NAMES[int(craft)]
		if craft:
			friend.dialogue_text = "瞧，这钩子一个人就能挂。\n小时候，咱仨叠起来也够不着。"
			friend.response_dialogue = "铃一响，小禾差点把我拽下去。\n明儿换你站中间，我拉绳。"
		else:
			friend.dialogue_text = "药橇上你坐中间，我和阿砚靠两边。\n今晚也这么站，好不好？"
			friend.response_dialogue = "刚才那一声，我想装进信里。\n寄给那年挤在一起的咱们仨。"
		friend.response_flag = "gallery_friends_rang"
		add_child(friend)
		friend.get_node("Portrait").hide()
		var figure := Friends.new()
		figure.stand(craft, false)
		if aurora: figure.self_modulate = Color("#d8e0ff")
		friend.add_child(figure)
		_crew.append(figure)

func _answer_together() -> void:
	if not GameManager.has_story_flag("gallery_friends_rang"):
		GameManager.set_story_flag("gallery_friends_rang")
		SaveSystem.save()
	for figure in _crew: figure.pull($AnswerBell)

func _refresh_guide() -> void:
	const Fate := preload("res://scripts/systems/SummitFate.gd")
	$GuideNpc.dialogue_text = "白夜散了。极光底下，连旧路都看得清了。\n" + Fate.missing_leaf()


func _try_call(at: Vector2, _flow: float) -> void:
	if _reply and _reply.is_running(): return
	var reach: Vector2 = $AnswerBell.global_position + Vector2(21, -29) - at
	var forward: float = reach.x * _player._facing
	if forward < -9 or forward > _player.attack_forward_reach + 12 or absf(reach.y) > 51:
		return
	_reply = create_tween()
	_reply.tween_interval(0.07)
	_reply.tween_callback($AnswerBell.strike.bind(0.56 * _player._facing))
	_reply.tween_callback(SoundManager.play_home_bell.bind(false))
	if not GameManager.has_story_flag("descent_homecoming_complete"):
		GameManager.set_story_flag("first_village_chime")
		$ChildNpc.dialogue_text = "刚刚那两声，我听见啦！"
		for i in _lamps.size():
			_reply.tween_callback(_flash.bind(i))
			_reply.tween_interval(0.13)
		_reply.tween_callback(SoundManager.play_home_bell.bind(true))
		return
	_reply.tween_callback(_answer_together)
	_reply.tween_interval(0.35)
	_reply.tween_callback($AnswerBell.strike.bind(-0.42 * _player._facing))
	_reply.tween_interval(0.69)
	var signal_known := StoryLogManager.is_read("under_lake_signal")
	if signal_known:
		for i in [2, 3]:
			_reply.tween_callback(_echo.bind(i))
			_reply.tween_interval(0.52)
		_reply.tween_callback(_remember_reply)
	# A solo crossing is its own tune. It cannot grant the mine letter
	# or light any permanent station the player never visited.
	if not StoryLogManager.moon_song.intervals.is_empty():
		StoryLogManager.moon_song.reply(_reply, _flash.bind(true))
		_reply.tween_callback(_remember_song)
		_reply.tween_interval(0.46)
		_reply.tween_callback(SoundManager.play_home_bell.bind(false))
	if signal_known and Relay.paired():
		# The first two notes always come from the same stations. The answering
		# wave runs down the village wire without interrupting the skier.
		for i in [4, 3, 2, 1, 0]:
			_reply.tween_callback(_flash.bind(i))
			_reply.tween_interval(0.16)
		_reply.tween_callback(SoundManager.play_home_bell.bind(false))

func _remember_song() -> void:
	if not GameManager.has_story_flag(Song.ANSWER):
		GameManager.set_story_flag(Song.ANSWER)
		SaveSystem.save()


func _echo(station: int) -> void:
	SoundManager.play_home_bell(true)
	_flash(station)


func _flash(station: int, moonlight := false) -> void:
	_lamps[station].answer(moonlight)

func _remember_reply() -> void:
	var first := not GameManager.has_story_flag("home_bell_answered")
	GameManager.set_story_flag("home_bell_answered")
	if _write_rescue_reply() or first:
		SaveSystem.save()

func _write_rescue_reply() -> bool:
	var finds := PackedStringArray()
	for route: Dictionary in preload("res://scripts/systems/RescueRouteData.gd").ROUTES.values():
		if StoryLogManager.is_read("rescue_%s_record" % route.id):
			finds.append(route.object)
	var ledger = $ReplyLedger
	var opening := "桌上还留着两只空碗。明天一早，我们从山脚起程，替第一段雪路重新系上红布。" if finds.is_empty() else "我在本子上画了%s。孩子用手指沿着纸上的车辙，一路滑回了家。" % "、".join(finds)
	var answer := "隔壁屋檐轻轻响了一声。我伸出手，稳稳握住窗边的铃绳。"
	if GameManager.has_story_flag("home_bell_answered"):
		answer = "我拉响一声长铃。远处风门与矿井的方向，两盏灯依次应声亮起。"
		if Relay.paired():
			answer += "紧接着，一线琥珀灯火从雪峰一路奔下来，亮到我家窗前。"
	ledger.note_text = opening + "\n" + answer + "\n楼下，师父敲了敲碗沿：「这回你坐着，换我盛汤。」"
	ledger.body_label.text = ledger.note_text
	return StoryLogManager.revise_body(ledger.entry_id, ledger.journal_body())

func _remember_homecoming(changed: bool) -> void:
	if SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
	else:
		await get_tree().process_frame
	if get_tree().current_scene != self:
		return
	var first := not GameManager.has_story_flag(_ENDING_VILLAGE_INTRO_FLAG)
	if GameManager.has_story_flag(preload("res://scripts/systems/SummitFate.gd").LIGHTS):
		# A distant wave, not an answer to the player's bell.
		var welcome := create_tween()
		for i in [4, 3, 2, 1, 0]:
			welcome.tween_interval(0.27)
			welcome.tween_callback(_flash.bind(i))
	var body := _build_intro_quote()
	if StoryLogManager.read_entries.has("firelight_home"):
		changed = StoryLogManager.revise_body("firelight_home", body) or changed
	else:
		StoryLogManager.record_entry("firelight_home", "门开着", body, "山脚村庄", "归途", false, first)
		changed = true
	if first:
		GameManager.set_story_flag(_ENDING_VILLAGE_INTRO_FLAG)
		$HUD.show_echo(_HOME_LIGHT, "山脚村庄")
	if first or changed:
		SaveSystem.save()

func _build_intro_quote() -> String:
	var lines: Array[String] = [_HOME_LIGHT]
	if GameManager.has_story_flag(_MENTOR_ACTION_COMPLETE_FLAG):
		lines.append("我把五张纸摊在饭桌上。师父每回折返的地方，刚好接上下一张纸的开头。")
	if GameManager.has_story_flag(_LOCKKEEPER_COMPLETE_FLAG):
		lines.append("孩子趴在三块铜牌前，念了两遍「奥尔玛」。")
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		lines.append("我的手套和新缝的开路人旗挤在一根晾衣绳上。")
	return "\n".join(lines)

func _seat_village(vista: Foothills) -> void:
	const Contact := preload("res://scripts/systems/SnowContact.gd")
	$LogBench.add_child($EavesStep/WoodStore.duplicate())
	# Offsets from each sprite's centre to its load-bearing feet. Keeping
	# drifts and light under the memorials respects their discovery state.
	for base in [
		[$HomeDoor, -126, 430], [$EavesStep, 60, 124], [$LogBench, 60, 124],
		[$ReplyBalcony, POSTS.x, 76], [$ReplyBalcony, POSTS.y, 76],
		[$ReturnToPass, -73, 46], [$ReturnToPass, 73, 46],
		[$TrailblazerBanner, -14, 32], [$MentorLantern, -13, 36], [$LockkeeperMemorial, 0, 87],
		[$GuideNpc, 3, 37], [$SmithNpc, 3, 43], [$ChildNpc, -3, 27],
	]:
		var owner_node: Node2D = base[0]
		var foot := Vector2(owner_node.position.x + base[1], Foothills.STREET)
		if owner_node == $HomeDoor:
			foot.y = vista.surface[0].y
		var bank := Contact.drift(owner_node, Transform2D(0, to_global(foot)), base[2])
		bank.z_as_relative = false
		bank.z_index = 0
		bank.self_modulate = vista.snow_color()
	var warm := 0.66 if vista.reunion else (0.57 if vista.homeward else 0.45)
	Lantern.spill($HomeDoor, Vector2(-52, -32), Vector2(252, 195), Lantern.AMBER, warm)
	Lantern.spill($EavesStep, Vector2(60, 52), Vector2(143, 140), Lantern.AMBER, warm)
	Lantern.spill($MentorLantern, Vector2(77, -79), Vector2(152, 218), Lantern.AMBER, warm)
	Lantern.spill($LockkeeperMemorial, Vector2(0, 73), Vector2(122, 85), Lantern.AMBER, warm * 0.64)
	if vista.reunion:
		for portrait in [$GuideNpc/Portrait, $SmithNpc/Portrait, $ChildNpc/Portrait]:
			portrait.self_modulate = Color("#d8e0ff")

func _hang_station_lamps() -> void:
	# The five hanging stations fit between the two carved posts under the gallery.
	var wire := Line2D.new()
	wire.name = "VillageSignalWire"
	wire.width = 1.35
	wire.antialiased = true
	wire.default_color = Color("#8d7252")
	wire.z_index = -4
	add_child(wire)
	var start: Vector2 = $ReplyBalcony.position + Vector2(POSTS.x, 36)
	var end: Vector2 = $ReplyBalcony.position + Vector2(POSTS.y, 36)
	wire.add_point(start)
	var replies := PackedStringArray()
	for i in range(_RETURN_LAMP.FLAGS.size()):
		var t := float(i + 1) / 6.0
		var knot := start.lerp(end, t) + Vector2.DOWN * 24.0 * t * (1.0 - t)
		wire.add_point(knot)
		var lamp := _RETURN_LAMP.new()
		lamp.station = i
		lamp.hanging = true
		lamp.scale = Vector2.ONE * 0.67
		lamp.position = knot
		wire.add_child(lamp)
		_lamps.append(lamp)
		if Prints.replied(i):
			const Art := preload("res://scripts/systems/AlpineStructures.gd")
			var ribbon := Art.place(lamp, "RedThread", Art.STREAMER, Vector2(8, 11), Vector2(23, 12))
			ribbon.rotation = 0.34
		if lamp.lit:
			replies.append(_RETURN_LAMP.STATIONS[i])
	wire.add_point(end)
	var child = $ChildNpc
	var reply := "我的灯借你。明天咱俩去挂第一盏，好不好？"
	if replies.size() == _RETURN_LAMP.STATIONS.size():
		reply = "%s……全亮啦！送药的车不用摸黑走了。" % "、".join(replies)
	elif replies.size() > 1:
		reply = "%s……这几盏，我闭着眼也能指出来！" % "、".join(replies)
	elif replies.size() == 1:
		reply = "看，%s那盏灯亮啦！" % replies[0]
	child.dialogue_text = reply
	child.response_dialogue += "\n" + reply

func _refresh_collection_memorials() -> void:
	var banner := get_node_or_null("TrailblazerBanner") as Node2D
	if banner != null:
		banner.visible = GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG)
	var mentor_lantern := get_node_or_null("MentorLantern") as Node2D
	if mentor_lantern != null:
		mentor_lantern.visible = GameManager.has_story_flag(_MENTOR_ACTION_COMPLETE_FLAG)
	var lockkeeper_memorial := get_node_or_null("LockkeeperMemorial") as Node2D
	if lockkeeper_memorial != null:
		lockkeeper_memorial.visible = GameManager.has_story_flag(_LOCKKEEPER_COMPLETE_FLAG)

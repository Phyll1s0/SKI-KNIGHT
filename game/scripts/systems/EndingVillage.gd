extends "res://scripts/systems/BaseMap.gd"

const _ENDING_VILLAGE_INTRO_FLAG := "ending_village_intro_seen"
const _TRAIL_COMPLETE_FLAG := "hidden_cache_trail_complete"
const _MENTOR_ACTION_COMPLETE_FLAG := "mentor_action_line_complete"
const _LOCKKEEPER_COMPLETE_FLAG := "three_lockkeeper_records_complete"
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const _RETURN_LAMP := preload("res://scripts/systems/ReturnLamp.gd")
const _ENDING_VILLAGE_INTRO := "山脚没有欢呼。\n只是有人把门打开，让炉火照到雪路上。\n风停以后，雪山终于像一座可以回望的山。"

var _reply: Tween
var _lamps: Array[_RETURN_LAMP] = []

func _ready() -> void:
	get_tree().paused = false
	GameManager.player_hp = GameManager.player_max_hp
	super._ready()
	GameManager.enter_room(scene_file_path, "ending_village", "山脚村庄")
	var vista := preload("res://scripts/systems/FoothillVista.gd").new()
	vista.village = true
	vista.reunion = GameManager.has_story_flag("descent_homecoming_complete") and preload("res://scripts/systems/GlassPlate.gd").can_develop()
	if vista.reunion:
		$Background/Sky.color = Color("#0e2041")
		if not StoryLogManager.is_read("home_negatives"):
			StoryLogManager.record_entry("home_negatives", "第六张底片",
				"五张底片在炉边晾着。第六张，是我按的快门。\n\n师父不肯坐在镜头前，等我架好相机，早把围巾挂在了门外。\n这回，我把她的窗子也照了进去。", "山脚村庄", "底片", false)
			SaveSystem.save.call_deferred()
	vista.z_index = -7
	add_child(vista)
	$ReplyLedger/TrailProp.hide()
	_hang_station_lamps()
	if not GameManager.has_story_flag("descent_homecoming_complete"):
		$PortalToMenu.hide()
		$PortalToMenu.set_deferred("monitoring",false)
		$ReplyLedger.queue_free()
		$AnswerBell.queue_free()
		$GuideNpc.dialogue_text = "往上走是训练坡。要是风大，就顺原路回来。"
		$SmithNpc.dialogue_text = "板刃刚磨过。回来时，我听听它过雪的声音。"
		$ChildNpc.dialogue_text = "山上要是有人回铃，在这里也听得见吗？"
		for npc in [$GuideNpc,$SmithNpc,$ChildNpc]: npc.response_flag = ""
		return
	_player.attack_performed.connect(_try_call)
	_write_rescue_reply()
	_refresh_collection_memorials()
	if not GameManager.has_story_flag(_ENDING_VILLAGE_INTRO_FLAG):
		_remember_homecoming.call_deferred()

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
	_reply.tween_interval(1.04)
	if not StoryLogManager.is_read("under_lake_signal"): return
	for i in [2, 3]:
		_reply.tween_callback(_echo.bind(i))
		_reply.tween_interval(0.52)
	_reply.tween_callback(_remember_reply)
	if Relay.paired():
		# The first two notes always come from the same stations. The answering
		# wave runs down the village wire without interrupting the skier.
		for i in [4, 3, 2, 1, 0]:
			_reply.tween_callback(_flash.bind(i))
			_reply.tween_interval(0.16)
		_reply.tween_callback(SoundManager.play_home_bell.bind(false))

func _echo(station: int) -> void:
	SoundManager.play_home_bell(true)
	_flash(station)


func _flash(station: int) -> void:
	var lamp := _lamps[station]
	lamp.lamp.set_lit(true)
	lamp.modulate = Color(1.6, 1.38, 1.12)
	var fade := lamp.create_tween()
	fade.tween_property(lamp, "modulate", Color.WHITE, 0.46)
	fade.tween_callback(lamp.lamp.set_lit.bind(lamp.lit))

func _remember_reply() -> void:
	if GameManager.has_story_flag("home_bell_answered"): return
	GameManager.set_story_flag("home_bell_answered")
	_write_rescue_reply()
	if not $ReplyLedger.is_unread():
		$ReplyLedger.mark_read(false)
	SaveSystem.save()

func _write_rescue_reply() -> void:
	var finds := PackedStringArray()
	for route: Dictionary in preload("res://scripts/systems/RescueRouteData.gd").ROUTES.values():
		if StoryLogManager.is_read("rescue_%s_record" % route.id):
			finds.append(route.object)
	var ledger = $ReplyLedger
	var opening := "桌上只有两只空碗。明天我们从山脚开始，替第一段路系上红布。" if finds.is_empty() else "你摊开路上抄下的记号：%s。孩子挑了第一站，说下次也要认给师父看。" % "、".join(finds)
	var answer := "隔壁响了一声。你回了两声。"
	if GameManager.has_story_flag("home_bell_answered"):
		answer = "你敲了一声长铃。风门、矿井，两盏灯依次亮了。原来山那头也有人守着。"
	if Relay.paired():
			answer += "又有一线灯火从雪峰一路亮到我家窗下。"
	ledger.note_text = opening + "\n" + answer + "楼下传来师父的声音：「这次你坐着，我盛汤。」"
	ledger.body_label.text = ledger.note_text

func _remember_homecoming() -> void:
	if SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
	else:
		await get_tree().process_frame
	if get_tree().current_scene != self:
		return
	StoryLogManager.record_entry("firelight_home", "门开着", _build_intro_quote(), "山脚村庄", "归途", false)
	GameManager.set_story_flag(_ENDING_VILLAGE_INTRO_FLAG, true)
	SaveSystem.save()

func _build_intro_quote() -> String:
	var lines: Array[String] = [_ENDING_VILLAGE_INTRO]
	if GameManager.has_story_flag(_MENTOR_ACTION_COMPLETE_FLAG):
		lines.append("把五张旧记录摊开，师父留的那些折返线终于连起来了。她画的是一条回来吃饭的路。")
	if GameManager.has_story_flag(_LOCKKEEPER_COMPLETE_FLAG):
		lines.append("三位守锁者的名字被刻回村口，不再只被叫作怪物。")
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		lines.append("你找回的旧路线已经画进新地图，第一面开路人旗正在炉边晾干。")
	return "\n".join(lines)

func _hang_station_lamps() -> void:
	# The five hanging stations fit between the two carved posts under the gallery.
	var wire := Line2D.new()
	wire.name = "VillageSignalWire"
	wire.width = 1.35
	wire.antialiased = true
	wire.default_color = Color("#8d7252")
	wire.z_index = -4
	add_child(wire)
	var start: Vector2 = $ReplyBalcony.position + Vector2(35, 36)
	var end: Vector2 = $ReplyBalcony.position + Vector2(310, 36)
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
		lamp.position = knot + Vector2(0.0, 17.5)
		wire.add_child(lamp)
		_lamps.append(lamp)
		if Prints.replied(i):
			const Art := preload("res://scripts/systems/AlpineStructures.gd")
			var ribbon := Art.place(lamp, "RedThread", Art.STREAMER, Vector2(1, -12), Vector2(31, 16))
			ribbon.rotation = 0.34
		if lamp.lit:
			replies.append(_RETURN_LAMP.STATIONS[i])
	wire.add_point(end)
	var child = $ChildNpc
	var reply := "一盏也没亮。小孩把手灯塞给你：「那明天我们一起去挂第一盏。」"
	if not replies.is_empty():
		reply = "「%s。」孩子仰着头，一盏一盏地数。\n「亮着的地方，送药的车就不用摸黑走了。」" % "、".join(replies)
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

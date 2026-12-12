extends "res://scripts/systems/BaseMap.gd"

const _ENDING_VILLAGE_INTRO_FLAG := "ending_village_intro_seen"
const _TRAIL_COMPLETE_FLAG := "hidden_cache_trail_complete"
const _MENTOR_ACTION_COMPLETE_FLAG := "mentor_action_line_complete"
const _LOCKKEEPER_COMPLETE_FLAG := "three_lockkeeper_records_complete"
const _RETURN_LAMP := preload("res://scripts/systems/ReturnLamp.gd")
const _ENDING_VILLAGE_INTRO := "山脚没有欢呼。\n只是有人把门打开，让炉火照到雪路上。\n风停以后，雪山终于像一座可以回望的山。"

func _ready() -> void:
	get_tree().paused = false
	GameManager.player_hp = GameManager.player_max_hp
	super._ready()
	$WorldArt.hide()
	$Ground/GroundVisual.hide()
	var vista := preload("res://scripts/systems/FoothillVista.gd").new()
	vista.village = true
	vista.z_index = -7
	add_child(vista)
	var art := preload("res://scripts/systems/AlpineStructures.gd")
	$DoorStep/Visual.hide()
	art.place($DoorStep,"StoneStep",art.PLANK,Vector2(0,5),Vector2(220,17))
	for pair in [[$TrailblazerBanner,art.PENNANT,Vector2(75,108)],[$LockkeeperMemorial,art.CAIRN,Vector2(106,86)]]:
		for child in pair[0].get_children(): child.hide()
		art.place(pair[0],"Marker",pair[1],Vector2(0,676-pair[0].position.y),pair[2])
	for npc in [$GuideNpc,$SmithNpc,$ChildNpc]:
		var citizen := Sprite2D.new()
		citizen.texture = preload("res://assets/generated/foregrounds/foothill_residents.webp")
		citizen.hframes = 3
		citizen.frame = [$GuideNpc,$SmithNpc,$ChildNpc].find(npc)
		citizen.scale = Vector2.ONE*0.31
		citizen.offset.y = -154
		citizen.position.y = -4
		citizen.z_index = 2
		npc.get_node("VisualRoot").hide()
		npc.add_child(citizen)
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
	_write_rescue_reply()
	_refresh_collection_memorials()
	if not GameManager.has_story_flag(_ENDING_VILLAGE_INTRO_FLAG):
		_play_intro_quote.call_deferred()

func _write_rescue_reply() -> void:
	var finds := PackedStringArray()
	for route: Dictionary in preload("res://scripts/systems/RescueRouteData.gd").ROUTES.values():
		if StoryLogManager.is_read("rescue_%s_record" % route.id):
			finds.append(route.object)
	var ledger = $ReplyLedger
	var opening := "桌上只有两只空碗。明天我们从山脚开始，替第一段路系上红布。" if finds.is_empty() else "你摊开路上抄下的记号：%s。孩子挑了第一站，说下次也要认给师父看。" % "、".join(finds)
	ledger.note_text = opening + "\n隔壁响了一声。你回了两声。楼下传来师父的声音：「这次你坐着，我盛汤。」"
	ledger.body_label.text = ledger.note_text

func _play_intro_quote() -> void:
	if SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
	else:
		await get_tree().process_frame
	if get_tree().current_scene != self:
		return
	await SceneManager.show_story_quote(_build_intro_quote(), 7.2)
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
	# The wire sags between the two actual roofs. Each socket stays in place, lit or dark.
	var wire := Line2D.new()
	wire.name = "VillageSignalWire"
	wire.width = 2.5
	wire.antialiased = true
	wire.default_color = Color("#4c5661")
	wire.z_index = -4
	add_child(wire)
	wire.add_point(Vector2(240, 564))
	var replies := PackedStringArray()
	for i in range(_RETURN_LAMP.FLAGS.size()):
		var t := float(i + 1) / 6.0
		var knot := Vector2(lerpf(240.0, 992.0, t), lerpf(564.0, 550.0, t) + 100.0 * t * (1.0 - t))
		wire.add_point(knot)
		var lamp := _RETURN_LAMP.new()
		lamp.station = i
		lamp.hanging = true
		lamp.position = knot + Vector2(0.0, 28.0)
		wire.add_child(lamp)
		if lamp.lit:
			replies.append(_RETURN_LAMP.STATIONS[i])
	wire.add_point(Vector2(992, 550))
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

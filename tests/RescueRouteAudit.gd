extends "res://tests/SkiTraversalAudit.gd"

const ROUTES := preload("res://scripts/systems/RescueRouteData.gd").ROUTES

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("RescueRouteAudit writes room progress and needs a disposable QA profile")
		get_tree().quit(2)
		return
	var cabin = load("res://scenes/maps/IntroCabin.tscn").instantiate()
	cabin.area_title = ""
	add_child(cabin)
	var apprentice: CharacterBody2D = cabin.get_node("Player")
	var bell: Area2D = cabin.get_node("PracticeBell")
	await _frames(15)
	Input.action_press("attack")
	await _frames(12)
	Input.action_release("attack")
	_expect(is_zero_approx(bell.rotation) and not cabin._answer, "a missed swing cannot ring the loft bell")
	await _frames(32)
	await _ski(apprentice,172)
	await _hop_toward("move_right",27)
	await _ski(apprentice,390)
	await _hop_toward("move_right",25)
	await _ski(apprentice,550)
	await _hop_toward("move_right",26)
	await _ski(apprentice,782)
	_expect(apprentice.position.y<560 and InteractionFocus.focused == cabin.get_node("KnotSketch"),"cabin loft teaches the knot using only normal jumps: "+str(apprentice.position))
	var health := GameManager.player_hp
	await _ski(apprentice, 805)
	Input.action_press("move_right")
	await _frames(2)
	Input.action_release("move_right")
	Input.action_press("attack")
	await _frames(12)
	Input.action_release("attack")
	_expect(bell.rotation < -0.01, "an actual swing from the sketch reaches the red knot")
	await _frames(93)
	_expect(is_zero_approx(bell.rotation) and GameManager.player_hp == health, "the second chime settles without contact damage")
	_expect(not StoryLogManager.is_read("rescue_knot_sketch") and not InteractionFocus.has_open_panel(),
			"the chime is not a forced reading or a quest")
	await _ski(apprentice, 918)
	_expect(apprentice.position.x > 900 and apprentice.position.y < 560, "the hanging bell does not block the loft")
	cabin.free()
	await _frames(2)
	for chapter: String in ROUTES:
		await _traverse(chapter)
		if chapter in ["TestMap","GlacierMaze"]:
			_expect(GameManager.has_story_flag(StoryLogManager.LENS_FLAG)==(chapter=="GlacierMaze"),"the two halves of the receipt reunite only after both hidden letters")
	var village = load("res://scenes/maps/EndingVillage.tscn").instantiate()
	GameManager.set_story_flag("descent_homecoming_complete",true)
	GameManager.set_story_flag("ending_village_intro_seen",true)
	add_child(village)
	var friends := [village.get_node("ForgeFriend"), village.get_node("PostFriend")]
	var voices := friends.map(func(npc): return npc.get_resolved_dialogue())
	_expect(voices[0] != voices[1] and village._crew.size() == 2, "two riders get back to the bell gallery")
	for route: Dictionary in ROUTES.values():
		_expect(village.get_node("ReplyLedger").note_text.contains(route.object), "village remembers " + route.id)
	var returnee: CharacterBody2D = village.get_node("Player")
	await _ski(returnee,824)
	await _hop_toward("move_right",27)
	await _ski(returnee,905)
	await _hop_toward("move_left",27)
	await _ski(returnee,655)
	_expect(returnee.position.y<508 and InteractionFocus.focused == village.get_node("ReplyLedger"),"village balcony is reachable from street: "+str(returnee.position))
	await _ski(returnee, 617)
	Input.action_press("move_left")
	Input.action_press("attack")
	await _frames(3)
	Input.action_release("attack")
	Input.action_release("move_left")
	await _frames(9)
	_expect(absf(village.get_node("AnswerBell").swing) > 0.1, "the home bell can ring without both keepsakes")
	for npc in friends:
		_expect(npc.get_resolved_dialogue() not in voices, "a local answer without a distant reply")
	var together := 0
	for tick in 44:
		await _frames(1)
		if village._crew.all(func(friend): return friend._pose % 4 == 2 and friend._rope.visible and friend._rope.modulate.a > 0.5):
			together += 1
	_expect(together >= 4, "both friends take up the line before it goes slack")
	await _frames(98)
	for friend in village._crew:
		_expect(not friend._rope.visible and friend._pose % 4 == 0, "the rope goes slack")
	_expect(not GameManager.has_story_flag("home_bell_answered"), "no distant answer until both keepsakes have been found")
	village.free()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("RESCUE_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _read_shutter(chapter: String, player: CharacterBody2D, door: Area2D, talk: Control) -> void:
	Input.action_press("brake")
	player.travel_rescue_passage(door.global_position + Vector2.UP * 31)
	await _frames(19)
	Input.action_release("brake")
	var start := player.global_position
	var hp := GameManager.player_hp
	_press_interact()
	await _frames(242)
	_expect(talk.visible and talk.actor == door and "后门" in talk.speaker.text and "里面" in talk.line.text,
			chapter + " leave both directions on screen until dismissed")
	_expect(player.global_position.distance_to(start) < 12 and InteractionFocus.focused == door and hp == GameManager.player_hp,
			chapter + " dry footing out of combat and cold while inspecting the shutter")
	_press_interact()
	await _frames(28)
	_expect(not talk.visible and door.locked(), chapter + " reading once cannot lift the latch")
	Input.action_press("move_left")
	await _frames(18)
	Input.action_release("move_left")
	_expect(player.global_position.x < start.x - 18, chapter + " turn away from the shutter")


func _traverse(chapter: String) -> void:
	var map = load("res://scenes/maps/%s.tscn" % chapter).instantiate()
	map.area_title = ""
	add_child(map)
	var path = map.get_node("RescuePassage")
	var player: CharacterBody2D = map.get_node("Player")
	var west = path.get_node("TrailMouth")
	var east = path.get_node("Shutter")
	var exit = path.get_node("InsideLatch")
	var note = path.get_node("Witness")
	var id := String(path.design.id)
	var loft := "rescue_%s_loft" % id
	var hall := "rescue_%s_hall" % id
	await _frames(4)
	GameManager.set_story_flag(exit.unlock_flag,false)
	_expect(east.locked(),chapter + ": surface latch cannot be used before opening inside")
	await _read_shutter(chapter, player, east, map.get_node("HUD").dialogue)
	if id == "sail":
		_expect(path.position.x == 4100, "the relocated sail entrance keeps existing interior chart cells")
		# Approach on the lake bed; GrandTour returns from the upper survey bridge.
		player.travel_rescue_passage(Vector2(4300, 780))
		await _frames(8)
		await _ski(player, west.global_position.x)
	else:
		player.travel_rescue_passage(west.global_position + Vector2.UP*31)
	Input.action_press("brake")
	await _frames(30)
	Input.action_release("brake")
	_expect(player.is_on_floor() and InteractionFocus.focused == west,chapter + ": surface entrance stands on reachable snow; player %s door %s focus %s" % [player.position,west.global_position,InteractionFocus.focused])
	_press_interact()
	await _frames(40)
	_expect(GameManager.current_room_id == hall,chapter + ": entered the lower room with one interaction")
	if GameManager.current_room_id != hall:
		map.free()
		await _frames(2)
		return
	var mini = map.get_node("HUD/Minimap")
	_expect(mini._survey.runs.has(loft) and mini._survey.runs.has(hall),chapter + ": both heights have charted, physical terrain")
	_expect(not mini._is_position_in_discovered_room(note.global_position),chapter + ": lower room does not reveal hidden document")
	var raised: float = path.design.upper + path.position.y
	match String(path.design.access):
		"lift":
			var lift = path.get_node("Basket")
			await _ski(player,lift.survey_track()[0].x)
			Input.action_press("brake")
			for i in 880:
				await get_tree().physics_frame
				if player.is_on_floor() and player.position.y <= raised-14:
					break
			Input.action_release("brake")
		"ramp":
			var ramp = path.get_node("MailChute")
			await _ski(player,ramp.global_position.x-30)
			await _hop_toward("move_right",16)
		"return_ramp":
			var ramp = path.get_node("Foldback")
			await _ski(player,ramp.global_position.x+ramp.profile[-1].x+38)
			await _hop_toward("move_left",16)
	await _ski(player,note.global_position.x)
	_expect(GameManager.current_room_id == loft and InteractionFocus.focused == note,
		chapter + ": upper route reaches document, rider "+str(player.global_position))
	_press_interact()
	await get_tree().process_frame
	if note.has_open_panel():
		_press_interact()
		await get_tree().process_frame
	_expect(StoryLogManager.is_read(note.entry_id),chapter + ": witness enters journal through read input")
	await _ski(player,exit.global_position.x)
	_expect(InteractionFocus.focused == exit,chapter + ": far latch reachable along lower trail")
	_press_interact()
	await _frames(40)
	_expect(not east.locked() and player.global_position.distance_to(east.global_position)<100 and player.is_on_floor(),chapter + ": latch opens on solid ground before campaign gate; rider %s mouth %s" % [player.position,east.global_position])
	_press_interact()
	await _frames(40)
	_expect(GameManager.current_room_id == hall,chapter + ": opened loop works in reverse")
	_expect(not GameManager.has_story_flag("boss3_defeated") and not GameManager.has_story_flag("final_boss_defeated"),chapter+": route never grants boss flags")
	map.free()
	await _frames(2)
	var revisit = load("res://scenes/maps/%s.tscn" % chapter).instantiate()
	revisit.area_title = ""
	add_child(revisit)
	_expect(not revisit.get_node("RescuePassage/Shutter").locked(),chapter+": opposite latch stays open on revisit")
	revisit.free()
	await _frames(2)

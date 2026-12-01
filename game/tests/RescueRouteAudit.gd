extends Node

const ROUTES := preload("res://scripts/systems/RescueRouteData.gd").ROUTES
var failures: Array[String] = []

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
	await _frames(15)
	await _ski(apprentice,172)
	await _hop_toward("move_right",27)
	await _ski(apprentice,390)
	await _hop_toward("move_right",25)
	await _ski(apprentice,550)
	await _hop_toward("move_right",26)
	await _ski(apprentice,782)
	_expect(apprentice.position.y<560 and InteractionFocus.focused == cabin.get_node("KnotSketch"),"cabin loft teaches the knot using only normal jumps: "+str(apprentice.position))
	cabin.free()
	await _frames(2)
	for chapter: String in ROUTES:
		await _traverse(chapter)
	var village = load("res://scenes/maps/EndingVillage.tscn").instantiate()
	GameManager.set_story_flag("ending_village_intro_seen",true)
	add_child(village)
	for route: Dictionary in ROUTES.values():
		_expect(village.get_node("ReplyLedger").note_text.contains(route.object), "village remembers " + route.id)
	var returnee: CharacterBody2D = village.get_node("Player")
	await _ski(returnee,824)
	await _hop_toward("move_right",27)
	await _ski(returnee,905)
	await _hop_toward("move_left",27)
	await _ski(returnee,655)
	_expect(returnee.position.y<508 and InteractionFocus.focused == village.get_node("ReplyLedger"),"village balcony is reachable from street: "+str(returnee.position))
	village.free()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("RESCUE_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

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
	player.travel_rescue_passage(west.global_position + Vector2.UP*31)
	Input.action_press("brake")
	await _frames(30)
	Input.action_release("brake")
	_expect(player.is_on_floor() and InteractionFocus.focused == west,chapter + ": surface entrance stands on reachable snow; player %s door %s focus %s" % [player.position,west.global_position,InteractionFocus.focused])
	_press_interact()
	await _frames(8)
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
	await _frames(10)
	_expect(not east.locked() and player.global_position.distance_to(east.global_position)<100 and player.is_on_floor(),chapter + ": latch opens on solid ground before campaign gate; rider %s mouth %s" % [player.position,east.global_position])
	_press_interact()
	await _frames(8)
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

func _ski(p: CharacterBody2D, x: float) -> void:
	for i in 1450:
		var dx := x-p.position.x
		var vx := p.velocity.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_release("brake")
		if absf(dx)<12 and absf(vx)<40 and p.is_on_floor():
			break
		if p.is_on_floor() and vx*dx>0 and absf(vx)>55 and vx*vx/1600 > absf(dx)-8:
			Input.action_press("brake")
		else:
			Input.action_press("move_right" if dx>0 else "move_left")
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_press("brake")
	await _frames(15)
	Input.action_release("brake")

func _hop_toward(action: String, frames: int) -> void:
	Input.action_press(action)
	Input.action_press("jump")
	await _frames(frames)
	Input.action_release("jump")
	Input.action_release(action)

func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

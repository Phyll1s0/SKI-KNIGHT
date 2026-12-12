extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("BackMountainAudit requires a disposable profile")
		get_tree().quit(2)
		return
	for chapter: String in preload("res://scripts/systems/RescueRouteData.gd").ROUTES:
		await _visit(chapter)
	await _frames(140)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("BACK_MOUNTAIN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _visit(chapter: String) -> void:
	var map = load("res://scenes/maps/"+chapter+".tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var path = map.get_node("RescuePassage")
	var rear = path.get_node("BackMountain")
	var door = path.get_node("DeepMouth")
	var p = map._player
	var mini = map.get_node("HUD/Minimap")
	var goal = rear.get_node("Keepsake")
	_expect(goal.visual_root.part >= goal.Hardware.Part.POSTMARK and goal.visual_root.visible,
		chapter + ": rear collectible is a distinct physical object")
	var wall_position: Vector2 = rear.distant_wall.position
	_expect(rear.distant_wall.get_rect().size.x * rear.distant_wall.scale.x >= rear.bed[-1].x, chapter+": wall spans the entire passage")
	await _frames(12)
	p.travel_rescue_passage(path.get_node("WayBack").global_position+Vector2.UP*25)
	await _ski(p,door.global_position.x)
	_expect(InteractionFocus.focused==door and not mini.panel.visible,chapter+": lower lane leads to the recessed mouth")
	_press_interact()
	await _frames(10)
	_expect(p.is_traversing_depth() and p.sprite.scale.x<p._BASE_SPRITE_SCALE.x and not mini.panel.visible,chapter+": knight recedes before camera handoff")
	_press_interact()
	await _frames(32)
	var low_id := "rescue_%s_back" % path.design.id
	_expect(GameManager.current_room_id==low_id and p.is_on_floor() and not p.is_traversing_depth(),chapter+": a second input cannot bounce the skier across the threshold")
	_expect(not GameManager.is_room_discovered(map.scene_file_path,low_id+"_ledge"),chapter+": crossing the mouth does not give away the upper cache")
	var x: float = rear.global_position.x
	match rear.station:
		"mail","crown","echo":
			var lip: Vector2 = rear.route.decks[0][0]
			await _ski(p,x+lip.x-24)
			await _hop_toward("move_right",28)
			if rear.station=="crown":
				await _ski(p,x+849)
				await _hop_toward("move_right",35)
			elif rear.station=="echo":
				await _ski(p,x+612)
				await _hop_toward("move_right",34)
		"sail":
			await _ski(p,x+1860)
			await _hop_toward("move_left",30)
		"thaw":
			var lift = rear.get_node("GaugeBasket")
			await _ski(p,lift.survey_track()[0].x)
			Input.action_press("brake")
			for i in 720:
				await get_tree().physics_frame
				if p.position.y < rear.global_position.y+378 and lift.position.x>659: break
			Input.action_release("brake")
	await _ski(p,goal.global_position.x)
	_expect(InteractionFocus.focused==goal and GameManager.current_room_id==low_id+"_ledge",chapter+": upper keepsake is reachable on skis: "+str(p.position))
	_press_interact()
	await _frames(4)
	_expect(GameManager.has_story_flag(goal.cache_id) and p._fieldwork_remaining>0.0,chapter+": gathering earns the object and plays a grounded reach")
	if chapter=="TestMap":
		var peek := InputEventAction.new()
		peek.action="toggle_minimap"
		peek.pressed=true
		get_viewport().push_input(peek)
		_expect(mini.panel.visible,"a bound press opens the pocket map")
		peek.pressed=false
		get_viewport().push_input(peek)
		_expect(not mini.panel.visible,"releasing the same key stows it without another press")
		peek.pressed=true
		get_viewport().push_input(peek)
		mini.open_full_map()
		_expect(mini.full_map.is_open() and not mini.panel.visible,"the regional atlas replaces a held peek")
		mini.full_map.close_map()
		_expect(not mini.panel.visible,"closing the atlas never pins the pocket map")
		peek.pressed=false
		get_viewport().push_input(peek)
	_expect(rear.distant_wall.position.is_equal_approx(wall_position),chapter+": near wall stays anchored while the skier climbs")
	var exit = path.get_node("RearExit")
	await _ski(p,exit.global_position.x)
	_expect(InteractionFocus.focused==exit and p.is_on_floor(),chapter+": upper path drops into the continuous lower track: "+str(p.position))
	_press_interact()
	await _frames(40)
	_expect(GameManager.current_room_id=="rescue_%s_loft" % path.design.id and not mini.panel.visible,chapter+": emerges at the front gallery, HUD still clear: "+str(p.position))
	_press_interact()
	await _frames(40)
	_expect(GameManager.current_room_id==low_id,chapter+": rear loop is usable in reverse")
	_expect(not GameManager.has_story_flag("boss3_defeated") and not GameManager.has_story_flag("final_boss_defeated"),chapter+": no gate flag awarded")
	get_tree().current_scene=self
	map.free()
	await _frames(4)

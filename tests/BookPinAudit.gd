extends Node2D

const Chart := preload("res://scripts/ui/MountainChart.gd")
const Places := preload("res://scripts/ui/ChartPlaces.gd")
const Passes := preload("res://scripts/systems/KnownPasses.gd")
const POST := "res://scenes/maps/ForestPost.tscn"
const CAMP := "res://scenes/maps/TestMap.tscn"
var failures := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("PIN_FAIL ", reason)
		failures += 1


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


func _tap(button: int) -> void:
	for down in [true, false]:
		var press := InputEventJoypadButton.new()
		press.button_index = button
		press.pressed = down
		get_viewport().push_input(press, true)


func _click(at: Control) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at.get_global_rect().get_center()
	InputMap.action_add_event("skill", click)
	for down in [true, false]:
		var press := click.duplicate() as InputEventMouseButton
		press.pressed = down
		get_viewport().push_input(press, true)
	InputMap.action_erase_event("skill", click)


func _chart(room: String, at := Vector2.ZERO, region := POST) -> void:
	GameManager.discover_room(region, room)
	GameManager.chart_ground(region, room, at)


func _slots() -> void:
	var zones := ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]
	var destinations := ["red_platform", "life_station", "paper_wing", "organ_loft", "old_mark"]
	for i in SaveSystem.SLOT_COUNT:
		SaveSystem.select_slot(i + 1)
		GameManager.clear_room_progress()
		var zone: String = zones[i]
		var room: String = destinations[i]
		var scene := "res://scenes/maps/%s.tscn" % zone
		_chart(room, Vector2.ZERO, scene)
		_chart("other", Vector2.ZERO, scene)
		SaveSystem.save()
		_check(GameManager.mark_destination(zone, room), "write destination " + zone)
		SaveSystem.save_room_progress_only()
	for i in SaveSystem.SLOT_COUNT:
		SaveSystem.select_slot(i + 1)
		var data := SaveSystem._read_slot()
		SaveSystem.apply_progress(data, true)
		_check(GameManager.atlas_goal == zones[i] and GameManager.atlas_room == destinations[i], "slot isolation")
		var scene := "res://scenes/maps/%s.tscn" % zones[i]
		GameManager.enter_room(scene, "other", "")
		_check(GameManager.atlas_room == destinations[i], "a regional border isn't the room")
		GameManager.enter_room(scene, destinations[i], "")
		_check(GameManager.atlas_room == "" and GameManager.atlas_goal == "", "release on arrival")
		for bad in ["never_seen", false, 12, ["other"]]:
			data.atlas_room = bad
			SaveSystem.apply_progress(data)
			_check(GameManager.atlas_goal == "" and GameManager.atlas_room == "", "bad room cannot broaden a pin")
		data.erase("atlas_room")
		SaveSystem.apply_progress(data)
		_check(GameManager.atlas_goal == zones[i] and GameManager.atlas_room == "", "old mountain bookmark")
	GameManager.clear_room_progress()
	SaveSystem.select_slot(1)


func _legacy() -> void:
	var entry := {"id":"rail_letter", "title":"旧信", "body":"半颗绿星。", "source":"旧站"}
	StoryLogManager.deserialize({"entries":{"rail_letter":entry}})
	_check(StoryLogManager.get_entry("rail_letter").origin == ["ForestPost", "red_platform"], "old postmark")
	_check(not GameManager.mark_destination("ForestPost", "red_platform"), "reading does not grant sight")
	_chart("fir_line")
	_chart("siding")
	_chart("red_platform")
	_chart("east_post", Vector2.ZERO, CAMP)
	_chart("training_yard", Vector2.ZERO, CAMP)
	_check(GameManager.mark_destination("ForestPost", "red_platform"), "survey enables pin")
	_check(not GameManager.mark_destination("ForestPost", "mail_pit"), "unseen secret")
	_check(GameManager.atlas_room == "red_platform", "invalid choice leaves pin intact")
	GameManager.mark_destination("")


func _page(map) -> void:
	var book = get_tree().get_first_node_in_group("story_log_ui")
	var mini = map.get_node("HUD/Minimap")
	var chart: FullMap = mini.full_map
	var door = map.active.gates.siding
	var room: String = map.active.route.id
	StoryLogManager.record_entry("loose_leaf", "散页", "灯。", "来处", "信", false)
	GameManager.enter_room(POST, "siding", "")
	StoryLogManager.record_entry("loose_leaf", "散页", "灯。", "来处", "信", false)
	_check(StoryLogManager.get_entry("loose_leaf").origin == ["ForestPost", room], "keep first place")
	GameManager.enter_room(POST, room, "")
	StoryLogManager.bookmark = "rail_letter"
	SaveSystem.save()
	GameManager.gold += 15
	GameManager.player_hp -= 11
	var gold := GameManager.gold
	var hp := GameManager.player_hp
	book.open_log()
	await _settle()
	_check(book._pin.visible and not book._pin.marked, "old page now has an address")
	_click(book._detail_meta)
	await _settle()
	_check(chart.visible and not book.visible and chart.get_selected_room_id() == "red_platform", "peek at the room")
	_check(GameManager.atlas_goal.is_empty(), "preview only")
	_tap(JOY_BUTTON_B)
	await _settle()
	_check(book.visible and not chart.visible and get_tree().paused, "back to the bound note")
	_tap(JOY_BUTTON_Y)
	_check(book._pin.marked and GameManager.atlas_room == "red_platform", "pad pin")
	var disk := SaveSystem._read_slot()
	_check(disk.gold == gold - 15 and disk.player_hp == hp + 11 and disk.atlas_room == "red_platform", "map-only write")
	_click(book._pin)
	_check(GameManager.atlas_goal.is_empty(), "single click with a rebound skill")
	_click(book._pin)
	book.close_log()
	await _settle()
	var blank := Passes.next_exit(POST, room, mini._rooms, door.global_position)
	_check(blank.is_empty(), "a stamped letter is not a key")
	GameManager.set_story_flag("rail_letter")
	await _settle()
	var step := Passes.next_exit(POST, room, mini._rooms, door.global_position)
	_check(step.get("at") == door.global_position, "follow the short siding after the bag has been delivered")
	_check(mini._step.is_empty() and not is_instance_valid(mini._pin), "no exact mark for an unseen sill")
	_chart(room, door.global_position)
	_check(Places.encounter(POST, door.global_position + Vector2.UP * 24, mini._points), "encounter the gate")
	mini._invalidate()
	await _settle()
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == door, "one physical clasp")
	chart.open_map()
	await _settle()
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	await _settle()
	_check(chart._selected_room_id == room and chart._arrival.distance_to(door.global_position) < 40, "zoom to this end")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	await _settle()
	_check(chart._selected_room_id == "red_platform", "return to the thread")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	await _settle()
	chart._pan_by(Vector2(-1800, 0))
	_check(not chart._pan.is_zero_approx(), "pan the signed snowfield")
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _settle()
	_check(chart.is_open() and chart._pan.is_zero_approx() and not chart._arrival.is_finite()
			and chart.get_selected_room_id() == room, "recenter without closing the snowfield")
	_check(GameManager.atlas_room == "red_platform" and SaveSystem._read_slot().atlas_room == "red_platform",
			"looking at the skier leaves the saved destination alone")
	chart._pan_by(Vector2(-1800, 0))
	_click(chart._pin)
	await _settle()
	_check(GameManager.atlas_goal.is_empty() and not chart._pin.visible, "cancel from paper")
	_check(chart._pan.is_zero_approx() and chart.get_selected_room_id() == room, "unpin returns to the skier")
	chart.close_map()
	await _settle()
	_check(not is_instance_valid(mini._pin), "no marker without consent")
	var pause = map.get_node("HUD/PauseLayer/PauseOverlay")
	pause.open_menu()
	book.open_log()
	_tap(JOY_BUTTON_BACK)
	await _settle()
	_check(chart.visible and get_tree().paused and chart.layer > pause.get_parent().layer, "chart above pause")
	_tap(JOY_BUTTON_B)
	await _settle()
	book.close_log()
	_check(get_tree().paused and pause.visible, "leave the parent menu paused")
	pause.close_menu()
	for edge in map.book.routes.fir_line.exits:
		if edge.get("destination_scene", "") == CAMP:
			_chart(room, edge.position)
	chart.open_map()
	chart.preview_page("TestMap", "training_yard")
	_check(chart._atlas.visible and chart._atlas.selected == "TestMap", "preview another sheet")
	_check(GameManager.atlas_goal.is_empty(), "previewing another area does not plant a pin")
	_tap(JOY_BUTTON_A)
	_check(GameManager.atlas_room == "training_yard" and GameManager.atlas_goal == "TestMap", "keep the remote room")
	chart.close_map()


func _check_gate(mini, door: Node2D, here: String, zone: String, there: String, at: Vector2) -> void:
	GameManager.clear_room_progress()
	var scene: String = mini._scene_path
	_chart(here, door.global_position, scene)
	_chart(there, at, Passes.Saddles.scene_file(zone))
	GameManager.enter_room(scene, here, "")
	var label := "%s %s -> %s" % [scene.get_file(), door.name, there]
	_check(GameManager.mark_destination(zone, there), "pin " + label)
	mini._hang_clasp()
	_check(not is_instance_valid(mini._pin), "unvisited landmark " + label)
	var stop := door.global_position + Vector2.UP*24
	Places.encounter(scene, stop, mini._points)
	mini._hang_clasp()
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == door, "route clasp " + label)


# Exercise the live HUD update without advancing physics between sampled stops.
func _ski_to(mini, at: Vector2) -> void:
	mini._player.global_position = at
	get_tree().paused = false
	mini._process(1.0 / 60.0)
	get_tree().paused = true


func _new_ink(mini) -> void:
	GameManager.clear_room_progress()
	_chart("training_yard", Vector2(200, 656), CAMP)
	_chart("training_ridge", Vector2(2200, 656), CAMP)
	GameManager.enter_room(CAMP, "training_yard", "")
	_check(GameManager.mark_destination("TestMap", "training_ridge"), "pin a known ridge")
	_ski_to(mini, Vector2(200, 656))
	_check(mini._step.is_empty(), "no clasp over uncharted snow")
	_ski_to(mini, Vector2(1100, 656))
	var chart: FullMap = mini.full_map
	chart.open_map()
	_check(not chart._step.is_empty() and mini._step == chart._step, "new ink on the ramp reaches both charts")
	chart.close_map()


func _paired_mouths(mini, passage: Node2D) -> void:
	GameManager.clear_room_progress()
	var scene: String = mini._scene_path
	var west: Node2D = passage.get_node("WayBack")
	var east: Node2D = passage.get_node("InsideLatch")
	_chart("broken_bridge_well", passage.get_node("TrailMouth").global_position, scene)
	for mouth: Node2D in [west, east]:
		_chart("rescue_echo_hall", mouth.global_position, scene)
		Places.encounter(scene, mouth.global_position + Vector2.UP * 24, mini._points)
	GameManager.enter_room(scene, "rescue_echo_hall", "")
	_check(GameManager.mark_destination("IceCave", "broken_bridge_well"), "pin the well above both doors")
	_ski_to(mini, west.global_position + Vector2.UP * 24)
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == west, "west door first")
	var clasp: Sprite2D = mini._pin
	_ski_to(mini, west.global_position + Vector2(130, -24))
	_check(is_instance_valid(clasp) and mini._pin == clasp, "crossing a cell keeps the same clasp")
	var middle := west.global_position.lerp(east.global_position, 0.5) + Vector2.UP * 24
	_ski_to(mini, middle + Vector2.LEFT * 8)
	var cell: Vector2 = mini._last_ink
	mini._player.aboard_balloon = true
	_ski_to(mini, middle + Vector2.RIGHT * 8)
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == west, "no rerouting in flight")
	mini._player.aboard_balloon = false
	_ski_to(mini, middle + Vector2.RIGHT * 8)
	_check(mini._last_ink == cell and is_instance_valid(clasp) and mini._pin == clasp
			and clasp.get_parent() == east, "crossing the midpoint within one cell moves the same clasp")
	_ski_to(mini, east.global_position + Vector2.UP * 24)
	var chart: FullMap = mini.full_map
	chart.open_map()
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == east and mini._pin.modulate.a > 0.9
			and mini._step == chart._step, "both charts and the visible clasp follow the nearer east door")
	chart.close_map()
	_chart("blue_lantern_entrance", Vector2(250, 760), scene)
	GameManager.mark_destination("IceCave", "blue_lantern_entrance")
	_ski_to(mini, east.global_position + Vector2.UP * 24)
	_check(mini._step.is_empty() and not is_instance_valid(mini._pin), "no stale clasp for a disconnected goal")
	GameManager.mark_destination("IceCave", "broken_bridge_well")
	_ski_to(mini, east.global_position + Vector2.UP * 24)
	_check(is_instance_valid(mini._pin) and mini._pin.get_parent() == east, "repin without moving a cell")
	GameManager.enter_room(scene, "broken_bridge_well", "")
	_ski_to(mini, passage.get_node("TrailMouth").global_position + Vector2.UP * 24)
	_check(mini._step.is_empty() and not is_instance_valid(mini._pin), "leave no spare clasp on arrival")


func _landmarks() -> void:
	const Net := Passes.Saddles
	GameManager.set_story_flag("boss2_defeated")
	GameManager.set_story_flag("watchtower_frontcourt_shortcut")
	for flag in Net.DIAL.FLAGS:
		GameManager.set_story_flag(flag)
	for zone in ["TestMap","GlacierMaze","BlizzardHighlands","IceCave","SnowyPeak",Net.WEST]:
		GameManager.clear_room_progress()
		var map = load(Net.scene_file(zone)).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _settle()
		get_tree().paused = true
		var mini = map.get_node("HUD/Minimap")
		if zone == "TestMap":
			_check_gate(mini,map.get_node("PatrolPost"),"east_post","ForestPost","fir_line",Vector2.ZERO)
			_new_ink(mini)
		elif zone == "GlacierMaze":
			var east = map.get_node("EastCirque/PassSnowDoor")
			var west = map.get_node("EastCirque/WestSnowDoor")
			GameManager.set_story_flag(east.unlock_flag, false)
			_check_gate(mini, east, "cirque_pass", zone, "cirque_mouth", west.global_position)
			_check(GameManager.mark_destination(zone, "cirque_pass"), "pin the known east end")
			_check(Passes.next_exit(map.scene_file_path, "cirque_mouth", mini._rooms, west.global_position).is_empty(),
					"closed west latch cannot be followed")
			GameManager.set_story_flag(east.unlock_flag)
			_check_gate(mini, west, "cirque_mouth", zone, "cirque_pass", east.global_position)
		elif zone == Net.WEST:
			_check_gate(mini,map.get_node("TraverseCol"),"pack_col",Net.EAST,"north_col",Net.SADDLES[Net.EAST][1])
			var dial = map.get_node("TraverseDial")
			_check(dial.prompt_label.text == "穿过", "a short action at the unlocked dial")
			_check_gate(mini,dial,"pack_crown",Net.EAST,"north_rail",Vector2.ZERO)
		else:
			var well = map.get_node("MountainWell")
			for port in well.route.ports:
				var level := str(port[0])
				var outer := well.get_node("Trail"+level) as Node2D
				var inner := well.get_node("Well"+level) as Node2D
				var gallery := "rescue_"+String(well.route.key)+"_"+level
				_check_gate(mini,outer,port[1],zone,gallery,inner.global_position)
				_check_gate(mini,inner,gallery,zone,port[1],outer.global_position)
			if zone == "IceCave":
				_paired_mouths(mini, map.get_node("RescuePassage"))
			if zone == "BlizzardHighlands":
				_check_gate(mini,map.get_node("WatchtowerShortcutReturn"),"buried_watchtower",zone,
					"wind_column_rift", map.get_node("FrontcourtShortcutSeal").global_position)
			if zone in ["BlizzardHighlands", "SnowyPeak"]:
				var peak: bool = zone == "SnowyPeak"
				var leg := "rescue_crown" if peak else "rescue_flag"
				var home := "snow_king_arena" if peak else "second_lock_wind_gate"
				var host := "snow_king_arena" if peak else "wind_spur"
				GameManager.set_story_flag(leg + "_run_crossed")
				_check_gate(mini, map.get_node("RunReturn"), leg + "_run", zone, host, map.get_node("RunMouth").position)
				_check_gate(mini, map.get_node("RunFinish"), leg + "_roost", zone, home, map.get_node("RunBypass").position)
		get_tree().current_scene = self
		map.free()
		get_tree().paused = false
		await _settle()


func _run() -> void:
	TrailOptions.values.titles = false
	_slots()
	_legacy()
	var map = load(POST).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _settle()
	await _page(map)
	get_tree().current_scene = self
	map.free()
	GameManager.set_story_flag("forest_post_passed")
	await _landmarks()
	if failures == 0:
		print("BOOK_PIN_AUDIT_OK")
	get_tree().quit(int(failures > 0))

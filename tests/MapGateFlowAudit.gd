extends Node2D

const TEST_MAP_SCENE := preload("res://scenes/maps/TestMap.tscn")
const SKILL_GATE_SCENE := preload("res://scenes/systems/SkillGate.tscn")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const ENTRY_WORLD_RECT := Rect2(-580.0, -180.0, 8620.0, 1340.0)
const MAIN_ROOM_ORDER: Array[String] = [
	"training_yard",
	"training_ridge",
	"mountain_pass",
	"cedar_valley",
	"bell_shelter",
	"bell_hill",
	"lift_gorge",
	"glacier_pass",
	"post_cutting",
	"east_post",
]

var _failures: Array[String] = []
var _old_skills: Dictionary = {}
var _old_double_jump := false
var _old_ice_blade := false


class MockPlayer:
	extends CharacterBody2D

	func _ready() -> void:
		add_to_group("player")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_skills = SkillManager.unlocked_skills.duplicate(true)
	_old_double_jump = GameManager.has_double_jump
	_old_ice_blade = GameManager.has_ice_blade
	_test_entry_rooms_and_speed_sampling()
	_test_room_registration()
	await _test_skill_gate_preview_and_safety()
	await _test_frozen_mouth()
	await _test_rider_handoff()
	_restore_skills()
	if _failures.is_empty():
		print("MAP_GATE_FLOW_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("MAP_GATE_FLOW_AUDIT: %s" % failure)
	get_tree().quit(1)


func _test_entry_rooms_and_speed_sampling() -> void:
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var map = TEST_MAP_SCENE.instantiate()
	map._setup_map_rooms()
	var room_root := map.get_node_or_null("MapRooms")
	_expect(room_root != null, "TestMap creates its MapRooms root")
	if room_root == null:
		map.free()
		return
	var rooms := room_root.get_children()
	_expect(rooms.size() == 25, "the old dispatch office adds eight rooms over the ridge and rear kiln")
	var ids: Dictionary = {}
	for room in rooms:
		var data: Dictionary = room.get_room_data()
		var room_id := String(data.get("id", ""))
		ids[room_id] = true
		var camera_rect: Rect2 = data.get("camera_rect", Rect2())
		_expect(camera_rect.size.x >= VIEWPORT_SIZE.x, "%s camera covers the 1280px viewport width" % room_id)
		_expect(camera_rect.size.y >= VIEWPORT_SIZE.y, "%s camera covers the 720px viewport height" % room_id)
		_expect(camera_rect.position.x >= ENTRY_WORLD_RECT.position.x, "%s camera does not expose the left world edge" % room_id)
		_expect(camera_rect.end.x <= ENTRY_WORLD_RECT.end.x, "%s camera does not expose the right world edge" % room_id)
		for exit_data in data.get("exits", []):
			var exit_position: Vector2 = exit_data.get("position", Vector2.INF)
			_expect(_smallest_room_at(rooms, exit_position) != null, "%s exit %s lies in a declared room" % [room_id, String(exit_data.get("id", ""))])
	_expect(ids.size() == rooms.size(), "all TestMap room ids are unique")
	for id in ["rescue_mail_hall","rescue_mail_loft","rescue_mail_back","rescue_mail_back_ledge",
			"rescue_post_desk","rescue_post_sort","rescue_post_basin","rescue_post_haul",
			"rescue_post_rail","rescue_post_clock","rescue_post_roof","rescue_post_balcony"]:
		_expect(ids.has(id), "the postal branch has an independently charted "+id)
	_expect(_smallest_room_at(rooms, Vector2(6750, 308)).room_id == "mail_viaduct", "bridge is discovered independently of the snow cutting")
	_expect(_smallest_room_at(rooms, Vector2(6750, 830)).room_id == "post_cutting", "passing under the mailbag does not reveal its room")
	for required_id in MAIN_ROOM_ORDER:
		_expect(ids.has(required_id), "%s exists on the entry main route" % required_id)

	_expect(_smallest_room_at(rooms, Vector2(1295,656)).room_id == "snow_shed", "the covered west approach never flashes the ridge")
	_expect(_smallest_room_at(rooms, Vector2(1750,489)).room_id == "snow_shed", "the mezzanine is still indoors")
	_expect(_smallest_room_at(rooms, Vector2(1750,393)).room_id == "training_ridge", "the outside roof belongs to the exposed ridge")

	for speed in [580.0, 700.0, 850.0]:
		var visited: Array[String] = []
		var x := 1.0
		while x < ENTRY_WORLD_RECT.end.x - 1.0:
			var y := 680.0
			if x >= 1230 and x < 2160:
				var shed = map.get_node("Mountain")
				y = 380.0 if x >= 1620 and x <= 1743 else shed._height(shed.WEST if x<1620 else shed.EAST,x) - 24.0
			var room = _smallest_room_at(rooms, Vector2(x, y))
			_expect(room != null, "the %.0fpx/s route has no room gap at x=%.1f" % [speed, x])
			if room == null:
				break
			var room_id := String(room.get_room_data().get("id", ""))
			if visited.is_empty() or visited.back() != room_id:
				visited.append(room_id)
			x += speed / 60.0
		_expect(visited == MAIN_ROOM_ORDER, "the %.0fpx/s route visits all main rooms in order" % speed)

	for y in range(680, -120, -12):
		_expect(_smallest_room_at(rooms, Vector2(4600.0, float(y))) != null, "the observatory return path has no one-way room gap at y=%d" % y)
	map.free()
	_expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans,
		"sampling the entry rooms outside the tree leaves no orphan nodes")


func _smallest_room_at(rooms: Array, world_position: Vector2):
	var selected = null
	var selected_area := INF
	for room in rooms:
		if not room.contains_world_position(world_position):
			continue
		var rect: Rect2 = room.get_room_data().get("rect", Rect2())
		var area := rect.size.x * rect.size.y
		if selected == null or area < selected_area:
			selected = room
			selected_area = area
	_expect(MapRoom.at_point(rooms, world_position) == selected, "live room selection matches the survey at %s" % world_position)
	return selected


func _test_room_registration() -> void:
	var map = TEST_MAP_SCENE.instantiate()
	add_child(map)
	var rooms: Node = map.get_node("MapRooms")
	var shed: MapRoom = rooms.get_node("Room_snow_shed")
	var rider: CharacterBody2D = map.get_node("Player")
	rider.position = Vector2(1750, 489)
	map._refresh_room_membership()
	_expect(map._active_room == shed and shed.map_path == map.scene_file_path, "shelter belongs to the live map")
	rooms.remove_child(shed)
	_expect(map._active_room == null and not map._rooms.has(shed), "removing the active room clears its registration")
	rooms.add_child(shed)
	map._refresh_room_membership()
	_expect(map._active_room == shed and map._rooms.count(shed) == 1, "returning shelter registers exactly once")
	rider.position = Vector2(1750, 393)
	map._refresh_room_membership()
	_expect(map._active_map_room_id == "training_ridge", "the roof and the room below it remain distinct")
	var roof: MapRoom = rooms.get_node("Room_training_ridge")
	var other := MapRoom.new()
	other.room_rect = roof.room_rect
	rooms.add_child(other)
	rooms.move_child(other, 0)
	_expect(MapRoom.at_point(map._rooms, rider.position) == other, "equal areas follow tree order after reordering")
	_test_title_placement_contract(map)
	map.free()


func _test_title_placement_contract(map: Node) -> void:
	var enabled: bool = TrailOptions.values.titles
	TrailOptions.values.titles = true
	map.show_room_title("A")
	var old: Tween = map._room_title_tween
	map.show_room_title("B")
	var content: Control = map._room_title_content
	_expect(old != null and not old.is_valid(), "an old fade cannot remove the new title")
	_expect(content != null and content.get_child_count() == 1,
		"landmark descriptions stay in the atlas, off the discovery caption")
	if content != null:
		var title := content.get_child(0) as Label
		_expect(title != null and title.text == "B" and title.position == Vector2(32, 242),
			"the newest room title starts below the left HUD")
	TrailOptions.values.titles = enabled


func _test_skill_gate_preview_and_safety() -> void:
	for skill in SkillManager.unlocked_skills:
		SkillManager.unlocked_skills[skill] = false
	var gate = SKILL_GATE_SCENE.instantiate()
	gate.required_skill = SkillManager.Skill.CARVING
	gate.safe_side = 1
	gate.preview_distance = 108.0
	gate.safe_return_offset = 58.0
	gate.position = Vector2(400.0, 300.0)
	add_child(gate)
	gate.set_process(false)
	var player := MockPlayer.new()
	player.position = Vector2(418.0, 300.0)
	player.velocity = Vector2(850.0, 0.0)
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	await get_tree().process_frame
	var preview: Dictionary = gate.get_preview_data()
	_expect(not gate.is_gate_open(), "a missing ability keeps the physical gate closed")
	_expect(bool(preview.get("has_visual", false)) and int(preview.get("safe_side", 0)) == 1, "a locked gate shows a left-side preview and stop mark")
	_expect(not String(preview.get("hint", "")).is_empty(), "a locked gate exposes a clear requirement hint")
	gate._on_body_entered(player)
	_expect(player.global_position.x <= gate.global_position.x - gate.safe_return_offset + 0.1, "an 850px/s crossing is returned to the safe side")
	_expect(is_zero_approx(player.velocity.x), "gate safety correction removes velocity toward the seal")
	await get_tree().process_frame
	_expect(not gate.has_node("HintLabel") and InteractionFocus.caption.text == gate.hint_text
			and InteractionFocus.caption.binding.is_empty(), "failed crossing leaves one keyless clue on the HUD")

	SkillManager.unlock(SkillManager.Skill.CARVING)
	await get_tree().process_frame
	_expect(gate.is_gate_open(), "unlocking the required ability opens the gate immediately")
	_expect(gate.collision.disabled, "the opened gate disables its StaticBody collision")
	_expect(gate.blocked_hint().is_empty(), "no observation remains after unlocking")
	_expect(gate._approach_preview != null and not gate._approach_preview.visible, "the approach preview disappears after unlock")
	player.free()
	var gate_script = gate.get_script()
	gate.free()

	for scene_path in [
		"res://scenes/maps/BlizzardHighlands.tscn",
		"res://scenes/maps/IceCave.tscn",
		"res://scenes/maps/SnowyPeak.tscn",
	]:
		var map := (load(scene_path) as PackedScene).instantiate()
		var count := 0
		for item in map.find_children("*", "Area2D", true, false):
			if item.get_script() != gate_script: continue
			count += 1
			_expect(item.safe_side == 1, "%s returns to the reachable side" % map.get_path_to(item))
		_expect(count > 0, "%s has an ability gate" % scene_path.get_file())
		map.free()


func _test_frozen_mouth() -> void:
	var door = preload("res://scenes/systems/Portal.tscn").instantiate()
	door.target_scene = "res://scenes/maps/IceCave.tscn"
	door.required_story_flag = "test_frozen_mouth"
	door.activation_direction = "right"
	door.position = Vector2(400, 300)
	add_child(door)
	var player := MockPlayer.new()
	player.collision_layer = 2
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	player.add_child(shape)
	player.position = door.position + Vector2(70, -30)
	add_child(player)
	await get_tree().process_frame
	_expect(not InteractionFocus.caption.visible and not door.has_node("PortalLabel"),
			"passing a closed mouth does not label it")
	player.velocity = Vector2.LEFT * 270.0
	await _at_mouth(door, player, 0.0)
	_expect(door.overlaps_body(player) and door.blocked_hint().is_empty(),
			"no caption from the back of a one-way mouth")
	await _at_mouth(door, player, -70.0)
	player.velocity.x = 270.0
	await _at_mouth(door, player, 0.0)
	_expect(InteractionFocus.caption.text == "霜封" and InteractionFocus.caption.binding.is_empty(),
			"only a failed crossing briefly reveals frost, not a destination or requirement")
	door._process(1.8)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(door.blocked_hint().is_empty(), "waiting by the timber does not repeat the clue")
	_expect(not InteractionFocus.caption.visible, "the caption expires even while the skier stands still")
	await _at_mouth(door, player, -70.0)
	await _at_mouth(door, player, 0.0)
	_expect(not door.blocked_hint().is_empty(), "a new crossing can try the seal again")
	await _at_mouth(door, player, -70.0)
	_expect(door.blocked_hint().is_empty(), "retreat clears the clue")
	await _at_mouth(door, player, 0.0)
	door.required_story_flag = ""
	door.refresh_requirement_display()
	_expect(door.blocked_hint().is_empty(), "unsealing the exit clears the clue immediately")
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(not InteractionFocus.caption.visible, "a newly passable mouth does not keep old frost text")
	player.free()
	door.free()


func _test_rider_handoff() -> void:
	var old := MockPlayer.new()
	add_child(old)
	_expect(SceneManager.current_rider() == old, "cache a skier on the first lookup")
	var drop = preload("res://scenes/systems/EquipmentPickup.tscn").instantiate()
	drop.runtime_drop = true
	drop.pickup_delay = 0.05
	add_child(drop)
	await get_tree().create_timer(0.12).timeout
	_expect(is_instance_valid(drop) and drop._require_player_reenter, "no instant reclaim at the fall site")
	remove_child(old)
	_expect(SceneManager.current_rider() == null, "detaching the old map invalidates its still-live rider")
	var next := MockPlayer.new()
	next.position.x = 100
	add_child(next)
	_expect(SceneManager.current_rider() == next, "the replacement can be found before freeing the old skier")
	old.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_expect(is_instance_valid(drop) and not drop._require_player_reenter, "replacement left the drop radius")
	next.position.x = 40
	await get_tree().physics_frame
	await get_tree().physics_frame
	_expect(not is_instance_valid(drop), "pick up at the edge of the original radius")
	var note = preload("res://scenes/systems/PaperNote.tscn").instantiate()
	for visit in 2:
		add_child(note)
		await get_tree().process_frame
		await get_tree().process_frame
		_expect(note.can_focus() and InteractionFocus._targets.count(note) == 1, "one live note per visit")
		InteractionFocus._pending = note
		InteractionFocus._reach_left = InteractionFocus.REACH_WINDOW
		InteractionFocus.observe(note, "…")
		remove_child(note)
		_expect(not InteractionFocus._targets.has(note), "the unloaded note no longer competes for focus")
		_expect(InteractionFocus._pending == null and InteractionFocus._inspection == null,
			"an early press and a passing observation cannot follow a reattached note")
	note.free()
	next.free()
	_expect(SceneManager.current_rider() == null, "forget a freed skier")


func _at_mouth(door: Area2D, player: CharacterBody2D, offset: float) -> void:
	player.position = door.position + Vector2(offset, -30)
	# A move between draws reaches the Area2D on a later physics step.
	var inside := is_zero_approx(offset)
	for tick in 6:
		await get_tree().physics_frame
		if door.overlaps_body(player) == inside:
			break
	_expect(door.overlaps_body(player) == inside, "the rider crossed the portal boundary")
	await get_tree().process_frame
	await get_tree().process_frame


func _restore_skills() -> void:
	SkillManager.unlocked_skills = _old_skills.duplicate(true)
	GameManager.has_double_jump = _old_double_jump
	GameManager.has_ice_blade = _old_ice_blade


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

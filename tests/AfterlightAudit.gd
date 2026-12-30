extends "res://tests/PrintSlopeAudit.gd"

# Start on the original snow in each room. The progression under test is
# earned by moving, jumping and using the two props. The second, isolated
# pass deliberately starts at the last shelf to exercise reverse discovery.
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const Findings := preload("res://scripts/patrol/AfterlightArt.gd")
const Buttons := preload("res://tests/HomecomingAudit.gd")
var use_pad := false
var used := 0
var from_end := false


func _key(key: Key, down: bool) -> void:
	if use_pad:
		var event := InputEventJoypadButton.new()
		event.button_index = Buttons.BUTTONS[key]
		event.pressed = down
		Input.parse_input_event(event)
	else:
		super._key(key, down)


func _run() -> void:
	if not _print_isolated():
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	use_pad = OS.get_cmdline_user_args().has("controller")
	var blank := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	var visits := 0
	for reverse in [false, true]:
		from_end = reverse
		_hold([])
		SaveSystem.select_slot(2 if reverse else 1)
		SaveSystem.apply_progress(blank.duplicate(true), true)
		for i in 5:
			var index: int = 4 - i if reverse else i
			var id: String = Findings.KEYS[index]
			var course: Array = PRINT_COURSES[id]
			var area: String = course[0]
			var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
			var room: Dictionary = book.routes[id]
			label = id + ("/reverse" if reverse else "/climb")
			if reverse:
				# Pre-existing journal flags are a separate input to the
				# album. They must never manufacture an object.
				GameManager.set_story_flag(StoryLogManager.get_read_flag(room.exposure.plate))
				if not await _last_first(area, room):
					break
			elif not await _ride_print(area, room, course[1], 580):
				break
			visits += 1
		if not failures.is_empty() or not await _village():
			break
		print("AFTERLIGHT_VISIT ", SaveSystem.active_slot, " board=", use_pad, " count=", visits)
	_hold([])
	if SaveSystem.has_save():
		var first := SaveSystem.read_slot(1)
		var second := SaveSystem.read_slot(2)
		for i in 5:
			var key: String = Findings.FLAGS[i]
			var flag := StoryLogManager.get_read_flag(Plates.TRAIL[i])
			_expect(first.story_flags.get(key, false) and second.get("story_flags", {}).get(key, false),
					"both orders save " + key)
			_expect(not first.story_flags.get(flag, false) and second.get("story_flags", {}).get(flag, false),
					"plate states are slot-local")
	_expect(print_contacts == 21 and visits == 10 and used == 20, "missing print actions")
	for problem in failures:
		print("AFTERLIGHT_FAIL ", problem)
	if failures.is_empty():
		print("AFTERLIGHT_AUDIT_OK contacts=", print_contacts, " actions=", used, " pad=", use_pad)
	get_tree().quit(int(not failures.is_empty()))


func _at_print(room: Dictionary, key: String) -> bool:
	var hill = rider.get_parent().active
	var tool := key == "anchor"
	var node = hill.get_node("PrintTool" if tool else "PrintFind")
	var opposite = hill.get_node("PrintFind" if tool else "PrintTool")
	var flag: String = Findings.FLAGS[Findings.KEYS.find(room.id)]
	var second := tool == from_end
	var before := GameManager.gold
	var pages := StoryLogManager.get_entries().size()
	if GameManager.has_story_flag(flag) or InteractionFocus.focused != node or opposite.can_focus():
		return _miss("bad first focus at " + key)
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(12)
	var disk: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot).get("story_flags", {})
	if disk.get(flag, false) != second or not disk.get(flag + ("_set" if tool else "_found"), false):
		return _miss("missing or premature save " + key)
	if node.matched != from_end or opposite.matched != from_end or hill.get_node("PrintFind").prop.visible == node.found:
		return _miss("wrong prop after " + key)
	if second and (not node.fixed or not node.found or not opposite.fixed or not opposite.found):
		return _miss("other station did not update")
	var tracks = hill.get_node("PrintTracks")
	if tracks.fixed != node.fixed or tracks.found != node.found:
		return _miss("tracks out of sync after " + key)
	var lit := 0
	var marks: Array = tracks.visible_marks()
	for mark in marks:
		if tracks.highlighted(mark):
			lit += 1
			if second or mark.past_tool != tool:
				return _miss("wrong stretch picked out after " + key)
	if not second and (lit == 0 or (tool and lit == marks.size())):
		return _miss("missing route to the other half")
	var checksum := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(8)
	if GameManager.gold != before or StoryLogManager.get_entries().size() != pages \
			or FileAccess.get_sha256(SaveSystem.SAVE_PATH) != checksum:
		return _miss("revisit changed a reward or checkpoint")
	print("AFTERLIGHT_ACTION ", label, " ", key, " ", node.prompt_label.text, " ", node.note())
	used += 1
	return true


func _last_first(area: String, room: Dictionary) -> bool:
	var site: Dictionary = room.exposure
	var start: Vector2 = site.seat
	var rail := PackedVector2Array()
	for edge: PackedVector2Array in site.runs:
		if edge[0].x <= start.x and start.x <= edge[-1].x and Book.Land.foot(edge, start.x).distance_to(start) < 1:
			rail = edge
	if rail.is_empty() or not await _camp(area, room, start.x, rail):
		return _miss("missing find shelf")
	await _frames(22)
	if not await _at_print(room, "seat"):
		return false
	SaveSystem.apply_progress(SaveSystem.read_slot(2), true)
	# Follow the actual knots all the way back. Do not respawn on the
	# tool or accept crossing a shelf without being able to stop on it.
	var tracks = rider.get_parent().active.get_node("PrintTracks")
	var guide := Guide.new()
	guide.attach(self, false)
	var hp := GameManager.player_hp
	for mark in tracks.visible_marks():
		if mark.edge != rail:
			continue
		if not tracks.highlighted(mark) or not _print_on(rail):
			return _miss("unmarked turn back to the tool")
		rail = site.runs[mark.target]
		if mark.drop:
			if not await _over_lip(rail, mark.way, 0, 0):
				return false
		else:
			await guide.coast(mark.point.x)
			if guide.failed or not await _jump_onto(rail, mark.way):
				return _miss("unreachable return jump")
		_hold([KEY_S])
		await _frames(27)
		if not _print_on(rail) or GameManager.player_hp != hp:
			return _miss("could not brake on return shelf")
	await guide.coast(site.anchor.x)
	await _frames(12)
	if guide.failed or not _print_on(rail) or GameManager.player_hp != hp:
		return _miss("left the tool shelf")
	return await _at_print(room, "anchor")


func _village() -> bool:
	var file := "res://scenes/maps/EndingVillage.tscn"
	GameManager.respawn_scene = file
	GameManager.respawn_position = Vector2(-470, 450)
	SceneManager.redirect_to(file, SceneManager.SAVE_RESPAWN_POINT)
	_hold([KEY_S])
	if get_tree().change_scene_to_file(file) != OK:
		failures.append("missing village")
		return false
	await get_tree().scene_changed
	var map := get_tree().current_scene
	rider = map.get_node("Player")
	var rack = map.get_node("AfterlightRack")
	await _frames(80)
	if not rack.visible or rack.slots.count(3 if from_end else 2) != 5 \
			or InteractionFocus.focused != rack or not rider.is_on_floor():
		failures.append("album not ready at " + str(rider.global_position) + " " + str(rack.slots))
		return false
	await _tap(KEY_F)
	if not rack.has_open_panel() or not get_tree().paused:
		failures.append("album did not open")
		return false
	var first: int = rack.album.index
	for i in 5:
		await _tap(KEY_RIGHT)
		_expect(rack.album.index == (first + i + 1) % 5, "album page " + str(i))
	await _tap(KEY_F)
	_hold([KEY_S])
	if rack.has_open_panel() or get_tree().paused:
		failures.append("album did not close")
		return false
	return true

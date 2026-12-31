extends "res://tests/SkiTraversalAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Rig := preload("res://scripts/patrol/QuarryRig.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
var map: Circuit
var room: Dictionary
var rider: CharacterBody2D
var rig: Rig


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	map = preload("res://scenes/maps/WindAbbey.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	await _frames(8)
	room = map.book.routes.lee_quarry
	await _start(1350)
	rig = map.active.get_node("QuarryRig")
	for way in [1, -1]:
		await _cross(way, "glide")
	await _cross(1, "jump")
	await _start(rig.knot.position.x - 60)
	rider.face_passage_exit(false)
	for left in [3, 1, 0]:
		Input.action_press("attack")
		await _frames(3)
		Input.action_release("attack")
		await _frames(38)
		_expect(rig.knot.remaining == left and rig.lowered == (left == 0), "basic cuts " + str(left))
		if left > 0:
			_expect(not SaveSystem.read_slot(SaveSystem.active_slot).story_flags.has(Rig.BRIDGE_FLAG),
				"a partly cut quarry rope stays tied on disk")
	_expect(StoryLogManager.snow_notes.pages.scree.events.is_empty(), "three cuts are not one")
	# No rest or room change should be needed to keep a shortcut.
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved.story_flags.get(Rig.BRIDGE_FLAG, false), "bridge survives a save without a one-cut note")
	for way in [1, -1]:
		await _cross(way, "board")
	await _start(2780)
	Input.action_press("jump")
	await _frames(24)
	Input.action_release("jump")
	await _frames(75)
	_expect(rider.is_on_floor() and _foot().y < 905, "jump from the low snow shelf through the deck")
	var other: Dictionary = map.book.routes.cloud_spokes
	rider.travel_rescue_passage(other.origin + Land.foot(other.ground, 250) + Vector2.UP * 26)
	await _frames(8)
	await _start(4035)
	rig = map.active.get_node("QuarryRig")
	_expect(rig.lowered and rig.knot == null and rig.has_node("QuarryDeck"), "return from the far side")
	await _cross(-1, "board")
	_expect(StoryLogManager.snow_notes.pages.scree.events.is_empty(), "a revisit cannot invent a clean cut")
	# A different slot or older save can still make a fresh, single cut.
	rider.travel_rescue_passage(other.origin + Land.foot(other.ground, 250) + Vector2.UP * 26)
	await _frames(8)
	GameManager.story_flags.erase(Rig.BRIDGE_FLAG)
	for i in range(1, 4):
		GameManager.set_story_flag("refit_sword_%d" % i)
	await _start(960)
	rig = map.active.get_node("QuarryRig")
	await _cross(1, "cut")
	_expect(rig.lowered and StoryLogManager.snow_notes.pages.scree.events == ["single_cut"], "one-cut note")
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for fault in failures:
		push_error(fault)
	if failures.is_empty(): print("QUARRY_RIG_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _start(x: float) -> void:
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, x) + Vector2.UP * 26)
	await _frames(9)
	_expect(rider.is_on_floor(), "approach " + str(x))


func _foot() -> Vector2:
	return rider.global_position - room.origin + Vector2.DOWN * 24


func _cross(way: int, route: String) -> void:
	await _start(995 if way > 0 else 4035)
	var hp: int = rider.hp
	var key := "move_right" if way > 0 else "move_left"
	var stones := {}
	var launches := 0
	var swings := 0
	var on_board := false
	Input.action_press(key)
	var elapsed := 0
	for frame in 600:
		var foot := _foot()
		elapsed += 1
		if (way > 0 and foot.x > 3940) or (way < 0 and foot.x < 1270):
			break
		if route == "cut" and swings == 0 and foot.x > rig.knot.position.x - 95:
			swings += 1
			Input.action_press("attack")
		if route == "jump" and rider.is_on_floor() and (launches == 0 and foot.x > 2130 or launches == 1 and foot.x > 2840):
			Input.action_press("jump")
			launches += 1
		if foot.x > 2580 and foot.x < 3150 and foot.y < 912 and rider.is_on_floor():
			on_board = true
		var patch: Patch = rider._underfoot()
		if patch and patch.kind == Patch.SCREE:
			stones[patch.position.x] = true
		await get_tree().physics_frame
		if rider.velocity.y > -190: Input.action_release("jump")
	Input.action_release(key)
	Input.action_release("attack")
	Input.action_release("jump")
	print("QUARRY ", route, " ", way, " ticks=", elapsed, " strikes=", stones.keys(), " bridge=", on_board)
	_expect(elapsed < 600 and hp == rider.hp, "safe passage " + route)
	_expect(on_board == (route in ["board", "cut"]), "right level " + route)
	_expect(stones.size() == (2 if route == "glide" else 0), "avoidable scree " + route)

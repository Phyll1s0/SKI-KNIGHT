extends "res://tests/SkiTraversalAudit.gd"

# Start each local trial at the last approach. From there, the real rider
# must ring each bell with the active blade while skiing past it.
const Land := preload("res://scripts/patrol/Relief.gd")
var runs := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	for chapter in preload("res://scripts/systems/MountainJourney.gd").BOOKS:
		var map = load("res://scenes/maps/" + chapter + ".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(6)
		for room in map.book.routes.values():
			for task in room.stops:
				if task.has("notes"):
					await _score(map, room, task)
		get_tree().current_scene = self
		map.queue_free()
		await _frames(4)
	_expect(runs == 9, "every moving phrase")
	await _frames(120)
	for message in failures: push_error(message)
	if failures.is_empty(): print("BELL_RUN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _score(map, room: Dictionary, task: Dictionary) -> void:
	runs += 1
	var player = map.get_node("Player")
	var way := -1 if "reverse" in OS.get_cmdline_user_args() else 1
	var action := "move_right" if way > 0 else "move_left"
	var notes: PackedFloat32Array = task.notes.duplicate()
	if way < 0:
		notes.reverse()
	var start: float = notes[0] - way * (530 if way > 0 else 410)
	player.travel_rescue_passage(room.origin + Land.foot(room.ground, start) + Vector2.UP * 32)
	await _frames(27)
	var box = map.active.marks[task.flag]
	var next := 0
	var strike := -100
	var gold := GameManager.gold
	var hp := GameManager.player_hp
	var speeds := PackedInt32Array()
	Input.action_press(action)
	for tick in 830:
		var x: float = player.position.x
		if (x - notes[-1]) * way > 265 or player._is_dead:
			break
		if tick - strike == 3:
			Input.action_release("attack")
		if next < notes.size() and (notes[next] - x - 0.068 * player.velocity.x) * way < 78.0:
			strike = tick
			speeds.append(int(player.velocity.x))
			Input.action_press("attack")
			next += 1
		await get_tree().physics_frame
	Input.action_release("attack")
	Input.action_release(action)
	Input.action_press("brake")
	await _frames(20)
	Input.action_release("brake")
	var label := "%s %s/%s speeds %s" % [room.id, box._next, task.notes.size(), speeds]
	print("RIDE ", label)
	_expect(box._opened and box._next == task.notes.size(), label + " missed rhythm")
	_expect(hp == GameManager.player_hp, label + " unsafe bell line")
	_expect(not box.can_focus() and GameManager.gold == gold + task.gold, label + " incorrect payout")
	box._open()
	_expect(GameManager.gold == gold + task.gold, label + " repeated payout")
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get(task.flag, false) and saved.story_flags.get(task.flag + "_tuned", false),
			label + " missing saved seal")

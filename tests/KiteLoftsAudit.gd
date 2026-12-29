extends "res://tests/SkiTraversalAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Rig := preload("res://scripts/patrol/KiteLofts.gd")
var rider: CharacterBody2D


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var world = load("res://scenes/maps/WindAbbey.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	await _frames(5)
	for id in ["sky_stair", "paper_wing"]:
		var room: Dictionary = world.book.routes[id]
		rider.travel_rescue_passage(room.origin + Vector2(300, Land.LINE - 24))
		world._refresh_room_membership()
		await _frames(4)
		var rig := world.active.get_node_or_null("KiteLofts") as Rig
		if not rig or rig._lips.size() != 2:
			failures.append(id + ": missing rig or original springs")
			continue
		for i in Rig.LOFTS[id].size():
			GameManager.set_story_flag("kite_span", false)
			await _ride(rig, i, true, true)
			await _ride(rig, i, false, false)
			_expect(not GameManager.has_story_flag("kite_span"), id + " lower line opened shortcut")
			await _ride(rig, i, false, true)
			await _frames(2)
			_expect(GameManager.has_story_flag("kite_span") == (id == "paper_wing"), id + " aerial crossing")
	get_tree().current_scene = self
	world.free()
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("KITE_LOFTS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _ride(rig: Rig, i: int, low: bool, turn: bool) -> void:
	var room: Dictionary = rig.get_parent().route
	var way := 1 if i == 0 else -1
	var forward := "move_right" if i == 0 else "move_left"
	var back := "move_left" if i == 0 else "move_right"
	var arch: PackedVector2Array = room.sections[1].bridge
	var x := arch[2 + i].x - way * 69
	var base: PackedVector2Array = room.ground if low else arch
	var label := "%s %d low=%s turn=%s " % [room.id, way, low, turn]
	var hp: int = rider.hp
	# Only the initial approach is staged. Both jumps use normal inputs.
	var at := Land.foot(base, x - way * 235)
	rider.travel_rescue_passage(rig.to_global(at) + Vector2.UP * 25)
	await _frames(8)
	Input.action_press(forward)
	for tick in 140:
		if (rig.to_local(rider.global_position).x - x) * way >= 0:
			break
		await _frames(1)
	Input.action_press("jump")
	await _frames(26)
	if turn:
		Input.action_release(forward)
		Input.action_press(back)
	var caught := await _land(rig)
	_expect(caught == (turn and not low), label + "wrong catch")
	var foot := rig.to_local(rider.global_position) + Vector2.DOWN * 24
	_expect(rider.is_on_floor() and rider.hp == hp, label + "unsafe landing " + str(foot))
	if low:
		_expect(absf(Land.foot(room.ground, foot.x).y - foot.y) < 5, label + "left valley")
	elif not turn:
		_expect((foot.x - arch[3 - i].x) * way > 0 and absf(Land.foot(arch, foot.x).y - foot.y) < 5,
				label + "old crossing " + str(foot))
	elif rig._on_loft(foot):
		Input.action_press("brake")
		await _frames(36)
		Input.action_release("brake")
		Input.action_press(forward)
		for tick in 180:
			if (rig.to_local(rider.global_position).x - rig._reels[i].x) * way >= 0:
				break
			await _frames(1)
		Input.action_press("jump")
		await _land(rig)
		foot = rig.to_local(rider.global_position) + Vector2.DOWN * 24
		var dest: PackedVector2Array = arch.slice(3) if room.id == "sky_stair" else rig._lofts[1 - i]
		_expect(rider.is_on_floor() and rider.hp == hp and foot.x > dest[0].x and foot.x < dest[-1].x
				and absf(Land.foot(dest, foot.x).y - foot.y) < 5, label + "glide " + str(foot))
	else:
		failures.append(label + "missed loft " + str(foot))


func _land(rig: Rig) -> bool:
	var caught := false
	for tick in 300:
		await _frames(1)
		caught = caught or rig._flying
		if tick > 2 and rider.is_on_floor():
			break
	for action in ["jump", "move_right", "move_left"]:
		Input.action_release(action)
	return caught

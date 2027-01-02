extends "res://tests/RidgeRide.gd"

const Sail := preload("res://scripts/systems/LiftSail.gd")
const Valley := preload("res://scripts/systems/SpillwaySails.gd")
var _pass: Sail
var _tower: Sail


func _ready() -> void:
	_start(_run)


func _run() -> void:
	GameManager.set_story_flag(Valley.COURT)
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	await _load_hill("BlizzardHighlands")
	_pass = _map.get_node("SpillwaySails/LiftSail")
	_tower = _map.get_node("MountainWell/LiftSail")
	await _turns()
	await _recover()
	await _homeward()
	await _taps()
	for skill in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(skill)
	await _well()
	await _seam()
	_rider.travel_rescue_passage(_pass.to_global(Vector2(2779, 452) - BOOTS))
	await _frames(4)
	_expect(not _rider.is_on_floor(), "clear the old landing")
	await _seam()
	await _leave_hill()
	await _pair_keepsake("WindAbbey", "fold_closet", Valley.TIE)
	await _load_hill("BlizzardHighlands")
	_pass = _map.get_node("SpillwaySails/LiftSail")
	await _start_at(_pass, 559, 3)
	await _slide(_pass, 847, 1)
	await _rise(_pass, Sail.SADDLE, 2, 1)
	await _slide(_pass, 1914, 1)
	await _rise(_pass, Sail.BANK, 1, 1)
	await _leave_hill()
	_expect(InteractionFocus.idle_caption.is_empty(), "leave the hint at the sail")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("LIFT_SAIL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _start_at(host: Sail, x: float, level := 0) -> void:
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(host.to_global(Land.foot(host._decks[level], x) + Vector2.UP * 28))
	await _frames(17)
	_release()
	_expect(_rider.is_on_floor() and host._on_snow(host.to_local(_rider.global_position + BOOTS), level),
			"start on level %d at %d" % [level, x])


func _slide(host: Sail, x: float, side: int) -> void:
	Input.action_press("move_left" if side < 0 else "move_right")
	for tick in 300:
		await get_tree().physics_frame
		if (host.to_local(_rider.global_position).x - x) * side >= 0:
			return
	_expect(false, "cannot reach " + str(x))


func _rise(host: Sail, gate: int, goal: int, steer: int) -> void:
	var health: int = _rider.hp
	if steer:
		Input.action_press("move_right" if steer > 0 else "move_left")
	Input.action_press("jump")
	await _frames(2)
	_expect(host._sail == gate and host._wing._spar.visible, "fill the sail at gate " + str(gate))
	_release()
	await _land()
	var foot := host.to_local(_rider.global_position + BOOTS)
	_expect(host._sail == Sail.NONE and not host._wing._spar.visible, "fold on landing")
	_expect(_rider.is_on_floor() and host._on_snow(foot, goal) and _rider.hp == health,
			"missed level %d from %d at %s" % [goal, gate, foot])


func _turns() -> void:
	await _start_at(_pass, 2738)
	_expect(InteractionFocus.idle_caption.is_empty(), "respect hidden gestures")
	await _slide(_pass, 2982, 1)
	await _rise(_pass, Sail.SHAFT, 1, 1)
	await _slide(_pass, 2540, -1)
	await _rise(_pass, Sail.CROSS, 2, -1)
	await _slide(_pass, 1380, -1)
	await _rise(_pass, Sail.HOME, 3, -1)
	await _slide(_pass, 604, -1)
	_press_interact()
	_release()
	await _frames(12)
	_expect(StoryLogManager.is_read(Valley.PRINT), "claim the plate after the three jumps")


func _homeward() -> void:
	var valley: Valley = _pass.get_parent()
	# A partial repair cannot mark a return jump. Old saves with the two
	# halves but no summary flag get both poles immediately.
	GameManager.set_story_flag(Valley.TIE + "_found")
	await _start_at(_pass, 884, 3)
	_expect(not valley.streamers[0].visible and _pass._gate == Sail.NONE, "wait for the wheel too")
	GameManager.set_story_flag(Valley.TIE + "_set")
	TrailOptions.values.input_hints = true
	await _frames(5)
	_expect(valley.streamers[0].visible and InteractionFocus.idle_caption == Sail.EAST, "eastward ties")
	await _rise(_pass, Sail.SADDLE, 2, 1)
	_expect(_rider.wax_remaining > 0.0, "carry speed out of the short sail")
	await _slide(_pass, 1910, 1)
	await _rise(_pass, Sail.BANK, 1, 1)
	_expect(_rider.wax_remaining > 0.0, "follow the second tie to the winch")
	GameManager.set_story_flag(Valley.TIE + "_found", false)
	GameManager.set_story_flag(Valley.TIE + "_set", false)
	await _start_at(_pass, 1900, 2)
	_expect(not valley.streamers[1].visible and _pass._gate == Sail.NONE, "return to an earlier slot")
	Input.action_press("move_right")
	var open := false
	var health: int = _rider.hp
	for tick in 210:
		await get_tree().physics_frame
		if _pass._wing._spar.visible:
			open = true
		if open and _rider.is_on_floor():
			break
	_release()
	_expect(open and _rider.is_on_floor() and _rider.hp == health and not _pass._wing._spar.visible,
			"the spillway checks an unplanned fall even without the ties")
	TrailOptions.values.input_hints = false


func _recover() -> void:
	await _start_at(_pass, 2470, 1)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(17)
	_release()
	Input.action_press("brake")
	await _frames(2)
	_expect(_pass._sail == Sail.NONE and not _pass._wing._spar.visible, "brake frees the grip")
	await _start_at(_pass, 1360, 2)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(12)
	_expect(_pass._sail == Sail.HOME, "prepare a crossing")
	_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT * 8)
	_release()
	await _frames(3)
	_expect(_pass._sail == Sail.NONE and is_zero_approx(_pass._cushion), "even a short reset clears the lift")


func _taps() -> void:
	await _start_at(_pass, 2544)
	TrailOptions.values.input_hints = true
	await _frames(4)
	_expect(InteractionFocus.idle_caption == Sail.LOAD, "show how to load a cold reel")
	Input.action_press("jump")
	await _frames(3)
	_expect(_pass._sail == Sail.NONE, "an unloaded reel lets a normal jump through")
	await _start_at(_pass, 2544)
	Input.action_press("brake")
	await _frames(3)
	_expect(InteractionFocus.idle_caption == Sail.REEL, "a loaded reel offers a jump")
	await _rise(_pass, Sail.DRUM, 1, 0)
	for flag in ["well_vane_part", Sail.Gifts.KITE.service]:
		GameManager.set_story_flag(flag)
		if flag == Sail.Gifts.KITE.service:
			GameManager.set_story_flag(Sail.Gifts.KITE.part)
		await _start_at(_pass, 2222)
		await _slide(_pass, 2450, 1)
		await _rise(_pass, Sail.DRUM, 1, 1)
		GameManager.set_story_flag(flag, false)


func _well() -> void:
	await _start_at(_tower, 1059)
	await _slide(_tower, 1480, 1)
	_expect(not _rider.is_on_floor() and _tower._sail == Sail.NONE, "enter the open flue on skis")
	await _rise(_tower, Sail.WELL, 1, 1)
	await _slide(_tower, 414, -1)
	_release()
	await _rise(_tower, Sail.SKYLIGHT, 2, 1)
	await _slide(_tower, 1110, 1)
	_press_interact()
	_release()
	await _frames(10)
	_expect(GameManager.has_story_flag("well_vane_part"), "collect the lining on the top deck")


func _seam() -> void:
	# With a short tap the next step can take the toe from 2.35 px above
	# this bank to 3.31 px below it. Never fall right through the snow.
	_release()
	_rider.travel_rescue_passage(_pass.to_global(Vector2(2778.98, 537.797) - BOOTS))
	_rider.velocity = Vector2(56.806, 332.815)
	await _frames(8)
	var foot := _pass.to_local(_rider.global_position + BOOTS)
	_expect(_rider.is_on_floor() and _pass._on_snow(foot, 1), "keep the fixed arch under the skis")

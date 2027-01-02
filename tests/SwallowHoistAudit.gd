extends "res://tests/RidgeRide.gd"

const Hoist := preload("res://scripts/patrol/SwallowHoist.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("ForestPost")
	await _cancel()
	for key in Hoist.BERTHS:
		for way in [1, -1]:
			await _catch(key, way)
	await _wide_grip("fir_line", 1, false)
	await _leave_hill()
	for route in Hoist.Letter.LINKS:
		GameManager.set_story_flag(Hoist.Letter.mark(route))
		await _load_hill("ForestPost")
		if route == "rescue_post_sort":
			await _wide_grip("forage", -1, false)
		for key in Hoist.Letter.LINKS[route]:
			for way in [-1, 1]:
				await _wide_grip(key, way, true)
		await _leave_hill()
	_expect(InteractionFocus.idle_caption.is_empty(), "no hint follows out of the valley")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SWALLOW_HOIST_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _wide_grip(key: String, way: int, sent: bool) -> void:
	var x: float = Hoist.BERTHS[key][0]
	await _arrive(key, x - way * 158)
	await _frames(18)
	var lift := _map.active.get_node("SwallowHoist") as Hoist
	_expect((lift._handle.x * way < -92) == sent, key + " only the right letter brings the strap")
	Input.action_press("jump")
	var held := false
	for tick in 19:
		await get_tree().physics_frame
		held = held or lift._holding
	_expect(held == sent, key + " earned reach from either side")
	await _land()
	_expect(_on(_room.ground) != sent and _rider.is_on_floor(), key + " land safely")


func _cancel() -> void:
	var x: float = Hoist.BERTHS.post_yard[0]
	TrailOptions.values.input_hints = false
	await _arrive("post_yard", x)
	var lift := _map.active.get_node("SwallowHoist") as Hoist
	_expect(InteractionFocus.idle_caption.is_empty(), "respect input hints")
	TrailOptions.values.input_hints = true
	await _frames(5)
	_expect(InteractionFocus.idle_caption == Hoist.CUE and InteractionFocus.idle_keys ==
			KeybindManager.get_prompt_text("jump"), "show the current jump key")
	Input.action_press("jump")
	await _frames(10)
	_expect(lift._holding and InteractionFocus.idle_caption.is_empty(), "take hold without a second prompt")
	Input.action_release("jump")
	await _frames(2)
	_expect(not lift._holding, "drop the rope in mid-lift")
	await _land()
	_expect(_on(_room.ground), "a short lift stays in the hollow")
	await _frames(32)
	_expect(InteractionFocus.idle_caption.is_empty(), "don't repeat the lesson")
	Input.action_press("jump")
	await _frames(10)
	_expect(lift._holding, "reusable after letting go")
	_rider._hurt_control_timer = 0.2
	await _frames(3)
	_expect(not lift._holding and _rider.velocity.y > -520, "never overrule a hit")
	_release()
	await _land()


func _catch(key: String, way: int) -> void:
	var x: float = Hoist.BERTHS[key][0]
	await _arrive(key, x - way * 215)
	var lift := _map.active.get_node("SwallowHoist") as Hoist
	var hp := GameManager.player_hp
	_rider.velocity.x = way * 420
	await _coast(x - way * 79)
	Input.action_press("move_right" if way > 0 else "move_left")
	_expect(_on(_room.ground) and not lift._holding, key + " clear passage on skis")
	Input.action_press("jump")
	var took := false
	for tick in 130:
		await get_tree().physics_frame
		if lift._holding:
			took = true
		if tick > 5 and _rider.is_on_floor():
			break
	_release()
	_expect(took and not lift._holding and _rider.is_on_floor(), key + " finish the lift")
	_expect(absf(_foot().x - x) < 560 and _foot().y < lift.position.y + 65, key + " land above the hollow")
	if key == "long_wick" and way > 0:
		_expect(_map.active.get_node("MailTrain")._last >= 0, "step straight onto a free carriage")
	_expect(GameManager.player_hp == hp, key + " lift without a fall")

extends "res://tests/RidgeRide.gd"

const Cart := preload("res://scripts/patrol/InclineCart.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	var opening := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	await _turn_back()
	for key in Cart.LOADS:
		await _ride(key, false)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	for key in Cart.LOADS:
		await _arrive(key, Cart.LOADS[key][0].x)
		var rig: Cart = _map.active.get_node("InclineCart")
		_expect(rig._delivered and not rig._rolling and rig._travel == 0, key + " bell stays rung on a fresh cart")
	await _leave_hill()
	SaveSystem.apply_progress(opening, true)
	GameManager.set_story_flag(Cart.Mill.GEAR)
	for cast: Array in Cart.Cast.CASTS:
		GameManager.set_story_flag(cast[1])
	await _load_hill("ChimeFault")
	for key in Cart.LOADS:
		await _ride(key, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("INCLINE_CART_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _board(key: String) -> Cart:
	var plan: Array = Cart.LOADS[key]
	var step := signf(plan[1].x - plan[0].x)
	await _arrive(key, plan[0].x - step * 171)
	var rig: Cart = _map.active.get_node("InclineCart")
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if step > 0 else "move_left")
	await _land()
	_expect(rig._aboard and rig._rolling, key + " board from the valley")
	return rig


func _turn_back() -> void:
	await _arrive("bent_pipe", Cart.LOADS.bent_pipe[0].x - 171)
	_expect(InteractionFocus.idle_caption == Cart.BOARD, "learn to board at the foot of the incline")
	var rig := await _board("bent_pipe")
	Input.action_press("brake")
	await _frames(41)
	_release()
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(2)
	await _land()
	_expect(_on(_room.ground) and not rig._aboard, "turn back to the lower run")
	Input.action_press("brake")
	await _frames(340)
	_expect(not rig._rolling and rig._car.position == rig._track[0], "the empty cart returns to the dock")
	_expect(not rig._delivered and GameManager.player_hp == GameManager.player_max_hp, "no toll or credit for a missed ride")


func _ride(key: String, improved: bool) -> void:
	var plan: Array = Cart.LOADS[key]
	var way: int = plan[2]
	var rig := await _board(key)
	_expect(rig._winch == improved and rig._tempered == improved and not rig._delivered, key + " fitted parts")
	Input.action_press("brake")
	var begin := Engine.get_physics_frames()
	for i in 199:
		await _frames(1)
		if rig._travel >= (0.74 if improved else 1.0):
			break
	await _frames(1 if improved else 12)
	_expect(InteractionFocus.idle_caption == rig._departure(), key + " call out the actual departure side")
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	_expect(sheet.cabins.has(rig._car) and rig._car.survey_track()[0] == _room.origin + plan[0], key + " live cart")
	_expect(rig._aboard and (rig._travel < 1) == improved, key + " wait on a moving cart")
	var ticks := Engine.get_physics_frames() - begin
	_expect(ticks < 115 if improved else ticks > 150, key + " cooled copper saves time")
	_release()
	Input.action_press("move_right" if way == 1 else "move_left")
	Input.action_press("jump")
	if improved:
		Input.action_release("jump")
		await _frames(5)
	else:
		await _frames(2)
		Input.action_release("jump")
		await _frames(3)
	_expect(_rider.velocity.x * way >= (445.0 if improved else 345.0), key + " jump clear of the rim")
	await _land()
	_expect(_on(_room.ore_runs[0]), key + " reach the first shelf")
	if key == "cup_ring":
		await _coast(16675, true)
		await _jump(rig._receiver, 1)
		way = 1
	elif key == "bent_pipe":
		await _coast(21390)
		Input.action_press("move_right")
		Input.action_press("jump")
		await _frames(4)
		await _land()
		_expect(_on(rig._receiver), "cross the break in the pipe")
	if (plan[3] - _foot().x) * way > 0:
		await _coast(plan[3] + 60 * way)
	_expect(rig._delivered and GameManager.has_story_flag(rig._seal()), key + " ring from the last shelf")
	await _coast(rig._receiver[0 if way < 0 else -1].x + 602 * way)
	await _land()
	_expect(_on(_room.ground) and GameManager.player_hp == GameManager.player_max_hp, key + " rejoin the valley unharmed")

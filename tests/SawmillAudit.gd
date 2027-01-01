extends "res://tests/RidgeRide.gd"

const Mill := preload("res://scripts/patrol/SawWheel.gd")
const Pine := preload("res://scripts/patrol/PineFall.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	await _load_hill("ForestPost")
	for key in Mill.MILLS:
		var x: float = Mill.MILLS[key][0].x
		await _arrive(key, x - 590)
		await _coast(x + 550)
		var wheel: Mill = _map.active.get_node("SawWheel")
		_expect(wheel._turn < 0 and _rider.is_on_floor(), key + " ski straight through")
		var lamp := wheel.get_node("LandingLamp") as Sprite2D
		for dx in [-68, 0, 68]:
			var x0: float = lamp.position.x + (dx + (41.0 if lamp.flip_h else -41.0)) * lamp.scale.x
			var roof := Land.foot(wheel._roof, x0)
			_expect(lamp.position.y - 16 * lamp.scale.y >= roof.y and lamp.z_index + wheel.z_index < -3,
					key + " lamp rests on the high roof")
		await _ride(key, false)
		await _spray_jump(key, false)
		await _spray_jump(key, true)
	GameManager.set_story_flag(Mill.GEAR)
	await _ride("saw_cradle", true)
	await _ride("saw_apron", true)
	await _cones()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SAWMILL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _ride(key: String, fitted: bool) -> void:
	var plan: Array = Mill.MILLS[key]
	var x: float = plan[0].x
	var way: int = plan[2]
	await _arrive(key, x - 242 * way)
	var wheel: Mill = _map.active.get_node("SawWheel")
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if way == 1 else "move_left")
	await _land()
	_expect(wheel._standing(_foot()), key + " reach the empty basket")
	Input.action_press("brake")
	for i in 105:
		await _frames(1)
		if wheel._turn >= 1.40:
			break
	_expect(absf(_foot().y - wheel._pin.y + wheel._radius) < 3, key + " ride to the top")
	_release()
	await _jump(_room.mill_roofs[0], way)
	var distance := (_foot().x - x) * way
	_expect(distance > (400.0 if fitted else 295.0), key + " leave the crest with momentum")
	if key == "lantern_crane":
		_expect(not wheel._reached, "the crane takes a second jump")
		await _coast(11467)
		Input.action_press("move_right")
		Input.action_press("jump")
		await _frames(2)
		await _land()
	_expect(wheel._reached and _on(_room.mill_roofs[-1]), key + " reach the receiving roof")
	_expect(_rider.wax_remaining > 0 and GameManager.player_hp == GameManager.player_max_hp,
			key + " leave safely with warm runners")


func _spray_jump(key: String, full: bool) -> void:
	var plan: Array = Mill.MILLS[key]
	var x: float = plan[0].x
	var way: int = plan[2]
	# A tap leaves the lower line open. A long jump from the same
	# patch of spray carries the skis all the way to the first roof.
	await _arrive(key, x - 930 * way)
	var wheel: Mill = _map.active.get_node("SawWheel")
	await _coast(x - 414 * way)
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(7)
	_expect(wheel._spraying, key + " catch the updraft at speed")
	if not full:
		Input.action_release("jump")
	await _land()
	_expect(_on(_room.mill_roofs[0] if full else _room.ground), key + " choose a landing by jump length")
	_expect(not wheel._spraying and GameManager.player_hp == GameManager.player_max_hp, key + " land safely")
	if full and key == "lantern_crane":
		await _coast(12240)
		_expect(not wheel._jumping and not wheel._reached, "miss the crane gap and clear the pending landing")
		await _land()
		_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp, "catch the missed jump")


func _tree(x: float) -> Pine:
	for child in _map.active.get_children():
		if child is Pine and child._rest.x == x:
			return child
	return null


func _cones() -> void:
	for key in Pine.PINES:
		for point in Pine.PINES[key]:
			await _arrive(key, point[0] - 48)
			var pine := _tree(point[0])
			_rider.face_passage_exit(false)
			if point[1] > 90:
				Input.action_press("jump")
				await _frames(13)
			Input.action_press("attack")
			await _frames(7)
			_release()
			await _frames(30)
			_expect(pine._time > 0 and pine._side == 1, key + " cut the red cord with a sword")
	await _arrive("spout_run", 3390)
	await _coast(4030)
	_expect(_tree(3750)._time < 0, "waxless skis leave the cone in place")
	GameManager.set_story_flag(Pine.Press.WAX)
	await _arrive("spout_run", 3390)
	await _coast(4250)
	var bank: Patch = _rider._underfoot()
	_expect(_tree(3750)._time > 0 and bank and bank.kind == Patch.TRACK, "the wax opens the low line without a cut")

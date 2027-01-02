extends "res://tests/RidgeRide.gd"

const Press := preload("res://scripts/patrol/SortingPress.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
var _site: Node2D


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var initial := SaveSystem.capture_progress().duplicate(true)
	for birds in [false, true]:
		SaveSystem.apply_progress(initial.duplicate(true), true)
		var way := 1 if birds else -1
		if birds:
			GameManager.set_story_flag("post_swallow_fir_line")
		await _load_hill("TestMap")
		await _try_press("rescue_post_sort", birds)
		await _send("rescue_post_sort", way)
		for mark in _site.MARKS:
			_expect(not GameManager.has_story_flag(mark), "the sorting press does not claim " + mark)
		await _leave_hill()
		await _load_hill("ForestPost")
		await _try_press("white_mail", birds)
		await _try_press("spout_run", birds)
		await _retry()
		await _send("white_mail", way)
		await _send("spout_run", way)
		await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SORTING_PRESS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _try_press(key: String, birds: bool) -> void:
	var x: float = Press.BAYS[key][0]
	await _enter(key, x - 245)
	await _spring()
	_expect((_boot().y < _site.get_node("SortingPress").position.y - 115) == birds,
			key + " only returned swallows extend the launch")
	if birds:
		return
	await _enter(key, x - 560)
	Input.action_press("move_right")
	for i in 410:
		await get_tree().physics_frame
		if _boot().x > x + 260:
			break
	_release()
	_expect(_rider.is_on_floor() and _boot().x >= x + 260, key + " skis stay on the low road")
	var track := false
	for bank in _rider.snow_patches:
		if bank.kind == Patch.TRACK and bank.global_position.distance_to(_site.get_node("SortingPress").global_position) < 100:
			track = true
	_expect(track, key + " the die compacts the drift")
	await _enter(key, x)
	await _spring(false, 4)
	var held := false
	if key == "rescue_post_sort":
		held = absf(_boot().y - 1756.0) < 6
	else:
		for bay in _site.route.decks:
			if bay.surface[0].x < x and bay.surface[-1].x > x:
				held = absf(_boot().y - Land.foot(bay.surface, _boot().x).y) < 7
	_expect(held, key + " hold the first shelf")
	if key == "rescue_post_sort":
		await _enter(key, x)
		await _spring(true, 1)
		_expect(_boot().y < 1210 and _boot().y > 1100, "release brake for the upper arcade")


func _enter(key: String, x: float) -> void:
	if key != "rescue_post_sort":
		await _arrive(key, x)
		_site = _map.active
		return
	_site = _map.get_node("LastPost")
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(_site.to_global(Land.foot(_site.ground, x) + Vector2.UP * 28))
	await _frames(12)
	Input.action_release("brake")
	_expect(_rider.is_on_floor(), "below the gantry")


func _boot() -> Vector2:
	return _site.to_local(_rider.global_position + BOOTS)


func _send(key: String, way: int) -> void:
	var x: float = Press.BAYS[key][0]
	var slot: float = Press.BAYS[key][1 if way > 0 else 2]
	await _enter(key, slot - way * 247)
	var press := _site.get_node("SortingPress") as Press
	var mark := Press.Letter.mark(key)
	_expect(not GameManager.has_story_flag(mark), key + " a fresh seal")
	_rider.velocity.x = way * 520
	Input.action_press("move_right" if way > 0 else "move_left")
	var taken := false
	var jump := -1
	var printed := false
	for frame in 450:
		await get_tree().physics_frame
		if not taken and (slot - _boot().x) * way < 124:
			_press_interact()
			taken = true
		if jump < 0 and (x - _boot().x) * way < 113:
			_expect(press._mail._letter.is_finite() and not press._mail.waiting(), key + " take one letter")
			Input.action_press("jump")
			jump = frame
		if jump < 0: continue
		if frame == jump + 1:
			Input.action_release("jump")
		if frame == jump + 12:
			printed = press._mail._sealed and not GameManager.has_story_flag(mark)
		if frame > jump + 12 and _rider.is_on_floor(): break
	_release()
	_expect(printed and press._on_deck(_boot()) and GameManager.has_story_flag(mark),
			key + " a tap across the die and a real landing, way " + str(way))
	await _frames(76)
	_expect(not is_instance_valid(press._mail), key + " the stamped envelope leaves")
	for stop in Press.Letter.LINKS[key]:
		_expect(Press.Letter.flies_to(stop), key + " return to " + stop)


func _retry() -> void:
	var x: float = Press.BAYS.white_mail[1]
	await _enter("white_mail", x)
	var press := _site.get_node("SortingPress") as Press
	_press_interact()
	await _frames(4)
	_expect(not press._mail.waiting(), "one copy shared between the two slots")
	_rider._hurt_control_timer = 0.12
	await _frames(12)
	_expect(press._mail.waiting() and not GameManager.has_story_flag(Press.Letter.mark("white_mail")),
			"return lost letter for a retry")
	_expect(not press._on_deck(_boot()), "never accept a landing on the lower road")


func _spring(release := false, tap := 0) -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(tap if tap > 0 else 2)
	if tap > 0:
		Input.action_release("jump")
	if release:
		Input.action_release("brake")
	for frame in 305:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			"safe landing at " + str(_boot()))

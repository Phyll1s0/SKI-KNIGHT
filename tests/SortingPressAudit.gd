extends "res://tests/RidgeRide.gd"

const Press := preload("res://scripts/patrol/SortingPress.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
var _site: Node2D


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	for birds in [false, true]:
		if birds:
			GameManager.set_story_flag("post_swallow_fir_line")
		await _load_hill("TestMap")
		await _try_press("rescue_post_sort", birds)
		for mark in _site.MARKS:
			_expect(not GameManager.has_story_flag(mark), "the sorting press does not claim " + mark)
		await _leave_hill()
		await _load_hill("ForestPost")
		await _try_press("white_mail", birds)
		await _try_press("spout_run", birds)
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
	await _spring()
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
		await _spring(true)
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


func _spring(release := false) -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(2)
	if release:
		Input.action_release("brake")
	for frame in 305:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			"safe landing at " + str(_boot()))

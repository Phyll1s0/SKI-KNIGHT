extends "res://tests/RidgeRide.gd"

const Sails := preload("res://scripts/patrol/TwinSails.gd")
const Paper := preload("res://scripts/ui/TerrainSurvey.gd")
var _pair: Sails
var _rows := {}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("WindAbbey")
	await _choice()
	var way := 1
	for key in Sails.DYES:
		await _cross(key, way)
		way = -way
	await _arrive("slack_hall", 745)
	var away := Paper.new()
	_map.survey_routes(away)
	for key in Sails.DYES:
		_expect(away.floor_runs(key).size() == _rows[key] + 1, "ink after leaving " + key)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("WindAbbey")
	for key in Sails.DYES:
		await _below(key)
		var here := _pair.to_global(_joint()) + Vector2.UP * 30
		_expect(_map.book.settle_position(here) == here and not _pair._bridge[0].disabled,
				"return on the taut silk at " + key)
		await _on_snow(_pair._ends, _joint().x)
		_mapped_floor(_map, key, _pair.to_global(_joint()), true, "saved crossing")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("TWIN_SAILS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _below(key: String, offset := 0) -> void:
	await _arrive(key, _map.book.routes[key].run.center + offset)
	_pair = _map.active.get_node("TwinSails")
	_expect(_pair._posts.size() == 2 and _pair._posts[0].x < _pair._posts[1].x, key + " both mills")


func _joint() -> Vector2:
	return _pair._ends[0].lerp(_pair._ends[1], 0.5)


func _cast(way: int, wait := 0) -> void:
	Input.action_press("jump")
	if wait:
		await _frames(wait)
	Input.action_press("move_right" if way > 0 else "move_left")
	await _frames(3)
	_expect(_pair._flying and _pair._wing._spar.visible, "catch the sail at " + str(_foot()))
	_release()
	await _land()
	_expect(_on(_pair._decks[int(way > 0)]) and not _pair._flying
			and _rider.hp == GameManager.player_max_hp, _room.id + " missed bank " + str(_foot()))


func _cross(key: String, way: int) -> void:
	await _below(key, -117 * way)
	var paper := Paper.new()
	_map.survey_routes(paper)
	_rows[key] = paper.floor_runs(key).size()
	var center := _pair.to_global(_joint())
	_support(false)
	_mapped_floor(_map, key, center, false, "open span")
	await _cast(way, 28)
	_expect(GameManager.has_story_flag(Sails.mark(key, int(way > 0))) and not Sails.joined(key)
			and _pair._bridge[0].disabled, key + " only the receiving mill turns")
	_mapped_floor(_map, key, center, false, "single spindle")
	await _cast(-way)
	_expect(Sails.joined(key) and _pair._bridge[0].disabled and _pair._cloth.visible,
			key + " the silk needs time to tighten")
	_mapped_floor(_map, key, center, false, "loose silk")
	await _frames(28)
	_expect(not _pair._bridge[0].disabled and paper.floor_runs(key).size() == _rows[key] + 1,
			key + " supported surface")
	_support(true)
	_mapped_floor(_map, key, center, true, "working span")
	await _coast(_joint().x + 30 * way)
	_expect(_on(_pair._ends) and _pair._cloth._lit > 0.0, key + " ski over the new silk at " + str(_foot()))
	await _coast(_pair._posts[int(way > 0)].x)
	await _cast(-way)


func _support(across: bool) -> void:
	var rails: Array = _rider.snow_contact._shelves
	var frame: Transform2D = _map.active.global_transform
	for rail: PackedVector2Array in _pair._decks:
		_expect(rails.count(frame * rail) == 1, _room.id + " keep both original landings")
	_expect(rails.count(frame * _pair._ends) == int(across), _room.id + " match the cloth")


func _choice() -> void:
	const KEY := "wake_arch"
	await _below(KEY, -355)
	await _coast(_pair._seat.x + 245)
	_expect(_on(_room.ground) and not _pair._flying, "keep the old low road")
	await _below(KEY)
	Input.action_press("jump")
	await _frames(4)
	_release()
	await _land()
	_expect(_on(_room.ground) and _rider.hp == GameManager.player_max_hp, "drift back through the gap")
	await _below(KEY)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(9)
	_release()
	Input.action_press("brake")
	await _land()
	_expect(_on(_room.ground) and absf(_foot().x - _pair._seat.x) < 110, "brake and land below")
	await _below(KEY, -213)
	Input.action_press("jump")
	await _frames(5)
	_expect(not _pair._flying, "no long reach yet")
	GameManager.set_story_flag(Sails.Gifts.KITE.part)
	GameManager.set_story_flag(Sails.Gifts.KITE.service)
	await _below(KEY, -213)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _frames(14)
	_expect(_pair._flying, "the serviced kite catches earlier")
	_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT * 5)
	_release()
	await _frames(3)
	_expect(not _pair._flying and _pair._soft == 0.0, "a nearby reset clears the silk")
	for i in 2:
		_expect(not GameManager.has_story_flag(Sails.mark(KEY, i)), "no credit on a reset or brake")
	GameManager.set_story_flag(Sails.Gifts.KITE.part, false)
	GameManager.set_story_flag(Sails.Gifts.KITE.service, false)

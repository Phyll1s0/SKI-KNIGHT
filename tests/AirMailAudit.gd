extends "res://tests/SortingPressAudit.gd"

const Air := preload("res://scripts/systems/AirMail.gd")
const Post := preload("res://scripts/systems/LastPost.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
var _flock: Air


func _ready() -> void:
	_start(_fly)


func _fly() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	await _visit()
	await _miss("Slate", 1)
	_expect(InteractionFocus.idle_caption == Air.HOME, "learn to return before printing a letter")
	await _step("Slate", false)
	await _miss("SnowEaves", 1)
	await _land_low()
	await _miss("Dormer", -1)
	await _enter(Post.BRANCH, 2210)
	_expect(not _flock._birds.visible and _flock._takeoff == Air.EMPTY, "return to the post without a spare jump")
	await _send(Post.BRANCH, 1)
	_no_stamp()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	for skill in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(skill)
	for flag in [Gifts.KITE.part, Gifts.KITE.service]:
		GameManager.set_story_flag(flag)
	await _visit()
	await _miss("Slate", 1)
	_expect(InteractionFocus.idle_caption == Air.NEXT, "the saved letter opens a new way over the same gap")
	await _step("Dormer", true)
	_no_stamp()
	await _miss("RedSpur", -1)
	await _step("ReturnLine", true)
	await _miss("ClockGallery", -1)
	await _step("ClockGallery", false)
	_expect(not _site.get_node("ClockSling")._on_deck(_rider), "the clock landing stays clear of the bucket")
	await _miss("Reversal", 1)
	Input.action_press("brake")
	await _step("Reversal", false)
	await _leave_hill()
	for note in failures:
		push_error(note)
	if failures.is_empty():
		print("AIR_MAIL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _visit() -> void:
	await _load_hill("TestMap")
	_site = _map.get_node("LastPost")
	_room = {"origin":_site.global_position, "id":Post.BRANCH}
	_flock = _site.get_node("AirMail")


func _foot() -> Vector2:
	return _boot()


func _no_stamp() -> void:
	for id in Post.MARKS:
		_expect(not GameManager.has_story_flag(id), "the flight cannot stamp " + id)


func _rail(deck: String) -> PackedVector2Array:
	return Air.Banks.Snow.rail_edge(_site.get_node(deck))


func _miss(deck: String, way: int) -> void:
	var rail := _rail(deck)
	var lip := rail[0].x if way < 0 else rail[-1].x
	await _on_snow(rail, lip - way * 390)
	Input.action_press("move_left" if way < 0 else "move_right")
	for i in 200:
		await get_tree().physics_frame
		if _flock._beat > 0:
			break
	await _frames(12)
	_release()
	_expect(_flock._birds.visible and not _rider.is_on_floor(), deck + " calls the swallows")


func _step(deck: String, wax: bool) -> void:
	Input.action_press("jump")
	await _frames(3)
	_release()
	await _land()
	await _frames(96)
	_expect(_on(_rail(deck)) and absf(_rider.velocity.x) < 1, "stand clear of the edge at " + deck)
	_expect((_rider.wax_remaining > 0.0) == wax, deck + " only a crossing warms the runners")
	_expect(not _flock._birds.visible and _flock._lesson.knows(Air.NEXT if wax else Air.HOME),
			deck + " fold the wings on landing")
	_expect(_rider.hp == GameManager.player_max_hp, deck + " land safely")


func _land_low() -> void:
	for i in 330:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_expect(_rider.is_on_floor() and _foot().y > 1000 and _rider.hp == GameManager.player_max_hp,
			"letting the birds go is a safe way down")

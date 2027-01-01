extends "res://tests/RidgeRide.gd"

const Lift := preload("res://scripts/patrol/VesperLift.gd")
const Patch := Lift.Patch
const POOL := "vesper_dam"

var _lift: Lift
var _deck: PackedVector2Array


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	for k in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(k)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	var empty := SaveSystem.capture_progress().duplicate(true)
	await _gate()
	await _coast(_lift.position.x + 550, true)
	_expect(not Lift.complete() and _lift._seen == [false, false], "passing under both wheels is not a ride")
	_expect(_surface() == Patch.SLUSH, "unlit pool")
	await _ride(0)
	_expect(_lift._seen == [true, false], "a single visit at the sun crest")
	await _reopen()
	_expect(_lift._seen == [true, false] and _surface() == Patch.SLUSH, "remember just one crest")
	await _leave_hill()
	SaveSystem.apply_progress(empty, true)
	GameManager.set_story_flag("sun_seed")
	for key in Lift.Echo.TONES:
		GameManager.set_story_flag(key)
	await _gate()
	_expect(_lift._echo and not _lift._clock.beaming(), "no loose copy of the lens")
	GameManager.take_damage(35)
	var wounded := GameManager.player_hp
	await _ride(0, 72)
	_expect(GameManager.player_hp == wounded and not Lift.complete(), "no healing on first crest")
	await _transfer()
	_expect(Lift.complete() and _surface() == Patch.TRACK, "shared signal dries the snow")
	_expect(GameManager.player_hp == wounded + 24, "one award from both wheels")
	_expect(GameManager.has_story_flag("sun_seed") and not GameManager.has_story_flag("iris_set"),
			"the lens is available at the workshop")
	await _reopen()
	_expect(_lift._seen == [true, true] and _surface() == Patch.TRACK, "both lights and snow after restart")
	GameManager.take_damage(34)
	var again := GameManager.player_hp
	await _ride(1, -72)
	await _overhead()
	_expect(GameManager.player_hp == again, "no fall penalty or repeat reward")
	await _leave_hill()
	GameManager.set_story_flag("iris_set")
	await _gate()
	_expect(not _lift._clock.can_reflect(), "installed glass does not travel")
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("VESPER_LIFT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _gate() -> void:
	await _load_hill("ChimeFault")
	await _arrive(POOL, 15730)
	_lift = _map.active.get_node("VesperLift")
	_deck = _room.sections[4].bridge


func _reopen() -> void:
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _gate()


func _surface() -> int:
	for strip in _rider.snow_patches:
		if strip.get_parent() == _map.active and absf(strip.position.x - _lift.position.x) < 200.0:
			return strip.kind
	return -1


func _ride(side: int, offset := 0.0) -> void:
	var hub: Vector2 = Lift.HUB[side]
	_lift._phase = 0 if side == 0 else Lift.STEP * 0.57
	await _on_snow(_deck, _lift.position.x + hub.x + offset)
	Input.action_press("brake")
	await _frames(10)
	Input.action_press("jump")
	for t in 505:
		await get_tree().physics_frame
		if t == 68:
			Input.action_release("jump")
		var k := _lift._board
		if k >= 0 and _lift._rail[k].position.y < hub.y - 101:
			Input.action_release("jump")
			await _frames(3)
			_expect(_lift._seen[side], "wheel light from moving snow")
			return
	_release()
	_expect(false, "missed wheel " + str(side))


func _transfer() -> void:
	Input.action_release("brake")
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(9)
	_expect(_lift._clock.beaming() and not Lift.complete(), "the glint cannot light a wheel in mid-air")
	await _land()
	Input.action_press("brake")
	await _frames(4)
	_expect(_lift._board >= 3 and Lift.complete(), "light passed on actual landing")
	await _frames(400)
	_expect(_lift._board >= 3 and not _lift._clock.beaming(), "stay mounted after the glint returns")
	_release()


func _overhead() -> void:
	Input.action_release("brake")
	Input.action_press("move_right")
	Input.action_press("jump")
	var above := false
	var visible_all_the_way := true
	for t in 200:
		await get_tree().physics_frame
		if t == 18:
			Input.action_release("jump")
		if t == 26:
			Input.action_press("jump")
		if _rider.is_on_floor() and t > 5:
			break
		above = above or _foot().y < 0
		var y := _rider.get_global_transform_with_canvas().origin.y
		if _map._active_map_room_id != POOL or y < 60 or y > 681:
			visible_all_the_way = false
	_release()
	_expect(above and visible_all_the_way and _rider.is_on_floor(), "outside double jump stays in the room")

extends "res://tests/RidgeRide.gd"

const Paper := preload("res://scripts/patrol/PaperCrossing.gd")
const Chimes := preload("res://scripts/patrol/BellFlight.gd")
const ROOM := "fold_closet"


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("WindAbbey")
	await _arrive(ROOM, 8560)
	_old_berths()
	await _open_and_return()
	await _leave_hill()
	var save := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(save.story_flags.get(Paper.OPEN, false), "the paper flock survives closing the room")
	SaveSystem.apply_progress(save, true)
	await _load_hill("WindAbbey")
	await _outbound()
	await _leave_hill()
	await _pair_keepsake("WindAbbey", ROOM, Paper.TIE)
	await _load_hill("WindAbbey")
	await _bound()
	await _leave_hill()
	for error in failures:
		push_error(error)
	if failures.is_empty():
		print("PAPER_CROSSING_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _old_berths() -> void:
	var roof: PackedVector2Array = _room.sections[2].bridge
	var deck: Dictionary = _room.decks.filter(func(b): return b.surface == roof)[0]
	for i in 60:
		var x := lerpf(roof[0].x + 12, roof[-1].x - 12, i / 59.0)
		var road: Vector2 = _room.origin + Land.foot(_room.ground, x) + Vector2.UP * 24
		_expect(_map.book.settle_position(road) == road, "leave the lower skier below the paper bridge")
		var pos: Vector2 = _room.origin + Land.foot(deck.former_surface, x) + Vector2.UP * 25
		var now: Vector2 = _map.book.settle_position(pos)
		_expect(now.distance_to(_room.origin + Land.foot(roof, x) + Vector2.UP * 30) < 1,
				"the previous arch should return above the new ski line")
	var bow: PackedVector2Array = _room.exposure.runs[0]
	var old: PackedVector2Array = _room.decks.filter(func(b): return b.surface == bow)[0].former_surface
	for x in range(4330, 4750, 6):
		var old_boots: Vector2 = _room.origin + Land.foot(old, x) + Vector2.UP * 24
		var restored: Vector2 = _map.book.settle_position(old_boots) - _room.origin
		var height := Land.foot(bow, x).y - restored.y
		_expect(absf(restored.x - x) < 1 and height >= 20 and height < 80,
				"keep saved boots on the bell shelf even where its old surface was close to snow")


func _open_and_return() -> void:
	var rig: Paper = _map.active.get_node("PaperCrossing")
	var bell: Chimes = _map.active.get_node("BellFlight")
	await _coast(10300)
	_expect(not rig._open and bell._played.is_empty(), "coasting cannot unfold the cranes or ring high notes")
	await _arrive(ROOM, Paper.HOOK + 727)
	await _coast(Paper.HOOK + 97)
	Input.action_press("move_left")
	Input.action_press("attack")
	await _frames(4)
	Input.action_release("attack")
	await _frames(7)
	await _hop(-1)
	_expect(_on(_room.sections[2].bridge) and rig._open and not rig._tied, "cut and jump from under the arch")
	_expect(bell._played.is_empty(), "using the birds never guesses the bell code")
	await _coast(8375)
	await _hop(-1)
	_expect(_on(_room.ribbons[0].surface), "cross the western fold")
	await _coast(4640, true)
	_expect(_on(_room.exposure.runs[0]) and bell._played == "大",
			"the western bird returns to the missed high bells")
	await _coast(6980)
	_expect(bell._played == "大大", "return high before the bridge")
	await _coast(9160)
	_expect(bell._played == "大大小", "first low bell under the paper kite")
	await _coast(10980)
	_expect(bell._played == "大大小小" and bell._box._unlatched() and not bell._box._opened,
			"finish on the old low route, leave the reward in its box")


func _outbound() -> void:
	await _arrive(ROOM, Paper.HOOK)
	var rig: Paper = _map.active.get_node("PaperCrossing")
	_expect(rig._open and not rig._tied and rig._tops[3].disabled, "revisit before the photo climb")
	var hp := GameManager.player_hp
	await _hop(1)
	_expect(_on(_room.sections[2].bridge), "take off again without another cut")
	for i in [1, 2]:
		await _coast(10346 if i == 1 else 11240)
		await _hop(1)
		_expect(_on(_room.ribbons[i].surface), "short jump reaches the next paper back")
	await _coast(13180, true)
	_expect(_on(_room.ground) and GameManager.player_hp == hp, "the eastern wing clears the guard")


func _hop(way: int) -> void:
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(5)
	Input.action_release("jump")
	await _land()


func _bound() -> void:
	for way in [-1, 1]:
		await _arrive(ROOM, Paper.HOOK)
		var rig: Paper = _map.active.get_node("PaperCrossing")
		_expect(rig._open and rig._tied, "sash ties both sides after collecting the two keepsakes")
		await _hop(way)
		await _coast(7735 if way < 0 else 12270)
		_expect(_on(_room.ribbons[0 if way < 0 else 2].surface), "ski all the way without a gap jump")

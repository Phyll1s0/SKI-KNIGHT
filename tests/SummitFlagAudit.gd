extends "res://tests/RidgeRide.gd"

const Pair := preload("res://scripts/patrol/CornicePair.gd")
const Mast := preload("res://scripts/effects/RidgeStandard.gd")
const GAPS := ["flag_base", "blue_rise", "last_banner", "rim_light", "crossing_ears"]
var _pair: Pair
var _arch: PackedVector2Array


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	for move in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(move)
	await _load_hill("MoonTraverse")
	var forms := []
	for key in GAPS:
		await _find_arch(key)
		var shape := (_arch[3] - _arch[2]).round()
		_expect(not forms.has(shape), "repeated bridge " + key)
		forms.append(shape)
		_former_snow()
		await _miss_and_return()
		if key == "last_banner":
			await _swallow()
		for way in [1, -1]:
			GameManager.set_story_flag(_pair.key, false)
			await _leap(way, 392, 64, 57)
			_expect(GameManager.has_story_flag(_pair.key), key + " high crossing " + str(way))
			_expect(_rider.hp == GameManager.player_max_hp, key + " safe landing")
	# A full run on the fast board clears the tip and lands down the
	# bank. Keep that crossing even on the more distant slopes.
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	for key in GAPS:
		await _find_arch(key)
		for way in [1, -1]:
			GameManager.set_story_flag(_pair.key, false)
			await _leap(way, 440, 45, 34)
			var deck := _arch.slice(3) if way > 0 else _arch.slice(0, 3)
			_expect(_on(deck) and _pair._won, key + " fast landing " + str(way))
			_expect(_rider.hp == GameManager.player_max_hp, key + " hurt on the runout")
	await _raise()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("old_mark", 13400)
	var standard: Mast = _map.active.marks.old_summit.standard
	_expect(standard.hoisted and standard._length == 1.0 and _map.active.gates.flag_fall.can_focus() == false,
			"the cloth survives a restart, the mouth cannot be used from below")
	await _find_arch("last_banner")
	_expect(_pair._won and _pair._sails, "old flag and mirror bird on return")
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("SUMMIT_FLAG_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _find_arch(key: String) -> void:
	await _arrive(key, 530)
	for child in _map.active.get_children():
		if child is Pair:
			_pair = child
			_arch = _pair.path
			return
	_expect(false, key + " missing pair")


func _former_snow() -> void:
	var found := 0
	for deck in _room.decks:
		if not deck.has("former_surface"):
			continue
		found += 1
		var edge: PackedVector2Array = deck.surface
		for span: PackedVector2Array in [deck.former_surface, edge]:
			for i in 33:
				var x := lerpf(span[0].x + 1, span[-1].x - 1, i / 32.0)
				var at: Vector2 = _room.origin + Land.foot(span, x) + Vector2.UP * 24
				var next: Vector2 = _map.book.settle_position(at) - _room.origin
				var clearance := Land.foot(edge, next.x).y - next.y
				_expect(next.x >= edge[0].x and next.x <= edge[-1].x and clearance > 19 and clearance < 80,
						_room.id + " return to the saved bank")
				if span == edge:
					_expect(next.distance_to(at - _room.origin) < 0.1, "current bank moved")
	_expect(found == 2, "both old supports marked")


func _leap(way: int, run: int, near: int, hold: int) -> void:
	var left := way > 0
	var lip := _arch[2 if left else 3].x
	await _on_snow(_arch.slice(0, 3) if left else _arch.slice(3), lip - (near + run) * way)
	Input.action_press("move_right" if left else "move_left")
	for tick in 240:
		await get_tree().physics_frame
		if (lip - _foot().x) * way <= near:
			break
	Input.action_press("jump")
	await _frames(hold)
	Input.action_release("jump")
	await _land()


func _miss_and_return() -> void:
	await _leap(1, 26, 141, 6)
	_expect(_on(_room.ground) and _pair._line and not _pair._won, _room.id + " coast into the safety line")
	Input.action_press("brake")
	await _frames(25)
	Input.action_press("jump")
	Input.action_press("move_left")
	await _frames(3)
	_expect(_pair._rising, "pickup from the actual landing")
	Input.action_release("brake")
	await _land()
	_expect(_on(_arch.slice(0, 3)) and not _pair._won and not _pair._line, _room.id + " retry without scoring")
	_expect(_rider.hp == GameManager.player_max_hp, "miss cost health")


func _swallow() -> void:
	await _leap(1, 26, 141, 80)
	_expect(not _pair._won, "short run without the swallow")
	GameManager.set_story_flag(Pair.DAWN)
	await _leap(1, 26, 141, 80)
	_expect(_pair._won and _pair._art._bird.visible, "swallow carries the same short run")


func _raise() -> void:
	await _arrive("old_mark", 13400)
	var stop = _map.active.marks.old_summit
	await _on_snow(_room.sections[3].landing_deck.surface, stop.position.x - 63)
	var standard: Mast = stop.standard
	for i in 3:
		var key: String = Mast.Lamp.JOBS[i]
		GameManager.set_story_flag(key, false)
		await _frames(12)
		_press_interact()
		await _frames(4)
		_expect(not standard.hoisted and not standard._lit[i]
				and InteractionFocus._observation.begins_with(Mast.ROOM[i]), "missing " + key)
		GameManager.set_story_flag(key)
	await _frames(6)
	_expect(not _map.active.gates.flag_fall.can_focus(), "don't use the chute from the mast")
	_press_interact()
	_press_interact()
	await _frames(51)
	_expect(standard.hoisted and standard._length > 0 and standard._length < 1, "unfurl only on contact")
	await _frames(93)
	_expect(standard._length == 1 and not stop.can_focus(), "raised once")
	for i in 3:
		_expect(standard._lamps[i]._warm == 1, "lit lantern")

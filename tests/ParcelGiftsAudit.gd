extends "res://tests/SnowLoadAudit.gd"

const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Parcels := preload("res://scripts/patrol/SideContours.gd").PARCELS
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")


func _survey() -> void:
	# SnowLoadAudit protects personal profiles before dispatching this survey.
	_check_receipts()
	lane.position = Vector2(-8000, -3000)
	add_child(lane)
	lane.add_child(Hill.snowline(PackedVector2Array([bed[0], bed[1], Vector2(4200,810), Vector2(0,810)])))
	runner = Rider.instantiate()
	Circuit.prepare_runner(runner)
	lane.add_child(runner)
	await _float_ring()
	await _paper_kite()
	await _brace()
	await _air_step()
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PARCEL_GIFTS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _check_receipts() -> void:
	var original := SaveSystem.capture_progress().duplicate(true)
	var slots := []
	for post in Parcels.values():
		var gift: Dictionary = post.gift
		_expect(gift.slot not in slots and Gifts.BY_SLOT[gift.slot] == gift, "one gift per slot")
		slots.append(gift.slot)
		for order in [[post.part, post.service], [post.service, post.part]]:
			GameManager.story_flags.clear()
			GameManager.set_story_flag(order[0])
			_expect(not Gifts.earned(gift), "no half receipt for " + order[0])
			var hint := Gifts.hint(gift)
			_expect(hint.contains(gift.local_job) == (order[0] == post.part) and
				hint.contains(gift.parcel_job) == (order[0] == post.service), "only show unfinished work")
			GameManager.set_story_flag(order[1])
			_expect(Gifts.earned(gift), "both routes award " + gift.home)
			var old := original.duplicate(true)
			old.story_flags = {post.part:1, post.service:true}
			SaveSystem.apply_progress(old, true)
			_expect(Gifts.earned(gift), "existing save knows " + gift.name)
			if gift.slot not in [Slot.SNOWBOARD, Slot.SWORD]:
				EquipmentManager.unequip(gift.slot)
				_expect(not Gifts.active(gift), "lost kit suspends " + gift.name)
				_expect(Gifts.hint(gift).contains(EquipmentManager.SLOT_NAMES[gift.slot])
					and not Gifts.hint(gift).contains("可学"), "name the missing kit, not an unfinished job")
				EquipmentManager.equip(gift.slot)
			_expect(Gifts.active(gift), "equipping activates " + gift.name)
	_expect(slots.size() == 5, "all five stations are represented")
	SaveSystem.apply_progress(original)
	for gift in Gifts.BY_SLOT.values():
		_expect(not Gifts.earned(gift), "no gift leaks to a new journey")
		GameManager.set_story_flag(gift.part)
		GameManager.set_story_flag(gift.service)


func _release() -> void:
	for action in ["brake", "move_left", "move_right", "attack", "jump"]:
		Input.action_release(action)


func _float_ring() -> void:
	var slush := Patch.place(lane, runner, bed, 2100, 580, Patch.SLUSH)
	for way in [1,-1]:
		for worn in [false, true]:
			if worn:
				EquipmentManager.equip(Slot.SUIT)
			else:
				EquipmentManager.unequip(Slot.SUIT)
			await _begin(115, way, 325.0)
			await _frames(3)
			Input.action_press("jump")
			await _frames(2)
			print("SKIP ",way," ",worn," ",runner.velocity," wet=",runner.snow_contact.wet)
			_expect((runner.velocity.x * way > 400.0) == worn and (runner.velocity.y < runner.jump_force) == worn,
				"carry the wet takeoff only in the suit")
			_expect((runner.snow_contact.wet == 0.0) == worn, "leave the water cleanly")
			_release()
	slush.free()


func _paper_kite() -> void:
	for line in ["plain", "short", "long"]:
		var deploy: bool = line != "plain"
		GameManager.set_story_flag(Gifts.KITE.service, deploy)
		runner.travel_rescue_passage(lane.to_global(Vector2(1550, 80)))
		GameManager.heal(999)
		runner._invincible_timer = 0.0
		runner.velocity.x = 300
		await _frames(22)
		var approach: float = runner.velocity.x
		if line == "long":
			Input.action_press("move_right")
		Input.action_press("brake")
		await _frames(12)
		var moves = runner._parcel_moves
		_expect((runner.velocity.y < 180.0) == deploy, "a fresh press can slow a fall")
		if line == "short":
			_expect(runner.velocity.x > approach * 0.4 and runner.velocity.x < approach * 0.85, "a centered kite sheds speed above a narrow bank")
		else:
			_expect(runner.velocity.x >= approach - 1.0, line + " jump keeps its approach speed")
		print("KITE ", line, " from ", approach, " to ", runner.velocity.x)
		_expect((is_instance_valid(moves._kite) and moves._kite.visible) == deploy, "deploy the paper kite")
		Input.action_release("brake")
		await _frames(3)
		var falling := runner.velocity.y
		Input.action_press("brake")
		await _frames(5)
		_expect(runner.velocity.y > falling, "a second pull cannot open another kite")
		_release()
		await _frames(75)
		print("GLIDE ",line," hp=",runner.hp," at=",runner.position)
		_expect(runner.is_on_floor(), "reach the lower sill")


func _brace() -> void:
	EquipmentManager.equip(Slot.HELMET)
	for mode in ["early","back","catch"]:
		GameManager.heal(999)
		await _begin(0,1,0)
		_release()
		runner._invincible_timer = 0.0
		runner.face_passage_exit(false)
		Input.action_press("brake")
		await _frames(26 if mode == "early" else 3)
		var turret = _enemy(100)
		turret.position.x = runner.position.x + (-15 if mode == "back" else 15)
		await _frames(5)
		print("BRACE ",mode," hp=",runner.hp," edge=",runner.edge_speed)
		_expect((runner.hp == GameManager.player_max_hp) == (mode == "catch"), "front only, on time: " + mode)
		_expect((runner.edge_speed > 0) == (mode == "catch"), "bank contact once: " + mode)
		turret.free()
		if mode == "catch":
			Input.action_press("move_left")
			Input.action_press("jump")
			await _frames(3)
			_expect(runner._spring_jump and runner.velocity.x < -150, "turn a patrol into a spring")
		_release()
		await _frames(26)


func _enemy(offset: float):
	var enemy = preload("res://scenes/enemies/IceTurret.tscn").instantiate()
	enemy.position = runner.position + Vector2(offset,0)
	lane.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _air_step() -> void:
	for earned in [false,true]:
		GameManager.set_story_flag(Gifts.FLAG.part, earned)
		await _begin(0,1,0)
		_release()
		runner.face_passage_exit(false)
		await _frames(2)
		Input.action_press("jump")
		await _frames(28)
		_expect(not runner.is_on_floor(), "leave the ground before striking")
		Input.action_release("jump")
		var enemy = _enemy(62)
		var hp: int = enemy.hp
		Input.action_press("attack")
		await _frames(10)
		Input.action_release("attack")
		_expect(not runner.is_on_floor() and enemy.hp < hp, "the airborne blade must connect")
		var moves = runner._parcel_moves
		_expect((moves.foothold > 0) == earned, "a real hit grants the flag step")
		enemy.free()
		Input.action_press("jump")
		await _frames(3)
		print("STEP ",earned," ",runner.velocity)
		_expect((runner.velocity.y < -350.0) == earned, "fresh jump from a hit")
		moves.find_foothold()
		_expect(moves.foothold == 0.0, "one step per flight")
		_release()
		await _frames(80)

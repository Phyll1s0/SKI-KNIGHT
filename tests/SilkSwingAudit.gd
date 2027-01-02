extends "res://tests/RidgeRide.gd"

const Swing := preload("res://scripts/patrol/SilkSwing.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("WindAbbey")
	for key in Swing.RIGS:
		for way in [1, -1]:
			for back in [false, true]:
				await _catch(key, way, back)
	await _loose_end()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SILK_SWING_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _loose_end() -> void:
	var x := float(Swing.RIGS.fray_cliff)
	var kite := Swing.Gifts.KITE
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	for i in 4:
		await _arrive("fray_cliff", x)
		var silk := _map.active.get_node("SilkSwing") as Swing
		Input.action_press("jump")
		Input.action_press("brake")
		await _frames(11)
		_expect(silk._seated and _rider.sprite.frame == 7, "catch the bar with the free hand")
		if i == 0:
			_release()
		elif i == 1:
			_rider._hurt_control_timer = 0.37
		else:
			GameManager.set_story_flag(kite.part)
			GameManager.set_story_flag(kite.service)
			EquipmentManager.equip(kite.slot)
			for tick in 54:
				if silk._side != 0:
					break
				await get_tree().physics_frame
			_expect(silk._side != 0 and absf(silk._arc) < 0.71, "kite catches a smaller arc")
			_release()
			await _frames(4)
			_expect(_rider.velocity.y < -492, "releasing both keys keeps the cast")
			if i == 3:
				Input.action_press("jump")
				await _frames(3)
				Input.action_release("jump")
				await _frames(3)
				_expect(_rider._double_jump_used and _rider.velocity.y > -250,
						"a fresh midair hop can still be cut short")
		await _frames(4)
		_expect(not silk._seated and _rider._current_anim_name != "grip", "bar never owns the next action")
		await _land()
		if i < 2:
			_expect(_on(_room.ground), "let go or take a hit below the arch")


func _catch(key: String, way: int, back: bool) -> void:
	var x: float = Swing.RIGS[key]
	await _arrive(key, x - way * 272)
	var silk := _map.active.get_node("SilkSwing") as Swing
	var hp := GameManager.player_hp
	_rider.velocity.x = way * 410
	await _coast(x - way * 108)
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(3)
	Input.action_press("brake")
	var caught := false
	var seen := false
	var released := false
	var exit_side := -way if back else way
	var crest := -1
	for tick in 259:
		await get_tree().physics_frame
		if silk._seated:
			caught = true
			Input.action_release("move_right")
			Input.action_release("move_left")
		if silk._side == way:
			seen = true
		if seen and silk._side == exit_side and not released:
			if crest < 0:
				crest = tick
			if tick >= crest + 5:
				Input.action_release("brake")
				Input.action_release("jump")
				released = true
		if tick > 8 and _rider.is_on_floor():
			break
	_release()
	var desc := "%s from %d to %d " % [key, way, exit_side]

	_expect(caught and seen and released and not silk._seated, desc + "let go in the arc")
	_expect(_on(silk._rail) and (_foot().x - x) * exit_side > 100, desc + "on the upper rail")
	_expect(GameManager.player_hp == hp, desc + "no drop")
	if way == 1 and back:
		await _linked(key)


func _stop_at(x: float) -> void:
	var direction := signf(x - _foot().x)
	var key := "move_right" if direction > 0 else "move_left"
	for tick in 300:
		var distance := (x - _foot().x) * direction
		var speed := maxf(0, _rider.velocity.x * direction)
		if distance < 5.0 + speed * speed / 2370.0:
			break
		Input.action_press(key)
		await get_tree().physics_frame
	_release()
	Input.action_press("brake")
	await _frames(34)
	_release()


func _linked(key: String) -> void:
	match key:
		"wind_mill":
			var hub = _map.active.marks.twin_vanes
			var herbs = _map.active.marks.mill_herbs
			await _stop_at(hub.position.x)

			_press_interact()
			await _frames(6)
			_expect(not GameManager.has_story_flag("twin_vanes"), "a new approach cannot repair either sail")
			for flag in hub.data.requires:
				GameManager.set_story_flag(flag)
			await _frames(7)
			_press_interact()
			await _frames(20)
			_expect(GameManager.has_story_flag("twin_vanes"), "repair both sails beside the landing")
			GameManager.player_hp = 30
			await _stop_at(herbs.position.x)

			_press_interact()
			await _frames(14)
			_expect(GameManager.has_story_flag("mill_herbs") and GameManager.player_hp == 74,
					"take the unlocked herbs on the return")
		"dyer_hall", "red_card":
			var target := "camp_cloth" if key == "dyer_hall" else "bright_loom"
			var door = _map.active.gates[target]
			await _stop_at(door.position.x)

			if door.locked():
				_press_interact()
				await _frames(12)
				_expect(_map.active.route.id == key, "the original camp curtain still locks the entrance")

				GameManager.set_story_flag(door.unlock_flag)
				await _frames(7)
			_press_interact()
			await _frames(90)
			_expect(_map.active.route.id == target, key + " enter the side passage on skis")
		"fray_cliff":
			var shuttle = _map.active.get_node("ThreadShuttle")
			await _coast(13894)
			Input.action_press("move_left")
			Input.action_press("jump")
			var met := false
			for tick in 83:
				await get_tree().physics_frame
				if shuttle._aboard == shuttle.WEST:
					met = true
					break
			_release()

			_expect(met and not GameManager.has_story_flag(shuttle.WEFT), "meet the first shuttle without skipping its transfer")

extends "res://tests/SkiTraversalAudit.gd"

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Slot := EquipmentManager.Slot
const Rider := preload("res://scenes/player/Player.tscn")
var runner: CharacterBody2D
var lane := Node2D.new()
var bed := PackedVector2Array([Vector2(0, 560), Vector2(4200, 560)])


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_survey.call_deferred()


func _survey() -> void:
	lane.position = Vector2(-15120, -104490)
	add_child(lane)
	lane.add_child(Hill.snowline(PackedVector2Array([bed[0], bed[1], Vector2(4200, 810), Vector2(0, 810)])))
	runner = Rider.instantiate()
	lane.add_child(runner)
	preload("res://scripts/patrol/RidgeCircuit.gd").prepare_runner(runner)
	for way: int in [1, -1]:
		await _water(way)
		await _stones(way)
		await _joint(way)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_LOAD_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _begin(offset: float, way: int, speed := 480.0) -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	runner.travel_rescue_passage(lane.to_global(Vector2(2100 - way * offset, 536)))
	await _frames(5)
	_expect(runner.is_on_floor(), "probe on surveyed floor")
	runner.velocity.x = speed * way
	Input.action_press("move_right" if way > 0 else "move_left")


func _rank(slot: int, n: int) -> void:
	for k in range(1, EquipmentManager.refit_limit(slot) + 1):
		GameManager.set_story_flag(EquipmentManager._refit_flag(slot, k), k <= n)


func _water(way: int) -> void:
	var pool := Patch.place(lane, runner, bed, 2100, 620, Patch.SLUSH)
	var results := []
	for n in 5:
		_rank(Slot.SNOWBOARD, n)
		_rank(Slot.SUIT, mini(2, n-1))
		if n > 0:
			EquipmentManager.equip(Slot.SUIT)
		else:
			EquipmentManager.unequip(Slot.SUIT)
		await _begin(308, way)
		for frame in 165:
			await get_tree().physics_frame
			if (runner.position.x - 2100) * way > 310.0:
				break
		_expect((runner.position.x - 2100) * way >= 310.0, "water has a walkable exit")
		var speed := runner.velocity.x * way
		results.append(roundi(speed))
		_expect(absf(speed - (300 + 27 * n)) < 6, "actual wax steps %d: %s" % [n, speed])
		_expect(is_equal_approx(runner.snow_contact.wet, [1.0, 0.65, 0.35, 0.0, 0.0][n]),
				"suit shortens only the trailing drag")
		var before := runner.velocity.x
		await _frames(1)
		var gain := absf(runner.velocity.x - before)
		var push: float = runner.ski_accel / Engine.physics_ticks_per_second
		_expect(absf(gain - push * (0.52 if n < 3 else 1.0)) < 0.12, "thaw stride %d: %f" % [n, gain])
	print("THAW ", way, " ", results)
	_rank(Slot.SNOWBOARD, 0)
	EquipmentManager.unequip(Slot.SUIT)
	await _begin(220, way, 0)
	for i in 220:
		await get_tree().physics_frame
		if (runner.position.x - 2100) * way > 310:
			break
	_expect((runner.position.x - 2100) * way > 310, "start from rest, no equipment")
	runner.travel_rescue_passage(lane.to_global(Vector2(560, 536)))
	_expect(runner.snow_contact.wet == 0.0, "a passage does not carry the wet timer")
	runner.take_damage(1, runner.global_position + Vector2(60, 0), "passage", RiderImpact.LIGHT)
	_expect(runner._hurt_control_timer > 0, "enter the passage while recovering")
	runner.travel_rescue_passage(lane.to_global(Vector2(2100, 536)))
	_expect(runner._hurt_control_timer == 0 and runner._invincible_timer > 0, "leave hurt assist, keep immunity")
	await _frames(2)
	_expect(runner.snow_contact.wet > 0, "read water immediately on the other side")
	pool.free()


func _stones(way: int) -> void:
	var bank := Patch.place(lane, runner, bed, 2100, 340, Patch.SCREE)
	var results := []
	for n in 5:
		if n > 0:
			EquipmentManager.equip(Slot.HELMET)
		else:
			EquipmentManager.unequip(Slot.HELMET)
		_rank(Slot.HELMET, mini(n - 1, 2))
		GameManager.set_story_flag("workshop_prism", n == 4)
		await _begin(165, way)
		await _frames(1)
		var after := runner.velocity.x * way
		results.append(roundi(after))
		_expect(absf(after - (480.0 - 184.0 * [1.0, 0.5, 0.4, 0.3, 0.24][n])) < 0.1,
				"one helmet multiplier per crossing")
		await _frames(7)
		_expect(runner.velocity.x * way > after and runner._stagger_timer <= 0, "no stun or repeated impacts")
	print("SCREE ", way, " ", results)
	EquipmentManager.unequip(Slot.HELMET)
	GameManager.set_story_flag("workshop_prism", false)
	await _begin(165, way)
	Input.action_release("move_right" if way > 0 else "move_left")
	Input.action_press("move_left" if way > 0 else "move_right", 0.005)
	await _frames(1)
	_expect(runner.velocity.x * way <= 296.1 and runner.snow_contact.shoulder > 0, "a small counterpress still hits rock")
	bank.free()


func _joint(way: int) -> void:
	var track := Patch.place(lane, runner, bed, 2100, 1560, Patch.TRACK)
	track.joint = true
	var forward := "move_right" if way > 0 else "move_left"
	var back := "move_left" if way > 0 else "move_right"
	for n: int in [0, 4]:
		_rank(Slot.SNOWBOARD, n)
		var expected := 116.0 * (1.0 - n * 0.15)
		await _begin(180, way)
		var loss := 0.0
		var drops := 0
		for i in 45:
			var old := absf(runner.velocity.x)
			await get_tree().physics_frame
			var change := old - absf(runner.velocity.x)
			if change > 1.0:
				loss += change
				drops += 1
		_expect(drops == 1 and absf(loss - expected) < 1, "one hard joint: %d, %f" % [drops, loss])
		Input.action_release(forward)
		Input.action_press(back)
		drops = 0
		for i in 115:
			var old := -runner.velocity.x * way
			await _frames(1)
			var change := old + runner.velocity.x * way
			if old > 0 and change > 1:
				drops += 1
				_expect(absf(change - expected) < 1, "same wax on the return crossing")
			if (runner.position.x - 2100) * way < -40: break
		_expect(drops == 1, "turn inside the track and cross its joint again")
		for action in [back, "brake"]:
			await _begin(4, way, runner.trail_speed())
			await _frames(1)
			var approach := runner.velocity.x * way
			Input.action_release(forward)
			Input.action_press(action)
			await _frames(1)
			_expect(approach - runner.velocity.x * way >= expected - 0.1, "joint under " + action)
			Input.action_release(action)
	# A second contact inside the width of the boot is still the same seam.
	await _begin(4, way)
	await _frames(2)
	Input.action_release(forward)
	runner.velocity.x = -480.0 * way
	await _frames(4)
	_expect(-runner.velocity.x * way > 450, "no duplicate impact while the boot straddles the joint")
	await _begin(0, way)
	await _frames(2)
	_expect(runner.velocity.x * way > 510, "setting off from the joint is not a crossing")
	track.free()

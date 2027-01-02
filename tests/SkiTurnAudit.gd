extends "res://tests/SkiTraversalAudit.gd"

const Rider := preload("res://scripts/player/Player.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const SPEED := 420.0
const BANK := 700.0
const FLAT := 2400.0
const GENTLE := 3850.0
const BOARD := EquipmentManager.Slot.SNOWBOARD
var bed := PackedVector2Array([Vector2(-5100, 645), Vector2(-3400, 560), Vector2(-2000, 560),
		Vector2(0, 160), Vector2(2000, 560), Vector2(3400, 560), Vector2(5100, 645)])
var hill := Node2D.new()
var skier: Rider
var ice: Patch
var side := 1
var back: String
var forward: String
var turns: Array[bool] = []


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	add_child(hill)
	hill.add_child(Hill.snowline(bed + PackedVector2Array([Vector2(5100, 850), Vector2(-5100, 850)])))
	skier = preload("res://scenes/player/Player.tscn").instantiate()
	hill.add_child(skier)
	skier.slope_turned.connect(func(frozen: bool): turns.append(frozen))
	ice = Patch.place(hill, skier, bed, 0, 10000, Patch.ICE)
	for direction: int in [-1, 1]:
		_face(direction)
		await _ordinary()
		await _novice()
		await _ice_coast()
		await _change_surface()
		await _continuous_bank()
		await _back_cut()
		await _hop()
		await _jump_edges()

	# The same high-assist setup must improve a known turn, not grant a new one.
	EquipmentManager.equip(BOARD)
	GameManager.set_story_flag("refit_wax_4")
	SnowOathManager.unlock_oath("return_edge", false)
	_expect(SnowOathManager.set_loadout(["return_edge"]), "equip the return edge")
	for direction: int in [-1, 1]:
		_face(direction)
		await _novice()
	GameManager.set_story_flag("refit_wax_4", false)
	EquipmentManager.unequip(BOARD)
	SnowOathManager.set_loadout([])

	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	for direction: int in [-1, 1]:
		_face(direction)
		var long_arc := await _arc(BANK, false)
		_expect(long_arc > 80.0 and long_arc < 145.0, "long parallel arc")
		await _ice_coast()
		await _parallel_stop()
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	await _parallel_stop()
	SkillManager.unlock(SkillManager.Skill.CARVING)
	for direction: int in [-1, 1]:
		_face(direction)
		var snow := await _arc(BANK, false)
		var blue := await _arc(BANK, true)
		var mirror := await _arc(FLAT, true)
		_expect(snow >= 50 and snow <= 80, "short snow arc")
		_expect(blue >= 100 and blue <= 150 and absf(blue - mirror) < 6, "ice takes priority over grade")
		await _dash()
		await _slow_edge()
		await _distant_bank()
		await _interrupt()
		TrailOptions.values.steady_brake = true
		var assisted := await _arc(BANK, true, 0.25)
		_expect(assisted > blue, "a light tilt loads the edge more slowly")
		TrailOptions.values.steady_brake = false
		EquipmentManager.equip(BOARD)
		GameManager.set_story_flag("refit_wax_4")
		SnowOathManager.set_loadout(["return_edge"])
		var wax_snow := await _arc(BANK, false)
		var wax_ice := await _arc(BANK, true)
		_expect(wax_snow < snow and wax_ice < blue and wax_ice > wax_snow, "assist preserves the surface order")
		_expect(skier.max_ski_speed == 850.0, "the upgraded pair keeps its usual cap")
		var fast := await _arc(BANK, true, 1.0, skier.max_ski_speed)
		_expect(fast > wax_ice * 3.0, "more speed costs more room to turn")
		GameManager.set_story_flag("refit_wax_4", false)
		EquipmentManager.unequip(BOARD)
		SnowOathManager.set_loadout([])
	_release()
	await _frames(24)
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("SKI_TURN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _face(direction: int) -> void:
	side = direction
	back = "move_left" if side > 0 else "move_right"
	forward = "move_right" if side > 0 else "move_left"


func _release() -> void:
	for key in ["move_left", "move_right", "brake", "jump", "attack"]:
		Input.action_release(key)


func _start(x: float, frozen := false, speed := SPEED) -> void:
	_release()
	ice.engaged = frozen
	skier.travel_rescue_passage(hill.to_global(Land.foot(bed, side * x)) + Vector2.UP * 30)
	skier.face_passage_exit(side < 0)
	await _frames(8)
	_expect(skier.is_on_floor(), "grounded fixture at " + str([side, x]))
	skier.velocity.x = side * speed
	turns.clear()


func _ordinary() -> void:
	for x: float in [FLAT, GENTLE]:
		await _start(x, false, 580)
		Input.action_press(back)
		await _frames(1)
		_expect(skier.velocity.x * side < 560 and skier.velocity.x * side > 520, "immediate flat steering with inertia")
		await _frames(30)
		_expect(skier.velocity.x * side < 0 and turns.is_empty(), "flat ground is free, not a slope turn")
	await _start(BANK, false, 110)
	Input.action_press(back, 0.35)
	await _frames(18)
	_expect(skier.velocity.x * side < 0 and turns.is_empty(), "slow slope alignment")
	await _start(1940, false, 580)
	Input.action_press(back)
	for tick in 24:
		await _frames(1)
		if absf(skier.get_floor_normal().x) <= 0.08: break
	var entry := skier.velocity.x * side
	await _frames(1)
	_expect(entry > 350 and entry - skier.velocity.x * side > 25, "first tick of flat grip")
	await _frames(26)
	_expect(skier.velocity.x * side < 0 and turns.is_empty(), "hold the stick across the runout")


func _novice() -> void:
	await _start(BANK)
	Input.action_press(back)
	var stopped := false
	var walked := false
	for tick in 106:
		await _frames(1)
		if is_zero_approx(skier.velocity.x): stopped = true
		if skier.velocity.x * side < 0:
			walked = true
			break
	_expect(stopped and walked and turns.is_empty() and skier.edge_speed == 0, "sustained snow push stops, then steps uphill")
	await _start(BANK)
	Input.action_press(back)
	await _frames(45)
	var skid := skier.velocity.x * side
	_expect(skid > 0 and skid < 140 and skier.edge_speed == 0, "a counterpress only scrubs speed")
	for tap in 5:
		Input.action_release(back)
		await _frames(2)
		Input.action_press(back, 0.22 if tap % 2 else 1.0)
		await _frames(7)
	_expect(skier.velocity.x * side > 0 and turns.is_empty(), "taps cannot reset a run-in")
	Input.action_press("brake")
	await _frames(3)
	Input.action_release("brake")
	await _frames(12)
	_expect(skier.velocity.x * side > 0 and skier.velocity.x * side < skid, "a light brake does not reset the skid")
	Input.action_press("brake")
	await _frames(12)
	_expect(is_zero_approx(skier.velocity.x), "the ordinary brake catches the slope")
	Input.action_release("brake")
	await _frames(8)
	_expect(skier.velocity.x * side < 0 and turns.is_empty(), "stride after braking, not a linked turn")
	for x: float in [BANK, FLAT]:
		await _start(x, true)
		Input.action_press(back)
		Input.action_press("brake")
		await _frames(176)
		_expect(skier.velocity.x * side > 0 and skier.velocity.x * side < 140 and not skier._brake_held,
				"the untrained skier cannot stop or turn on ice")
		_expect(skier.edge_speed == 0 and turns.is_empty(), "a skid cannot bank an edge")
	await _start(FLAT, true, 25)
	await _frames(90)
	_expect(is_zero_approx(skier.velocity.x), "natural ice stop")
	Input.action_press(back)
	await _frames(3)
	_expect(skier.velocity.x * side < 0, "ice permits a fresh start")


func _ice_coast() -> void:
	await _start(FLAT, true)
	await _frames(35)
	var coast := skier.velocity.x * side
	await _start(FLAT, true)
	_stick(side * 0.155)
	var axis := Input.get_axis("move_left", "move_right") * side
	_expect(axis > 0 and axis < 0.01, "forward tilt just outside the dead zone")
	await _frames(35)
	_stick(0)
	_expect(skier.velocity.x * side >= coast - 0.1, "a light forward tilt cannot brake on ice")
	await _start(BANK, true, -SPEED)
	_stick(-side * 0.155)
	var expected := SPEED
	for tick in 35:
		expected -= skier.gravity * absf(skier.get_floor_normal().x) / Engine.physics_ticks_per_second
		await _frames(1)
	_stick(0)
	_expect(-skier.velocity.x * side >= expected - 0.1, "an uphill tilt cannot add braking to gravity")
	for speed: float in [0.5, 12, 16, 25]:
		await _start(FLAT, true, speed)
		Input.action_press(back)
		await _frames(100)
		_expect(skier.velocity.x == 0.0, "coast to rest without linking a turn from " + str(speed))
	Input.action_release(back)
	await _frames(1)
	_stick(-side * 0.155)
	await _frames(3)
	_expect(skier.velocity.x * side < 0 and absf(skier.velocity.x) < 6, "a small fresh step after coasting")
	_stick(0)
	await _start(BANK, true, 12)
	Input.action_press(back)
	await _frames(6)
	_expect(skier.velocity.x * side > 12, "downhill pull remains below skid speed")
	await _start(BANK, true, 0)
	Input.action_press(back)
	await _frames(3)
	_expect(skier.velocity.x * side < 0, "push off uphill from rest")
	await _start(BANK, true, -45)
	Input.action_press(forward)
	await _frames(6)
	_expect(skier.velocity.x * side > -45 and skier.velocity.x * side < 0, "gravity slows uphill ice travel")
	await _frames(18)
	_expect(skier.velocity.x * side > 0 and turns.is_empty(), "roll back downhill without a turn")

	# A novice can slide into a flat hollow from below run-in speed
	# with the uphill direction already held. Only step after a full stop.
	await _start(1900, true, 84)
	Input.action_press(back)
	var stopped := false
	for tick in 470:
		await _frames(1)
		if is_zero_approx(skier.velocity.x):
			stopped = true
		if skier.velocity.x * side < 0.0:
			break
	_expect(stopped and skier.velocity.x * side < 0.0 and turns.is_empty() and skier.edge_speed == 0.0,
			"step out of an ice hollow after coming to rest without a carve")


func _change_surface() -> void:
	await _start(FLAT, false, 580)
	var strip := Patch.place(hill, skier, bed, side * (FLAT + 110), 150, Patch.ICE)
	Input.action_press(back)
	var entered := false
	for tick in 90:
		var previous := skier.velocity.x * side
		await _frames(1)
		if skier._on_ice_surface:
			if not entered:
				_expect(previous - skier.velocity.x * side < 4, "snow to ice on the first tick")
			entered = true
		elif entered:
			_expect(previous - skier.velocity.x * side > 25, "ice to snow on the first tick")
			break
	await _frames(25)
	_expect(entered and skier.velocity.x * side < 0 and turns.is_empty(), "cross both borders without re-keying")
	strip.free()


func _continuous_bank() -> void:
	await _start(BANK)
	var strip := Patch.place(hill, skier, bed, side * (BANK + 205), 100, Patch.ICE)
	Input.action_press(back)
	var entered := false
	for tick in 180:
		await _frames(1)
		if skier._on_ice_surface:
			entered = true
		elif entered:
			break
	_expect(entered and not skier._on_ice_surface and skier.velocity.x * side < 140, "cross the ice mid-skid")
	await _frames(10)
	_expect(skier.velocity.x * side > 0 and turns.is_empty(), "same downhill run after the ice")
	strip.free()
	await _start(BANK, true, 65)
	Input.action_press(back)
	await _frames(2)
	ice.engaged = false
	await _frames(8)
	_expect(skier.velocity.x * side < 0, "slow ice entry cannot lock a fresh snow stride")
	await _start(BANK)
	var pool := Patch.place(hill, skier, bed, side * BANK, 620, Patch.SLUSH)
	Input.action_press(back, 0.005)
	await _frames(1)
	_expect(skier.velocity.x * side < SPEED - 1.0, "a tiny counterpress cannot skim the whole trough")
	pool.free()
	await _start(BANK)
	Input.action_press(back)
	await _frames(40)
	skier.take_damage(1, skier.global_position + Vector2(80 * side, 0), "skid", RiderImpact.GRAZE)
	_expect(skier._hurt_control_timer > 0 and skier.velocity.x * side > 0, "graze without reversing momentum")
	await _frames(12)
	_expect(skier.velocity.x * side > 0 and turns.is_empty(), "a graze cannot unlock a downhill turn")


func _back_cut() -> void:
	await _start(BANK)
	var target := preload("res://scenes/enemies/IceTurret.tscn").instantiate()
	target.position = skier.position - Vector2(52, 10.4) * side
	hill.add_child(target)
	target.set_physics_process(false)
	Input.action_press(back)
	Input.action_press("attack")
	await _frames(7)
	_expect(skier.sprite.flip_h == (side > 0) and skier._strike_facing == -side, "shoulder and blade face uphill")
	_expect(skier.attack_area.position.x * side < 0 and skier._attack_hit_bodies.has(target), "real uphill sword contact")
	_expect(skier.velocity.x * side > 0 and skier._skis.heading == side, "runner tips still point downhill")
	_expect(absf(skier.attack_area.position.dot(skier.get_floor_normal())) < 0.05, "sword follows the bank")
	target.free()
	_release()
	await _frames(36)


# Godot can report both edges in one physics tick. Match the final
# button state on the snow and while buffering the next takeoff.
func _jump_edges() -> void:
	for early in [false, true]:
		for held in [false, true]:
			await _start(FLAT, false, 0.0)
			var floor_y: float = skier.global_position.y
			if early:
				skier.velocity.y = -85.0
				await _frames(6)
				_expect(not skier.is_on_floor(), "input before the skis return")
			Input.action_press("jump")
			Input.action_release("jump")
			if held:
				Input.action_press("jump")
			var rise := 0.0
			for tick in 46:
				await get_tree().physics_frame
				rise = maxf(rise, floor_y - skier.global_position.y)
			Input.action_release("jump")
			_expect(rise > 130.0 if held else rise > 25.0 and rise < 60.0,
					"final jump edge " + str([early, held, rise]))


func _hop() -> void:
	await _start(BANK, true, 580)
	await _tap_jump()
	_expect(skier.is_on_floor() and skier.velocity.x * side > 100, "land carrying forward speed")
	await _frames(108)
	_expect(skier._on_ice_surface and skier.velocity.x * side > 0 and turns.is_empty(), "a short hop does not restore grip")
	await _start(FLAT, false, 580)
	var strip := Patch.place(hill, skier, bed, side * FLAT, 180, Patch.ICE)
	await _tap_jump()
	var landing := skier.velocity.x * side
	await _frames(1)
	_expect(not skier._on_ice_surface and landing - skier.velocity.x * side > 25, "snow landing takes over immediately")
	await _frames(20)
	_expect(skier.velocity.x * side < 0 and turns.is_empty(), "free steering beyond the ice")
	strip.free()


func _tap_jump() -> void:
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	await _frames(15)
	_expect(not skier.is_on_floor(), "takeoff from ice")
	Input.action_press(back)
	for tick in 80:
		await _frames(1)
		if skier.is_on_floor(): break


func _parallel_stop() -> void:
	for residual: float in [0.1, 0.5]:
		await _start(FLAT, true, 414.0 + residual)
		Input.action_press(back)
		Input.action_press("brake")
		await _frames(36)
		_expect(absf(skier.velocity.x * side - residual) < 0.01, "release just short of a full stop")
		Input.action_release("brake")
		await _frames(4)
		_expect(skier.velocity.x == 0.0, "subpixel glide settles without sliding through zero")
	for x: float in [BANK, FLAT]:
		await _start(x, true)
		Input.action_press(back)
		await _frames(170)
		_expect(skier.velocity.x * side > 0 and skier.edge_time == 0, "parallel cannot carve ice")
		Input.action_press("brake")
		await _frames(4)
		Input.action_release("brake")
		await _frames(12)
		_expect(skier.velocity.x * side > 0, "partial braking cannot unlock ice")
		Input.action_press("brake")
		await _frames(10)
		_expect(is_zero_approx(skier.velocity.x), "parallel ice stop before restart")
		Input.action_release("brake")
		await _frames(3)
		_expect(skier.velocity.x * side < 0 and turns.is_empty(), "parallel strides back after release")


func _stick(value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _arc(x: float, frozen: bool, tilt := 1.0, speed := SPEED) -> float:
	await _start(x, frozen, speed)
	var origin := skier.position.x
	var farthest := 0.0
	var prior := speed
	var rolled := false
	if tilt < 1.0:
		_stick(-side * tilt)
		var axis := Input.get_axis("move_left", "move_right") * -side
		_expect(axis > 0.0 and axis < 0.5, "the small tilt reaches the rider through the controller dead zone")
	else:
		Input.action_press(back)
	for tick in 140:
		await _frames(1)
		farthest = maxf(farthest, (skier.position.x - origin) * side)
		rolled = rolled or skier._skis.roll > 0.75
		if skier.velocity.x * side < 0: break
		_expect(turns.is_empty() and skier._skis.heading == side, "no early turn while pushing snow")
		prior = skier.velocity.x * side
	_expect(rolled and prior < 45 and skier.velocity.x * side < 0 and skier._skis.heading == -side,
			"transfer the loaded edge at low speed")
	await _frames(8)
	_expect(skier.edge_speed == 0 and skier._carving_dash_timer == 0, "steering cannot bank a cut or fire a dash")
	_expect(turns == ([frozen] if x == BANK else []), "only one completed downhill reversal: " + str(turns))
	if tilt < 1.0: _stick(0)
	print("TURN ", side, " ", x, " ice=", frozen, " speed=", speed, " tilt=", tilt, " runout=", farthest)
	return farthest


func _dash() -> void:
	for x: float in [BANK, FLAT]:
		await _start(x, true)
		Input.action_press(back)
		Input.action_press("brake")
		await _frames(1)
		_expect(skier.velocity.x == 0 and skier._carving_dash_timer == 0, "stop before a reverse dash")
		await _frames(4)
		Input.action_release("brake")
		await _frames(2)
		_expect(skier.velocity.x * side < 0 and absf(skier.velocity.x) < 60 and turns.is_empty(), "no delayed dash")
		await _start(x, true, 0)
		Input.action_press(forward)
		Input.action_press("brake")
		await _frames(2)
		_expect(skier.velocity.x * side >= 360 and skier._carving_dash_timer > 0, "forward dash remains available")
		Input.action_release(forward)
		if x == BANK:
			Input.action_press(back)
		else:
			Input.action_release("brake")
			await _frames(1)
			Input.action_press("brake")
		await _frames(1)
		_expect(skier.velocity.x == 0 and skier._carving_dash_timer == 0, "opposite edge or fresh neutral brake interrupts a dash")
		_release()
		await _frames(34)
	await _start(FLAT, true, 0.5)
	Input.action_press(back, 0.005)
	Input.action_press("brake")
	await _frames(1)
	_expect(skier.velocity.x == 0 and skier._carving_dash_timer == 0, "a tiny opposing tilt still spends the brake")
	await _start(FLAT, true)
	Input.action_press(back)
	Input.action_press("brake")
	skier.travel_rescue_passage(skier.global_position + Vector2.RIGHT * 100)
	await _frames(2)
	_expect(skier.velocity.x == 0 and skier._carving_dash_timer == 0, "no new dash from a brake held through a passage")
	Input.action_release("brake")
	await _frames(2)
	_expect(skier.velocity.x * side < 0 and absf(skier.velocity.x) < 60, "restart normally after the passage")
	Input.action_press("brake")
	await _frames(1)
	_expect(skier._carving_dash_timer > 0 and skier.velocity.x * side < -350, "a fresh press can dash after the passage")
	_release()
	await _frames(34)
	TrailOptions.values.steady_brake = true
	await _start(BANK, true)
	Input.action_press(forward)
	Input.action_press("brake")
	await _frames(2)
	_expect(skier.velocity.x == 0 and skier._carving_dash_timer == 0, "steady brake suppresses forward dash")
	Input.action_release("brake")
	await _frames(6)
	_expect(skier.velocity.x * side > 0 and skier.velocity.x * side < 100, "restart from the slope without a dash")
	TrailOptions.values.steady_brake = false


func _slow_edge() -> void:
	await _start(FLAT, true, 42)
	Input.action_press(back)
	await _frames(3)
	_expect(skier.velocity.x * side > 0 and skier.velocity.x * side < 42, "slow ice entry still needs edge pressure")
	Input.action_release(back)
	await _frames(1)
	Input.action_press(back)
	await _frames(5)
	_expect(skier.velocity.x * side > 0, "cannot link two short taps into an ice turn")
	await _frames(5)
	_expect(skier.velocity.x * side < 0 and turns.is_empty(), "one sustained press transfers the edge")


func _distant_bank() -> void:
	# A small first step back can round away this far into a chapter.
	hill.position = Vector2(32768, -60000)
	await _start(BANK, false, 420.8)
	Input.action_press(back)
	for tick in 27:
		await _frames(1)
		if not turns.is_empty():
			_expect(skier.get_position_delta().x * side < 0, "wait for real uphill travel, not a velocity sign")
			break
	_expect(skier.velocity.x * side < 0 and turns == [false], "record the first real step back on a remote bank")
	hill.position = Vector2.ZERO


func _interrupt() -> void:
	await _start(BANK)
	Input.action_press(back)
	await _frames(14)
	skier.take_damage(1, skier.position + Vector2(80 * side, 0), "turn", RiderImpact.HEAVY)
	await _frames(36)
	_expect(turns.is_empty(), "knockback cannot complete the turn")
	await _start(BANK)
	Input.action_press(back)
	await _frames(7)
	skier.pull_up_at_home()
	await _frames(32)
	_expect(turns.is_empty() and skier.velocity.x == 0, "automatic braking is not a turn")

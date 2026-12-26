extends "res://tests/SkiTraversalAudit.gd"

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Release := preload("res://scripts/patrol/TowRelease.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Player := preload("res://scenes/player/Player.tscn")
const SPEED := 420.0
const ORIGIN := Vector2(-16000, -32000)
var ski: CharacterBody2D
var hill: Hill
var bed := PackedVector2Array([Vector2(0, 400), Vector2(3400, 400)])


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	hill = Hill.new()
	hill.position = ORIGIN
	add_child(hill)
	hill.set_process(false)
	hill.ground = bed
	hill.add_child(Hill.snowline(PackedVector2Array([bed[0], bed[1], Vector2(3400, 600), Vector2(0, 600)])))
	ski = Player.instantiate()
	hill.add_child(ski)
	hill.rider = ski
	await _compare_snow()
	await _uphill()
	await _wind_lip()
	await _wind_layers()
	await _buffered_jump()
	await _throw_lever()
	await _cross_log()
	var bridge := PackedVector2Array([Vector2(0, 265), Vector2(3400, 265)])
	var high := Patch.place(hill, ski, bridge, 1700, 1480, Patch.ICE)
	await _approach(1)
	Input.action_press("brake")
	await _frames(28)
	_expect(ski.is_on_floor() and is_zero_approx(ski.velocity.x), "upper ice must not steal lower snow grip")
	Input.action_release("brake")
	high.free()
	var ice := Patch.place(hill, ski, bed, 1700, 1480, Patch.ICE)
	for side in [1, -1]:
		await _approach(side)
		await _frames(30)
		var coasting := ski.velocity.x
		await _approach(side)
		Input.action_press("brake")
		await _frames(30)
		_expect(absf(ski.velocity.x - coasting) < 0.1 and absf(coasting) > SPEED * 0.85,
				"the first pair cannot carve bare ice in either direction")
		_expect(ski.edge_speed == 0 and not ski._brake_held, "no planted strike on an untrained skid")
		await _frames(145)
		_expect(is_zero_approx(ski.velocity.x) and (ski.position.x - 1700) * side > 740,
				"holding brake must catch the first snow after the ice")
		Input.action_release("brake")
	for step in [SkillManager.Skill.PARALLEL_SKIING, SkillManager.Skill.CARVING]:
		SkillManager.unlock(step)
		await _approach(1)
		Input.action_press("brake")
		await _frames(55)
		var runout := ski.position.x - 1700
		var instant: bool = step == SkillManager.Skill.CARVING
		_expect(is_zero_approx(ski.velocity.x) and (runout < 1 if instant else runout > 70 and runout < 195),
				"progressive grip then instant bite: " + str(runout))
		print("ICE_STOP ", step, " ", runout)
		Input.action_release("brake")
	ice.free()
	await _second_jump()
	await _frames(4)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("SKI_GRIP_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _compare_snow() -> void:
	for side: int in [-1, 1]:
		var action := "move_left" if side < 0 else "move_right"
		var readings: Array[float] = []
		for kind: int in [-1, Patch.POWDER, Patch.TRACK]:
			var path := Patch.place(hill, ski, bed, 1700, 1450, kind) if kind != -1 else null
			await _approach(side)
			ski.velocity.x = 220.0 * side
			Input.action_press(action)
			await _frames(21)
			readings.append(ski.velocity.x * side)
			Input.action_release(action)
			if path: path.free()
		print("SNOW_POWDER_TRACK ", side, " ", readings)
		_expect(readings[1] < 150 and readings[0] > readings[1] + 150 and readings[2] > readings[0] + 80,
			"holding forward must not defeat either the powder or the rollers")
	_expect(ski.snow_patches.is_empty(), "old patches removed")


func _uphill() -> void:
	var rise := PackedVector2Array([Vector2(4600, 400), Vector2(6400, 40)])
	var ramp := Hill.snowline(PackedVector2Array([rise[0], rise[1], Vector2(6400, 610), Vector2(4600, 610)]))
	hill.add_child(ramp)
	var track := Patch.place(hill, ski, rise, 5220, 1050, Patch.TRACK)
	var plain := 0.0
	for on in [false, true]:
		track.engaged = on
		ski.travel_rescue_passage(ORIGIN + Vector2(5150, 266))
		await _frames(6)
		Input.action_press("move_right")
		await _frames(44)
		Input.action_release("move_right")
		_expect(ski.is_on_floor(), "climbing uphill")
		if on:
			print("CLIMB ", plain, " ", ski.velocity.x)
			_expect(ski.velocity.x > plain + 120, "tracks assist the ascent")
		else:
			plain = ski.velocity.x
	track.free()
	ramp.free()


func _wind_lip() -> void:
	var lip := Wake.fit(hill, ski, bed, 1700, Wake.SPRING, 1.0, false)
	for jump in [false, true]:
		await _approach(1)
		if jump: Input.action_press("jump")
		await _frames(4)
		_expect(lip._caught == jump and ski.is_on_floor() != jump, "takeoff requires a deliberate jump")
		Input.action_release("jump")
		await _frames(56)
	lip.free()


func _wind_layers() -> void:
	# The blue flag shoulder comes within one body height of the low lane.
	var bridge := PackedVector2Array([Vector2(1380, 362), Vector2(2040, 362)])
	var deck := StaticBody2D.new()
	hill.add_child(deck)
	Crossing.install_deck(deck, bridge)
	for edge in [bridge, bed]:
		var lip := Wake.fit(hill, ski, edge, 1700, Wake.SPRING, 1.0, false)
		lip.mark_takeoff()
		for height: float in [400, 362]:
			var start := Vector2(1200, 375) if height == 400 else Vector2(1400, 337)
			ski.travel_rescue_passage(ORIGIN + start)
			await _frames(6)
			Input.action_press("move_right")
			for frame in 120:
				if ski.position.x >= 1650: break
				await get_tree().physics_frame
			_expect(ski.is_on_floor() and absf(ski.position.y + 24 - height) < 1, "wrong wind approach")
			Input.action_press("jump")
			await _frames(3)
			var upper: bool = edge == bridge and height == 362
			_expect(lip._caught == upper and (ski.velocity.y < ski.jump_force) == upper,
					"wrong wind layer: skis=%s bank=%s" % [height, edge[0].y])
			Input.action_release("jump")
			Input.action_release("move_right")
		lip.free()
	deck.free()


func _buffered_jump() -> void:
	var lip := Wake.fit(hill, ski, bed, 1700, Wake.SPRING, 1.0, false)
	ski.travel_rescue_passage(ORIGIN + Vector2(1590, 190))
	Input.action_press("move_right")
	for frame in 80:
		if ski.position.y > 335: break
		await get_tree().physics_frame
	_expect(not ski.is_on_floor() and absf(ski.position.x - lip.position.x) < 100, "tap above the lip")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	await _frames(7)
	_expect(lip._caught and ski.velocity.y < -140 and ski.velocity.y > -340,
			"short buffered wind jump at %s: %s" % [ski.position, ski.velocity])
	Input.action_release("move_right")
	lip.free()


func _second_jump() -> void:
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	var lip := Wake.fit(hill, ski, bed, 1700, Wake.SPRING, 1.0, false)
	ski.travel_rescue_passage(ORIGIN + Vector2(960, 375))
	await _frames(5)
	Input.action_press("move_right")
	for frame in 120:
		if ski.position.x > 1390: break
		await get_tree().physics_frame
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(24)
	_expect(not ski.is_on_floor() and absf(ski.position.x - 1700) < 110, "reached wind in the air")
	Input.action_press("jump")
	await _frames(3)
	_expect(ski._double_jump_used and not lip._caught and ski.velocity.y > ski.jump_force, "double jump caught wind")
	Input.action_release("jump")
	Input.action_release("move_right")
	lip.free()


func _throw_lever() -> void:
	var lever := Release.new()
	lever.rider = ski
	lever.position = Vector2(1700, 400)
	hill.add_child(lever)
	await _approach(1)
	ski.velocity.x = 0
	await _frames(14)
	_expect(not lever.rails.engaged and is_zero_approx(ski.velocity.x), "walking up must not fire the tow")
	Input.action_press("brake")
	_press_interact()
	await _frames(23)
	_expect(lever.rails.engaged and not lever.can_focus() and lever.arm.rotation < -1,
			"interact throws the handle and powers the track once")
	_expect(is_zero_approx(ski.velocity.x), "brake wins over the tow")
	Input.action_release("brake")
	await _frames(6)
	_expect(is_zero_approx(ski.velocity.x), "waiting must not launch rider")
	Input.action_press("move_left")
	await _frames(20)
	Input.action_release("move_left")
	_expect(ski.velocity.x < -345, "a return trip can use the same rollers")
	lever.rails.free()
	lever.free()


func _cross_log() -> void:
	for act in ["jump", "attack", "touch"]:
		await _approach(1)
		var spot := Vector2(1834, 400)
		var log_piece := Timber.plant(hill, Timber.LOG, spot + Vector2.DOWN * 17, 56)
		var entry := {"kind": "log", "pos": spot, "obj": log_piece, "down": false}
		hill.activities.append(entry)
		if act != "touch":
			Input.action_press(act)
		await _frames(25)
		if act != "touch":
			Input.action_release(act)
		print("TIMBER ", act, " ", entry.down, " ", ski.velocity.x)
		_expect(entry.down == (act != "jump") and entry.down != log_piece.visible, "crossing: " + act)
		_expect(ski.velocity.x < 180 if act == "touch" else ski.velocity.x > 285, "trunk speed: " + act)
		hill.activities.clear()
		await _frames(48)
		log_piece.free()


func _approach(side: int) -> void:
	ski.travel_rescue_passage(ORIGIN + Vector2(1700, 376))
	await _frames(6)
	_expect(ski.is_on_floor(), "rider has settled")
	ski.velocity.x = SPEED * side

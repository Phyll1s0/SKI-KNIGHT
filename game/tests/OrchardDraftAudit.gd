extends "res://tests/SkiTraversalAudit.gd"

const Forest := preload("res://scenes/maps/ForestPost.tscn")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Draft := preload("res://scripts/patrol/OrchardDraft.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
var world: Circuit
var rider: CharacterBody2D
var rig: Draft
var room: Dictionary
var changes: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	world = Forest.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	await _frames(6)
	_expect(not SkillManager.can_double_jump() and not SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING), "not basic skis")
	var flags := GameManager.story_flags.duplicate()
	var gold := GameManager.gold
	var xp := GameManager.player_exp
	GameManager.story_flag_changed.connect(_record)
	_survey()
	if not failures.is_empty():
		_finish()
		return
	# Clear the valley both ways, ride off a lip, then miss the sap with
	# an early swing. None of these may turn on the exit tracks.
	await _enter("spout_run", 5250)
	await _leg(7880, [], [])
	Input.action_press("brake")
	await _frames(36)
	Input.action_release("brake")
	_expect(absf(rider.velocity.x) < 10 and rig.to_local(rider.global_position).x < 8300, "no turning room")
	await _leg(5260, [], [])
	await _enter("spout_run", 5250)
	await _leg(8110, [5740], [0])
	await _enter("spout_run", 5250)
	await _leg(8110, [5780, 6530], [0, 1], false, 6380)
	await _enter("spout_run", 5250)
	await _leg(8110, [5780, 6530], [0, 1])
	_expect(changes.is_empty(), "dry crossing rewarded")
	await _enter("spout_run", 8180)
	await _leg(5460, [7870, 7040], [1, 0], true, 6920)
	_expect(changes == [Draft.WAXED], "blade crossing")
	_expect(SaveSystem._read_slot().story_flags.get(Draft.WAXED, false), "wax missing before leaving")
	await _enter("spout_run", 8230)
	await _leg(5460, [7950, 7040], [1, 0], true, 6915, 12)
	await _enter("pink_pitch", 16900)
	await _leg(14400, [16480], [])
	_expect(not GameManager.has_story_flag(Draft.WARM), "cold flue opened roof")
	await _enter("spout_run", 5250)
	_expect(rig._tracks[0].engaged and rig._tracks[1].engaged, "lost glaze on return")
	await _enter("pink_pitch", 14200)
	_expect(not rig._hot, "low pass persisted without the roof")
	await _leg(16720, [], [])
	_expect(rig._hot and not GameManager.has_story_flag(Draft.WARM), "tray state")
	await _leg(14150, [16480], [0], true)
	_expect(changes == [Draft.WAXED, Draft.WARM], "house did not vent")
	_expect(SaveSystem._read_slot().story_flags.get(Draft.WARM, false), "heat missing before leaving")
	await _enter("spout_run", 5250)
	await _leg(8110, [5780, 6530], [0, 1], true)
	await _enter("spout_run", 6550)
	await _leg(8100, [6700], [])
	await _enter("pink_pitch", 14200)
	await _leg(16900, [14550], [0], true)
	await _leg(14300, [], [])
	await _enter("pink_pitch", 16900)
	await _leg(14400, [16480], [], false, 0, 12)
	flags[Draft.WARM] = true
	flags[Draft.WAXED] = true
	_expect(GameManager.story_flags == flags and changes == [Draft.WAXED, Draft.WARM], "unexpected flags " + str(changes))
	_expect(SaveSystem._read_slot().get("story_flags", {}) == flags, "room autosave lost orchard flags")
	_expect(GameManager.gold == gold and GameManager.player_exp == xp, "economy changed")
	_finish()


func _finish() -> void:
	get_tree().current_scene = self
	world.free()
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("ORCHARD_DRAFT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _record(key: String, live: bool) -> void:
	changes.append(key if live else "-" + key)


func _survey() -> void:
	var paper := Survey.new()
	world.survey_routes(paper)
	var widths := {"pink_pitch": 17750, "spout_run": 23850}
	for lane: Dictionary in world.book.routes.values():
		_expect(lane.has("orchard") == widths.has(lane.id), "scope or entry hook " + lane.id)
		if not lane.has("orchard"):
			continue
		_expect(lane.width == widths[lane.id], "room length " + lane.id)
		for bed: PackedVector2Array in lane.orchard:
			for i in range(1, bed.size()):
				var line := [lane.origin + bed[i - 1], lane.origin + bed[i], false]
				_expect(paper.runs[lane.id].has(line), "missing survey " + lane.id)
			for stop in lane.ports + lane.stops:
				_expect(stop.place.x < bed[0].x - 500 or stop.place.x > bed[-1].x + 500,
						"crowded landing " + lane.id)
		for deck in lane.decks:
			var x: float = (deck.surface[0].x + deck.surface[-1].x) * 0.5
			for surface in [lane.ground, deck.surface]:
				var at: Vector2 = lane.origin + Land.foot(surface, x) + Vector2.UP * 25
				_expect(world.book.settle_position(at) == at, "moved berth " + lane.id)
		var half: float = 360.0 / lane.zoom
		for focus: Vector2 in lane.vistas:
			for dx: float in [-385, 0, 385]:
				var ground := Land.foot(lane.ground, focus.x + dx)
				var eye := ground + Vector2.UP * 24
				var center := eye.y - 16 + world._look_uphill(eye, lane.overlooks, half).y
				_expect(center - half <= focus.y - 72 and center + half >= ground.y + 84,
						"unframed " + lane.id)


# Only the approach is staged. Reversals, landings and attacks use player input.
func _enter(id: String, x: float) -> void:
	room = world.book.routes[id]
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, x) + Vector2.UP * 25)
	world._refresh_room_membership()
	await _frames(6)
	rig = world.active.get_node("OrchardDraft")
	_expect(rider.is_on_floor(), "missing approach " + id)


func _leg(finish: int, jumps: Array, expected: Array, wax := false, strike := 0, hold := 41) -> void:
	var way := signf(finish - rig.to_local(rider.global_position).x)
	var key := "move_right" if way > 0 else "move_left"
	var hp: int = rider.hp
	var landed := []
	var step := 0
	var release := -1
	var trace := "%s ->%d" % [room.id, finish]
	var hit := false
	var warmed := false
	var last_wax: float = rider.wax_remaining
	var peak := 0.0
	var was_floor := true
	Input.action_press(key)
	for tick in 1260:
		var foot := rig.to_local(rider.global_position) + Vector2.DOWN * 24
		if (foot.x - finish) * way >= 0:
			break
		if tick == release:
			Input.action_release("jump")
		if rider.is_on_floor():
			if not was_floor:
				trace += " land %s" % foot.round()
			for i in room.orchard.size():
				var bed: PackedVector2Array = room.orchard[i]
				if foot.x >= bed[0].x and foot.x <= bed[-1].x and absf(foot.y - Land.foot(bed, foot.x).y) < 4 and i not in landed:
					landed.append(i)
			if step < jumps.size() and (foot.x - jumps[step]) * way >= 0:
				Input.action_press("jump")
				trace += " hop %s@%d" % [foot.round(), rider.velocity.x]
				release = tick + hold
				step += 1
		if strike > 0 and not hit and (foot.x - strike) * way >= 0:
			Input.action_press("attack")
			hit = true
			trace += " cut %s" % foot.round()
		else:
			Input.action_release("attack")
		if rider.wax_remaining > last_wax and not warmed:
			trace += " wax %s" % foot.round()
			warmed = true
		last_wax = rider.wax_remaining
		peak = maxf(peak, rider.velocity.x * way)
		was_floor = rider.is_on_floor()
		await get_tree().physics_frame
	Input.action_release("jump")
	Input.action_release("attack")
	Input.action_release(key)
	trace += " %s speed %d hp %d" % [landed, rider.velocity.x, rider.hp]
	var end := rig.to_local(rider.global_position) + Vector2.DOWN * 24
	_expect((end.x - finish) * way >= 0 and hp == rider.hp and rider.is_on_floor()
			and absf(end.y - Land.foot(room.ground, end.x).y) < 4, "bad runout " + trace)
	_expect(landed == expected and step == jumps.size() and hit == (strike != 0), "wrong bank " + trace)
	_expect(warmed == wax and (not wax or peak > rider.max_ski_speed + 55), "wrong carry " + trace)

extends "res://tests/RidgeRide.gd"

const Arm := preload("res://scripts/patrol/TimberLatch.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	var clean := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ForestPost")
	for key in Arm.EDGES:
		var heel: Vector2 = Arm.EDGES[key][0][0]
		await _arrive(key, heel.x - 288)
		var boom: Arm = _map.active.get_node("TimberLatch")
		_expect(boom._face.disabled, key + " no invisible floor")
		await _coast(heel.x + 178, true)
		_expect(not boom._fallen and _on(_room.ground), key + " untouched on the low road")
		await _on_snow(_room.ground, heel.x - 208)
		await _cut(boom)
		if key == Arm.CRANE:
			var high: Arm = _map.active.get_node("TurnLatch")
			_expect(high._face.disabled, "no premature top step")
			await _on_snow(boom._rail, boom._rail[-1].x - 172)
			Input.action_press("move_left")
			Input.action_press("jump")
			await _frames(35)
			Input.action_release("jump")
			await _land()
			_expect(_on(high._rail) and high._fallen, "jump left onto the return timber")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ForestPost")
	for key in Arm.EDGES:
		await _arrive(key, Arm.EDGES[key][0][0].x - 208)
		for i in Arm.EDGES[key].size():
			var arm: Arm = _map.active.get_node("TimberLatch" if i == 0 else "TurnLatch")
			_expect(GameManager.has_story_flag(Arm.mark(key, i)) and arm._fallen and not arm._face.disabled,
					key + " restored step " + str(i))
			await _on_snow(arm._rail, arm._rail[0].lerp(arm._rail[-1], 0.5).x)
	await _leave_hill()
	SaveSystem.apply_progress(clean, true)
	GameManager.set_story_flag(Arm.Mill.GEAR)
	await _load_hill("ForestPost")
	for key in Arm.EDGES:
		await _arrive(key, Arm.EDGES[key][0][0].x - 72)
		Input.action_press("brake")
		await _frames(46)
		var boom: Arm = _map.active.get_node("TimberLatch")
		_expect(boom._fallen and _on(_room.ground), key + " gear lowers the timber without a sword")
	await _leave_hill()
	for message in failures: print("TIMBER_LATCH_FAIL ", message)
	if failures.is_empty(): print("TIMBER_LATCH_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _cut(boom: Arm) -> void:
	var paper := Survey.new()
	_map.survey_routes(paper)
	var span := [boom.to_global(boom._rail[0]), boom.to_global(boom._rail[-1]), false]
	_expect(not paper.floor_runs(_room.id).has(span), _room.id + " no early ink")
	var heel := boom._rail[0].x
	var cut := -1
	var jump := -1
	var midair := false
	Input.action_press("move_right")
	for tick in 180:
		await get_tree().physics_frame
		var at := _foot()
		if cut < 0 and at.x >= heel - 110:
			cut = tick
			Input.action_press("attack")
		if cut >= 0 and tick - cut == 4:
			Input.action_release("attack")
		if jump < 0 and at.x >= heel - 41:
			jump = tick
			Input.action_press("jump")
		if jump >= 0 and tick - jump == 35:
			Input.action_release("jump")
		if boom._age > 0 and boom._age < Arm.TRIP:
			midair = boom._face.disabled and not GameManager.has_story_flag(boom._mark)
		if _on(boom._rail):
			break
	_release()
	_expect(midair and boom._fallen and not boom._face.disabled, _room.id + " deploy before contact")
	_expect(paper.floor_runs(_room.id).has(span), _room.id + " map follows the new landing")
	_expect(_on(boom._rail), _room.id + " ski onto the newly fallen step")

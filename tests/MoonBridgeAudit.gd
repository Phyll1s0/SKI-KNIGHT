extends "res://tests/RidgeRide.gd"

const Bridge := preload("res://scripts/patrol/MoonBridge.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const DOCK := "wane_dock"


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	EquipmentManager.ensure_departure_goggles()
	var fresh := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _winch()
	await _ride(1)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive(DOCK, 17128)
	var arch: Bridge = _map.active.get_node("MoonBridge")
	for leaf in arch._leaves:
		_expect(leaf._burning, "both lamps visible after reaching the next checkpoint")
	await _ride(-1, true)
	await _leave_hill()
	SaveSystem.apply_progress(fresh.duplicate(true), true)
	await _reload_while_lowering()
	await _ride(-1)
	await _leave_hill()
	for lens in [false, true]:
		SaveSystem.apply_progress(fresh.duplicate(true), true)
		await _fly(lens)
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("MOON_BRIDGE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _winch() -> void:
	await _arrive(DOCK, 17128)
	var paper := Survey.new()
	_map.survey_routes(paper)
	var snow := paper.floor_runs(DOCK).size()
	Input.action_press("brake")
	_press_interact()
	await _frames(18)
	_expect(not GameManager.has_story_flag(Bridge.JOB), "wait for the polar axis")
	GameManager.set_story_flag("lunar_drive")
	_press_interact()
	_press_interact()
	_expect(GameManager.has_story_flag(Bridge.JOB), "one pull")
	await _frames(26)
	_expect(paper.floor_runs(DOCK).size() == snow, "no invisible floor while lowering")
	await _frames(19)
	_expect(paper.floor_runs(DOCK).size() == snow + 1, "near tip arrives first")
	await _frames(25)
	_expect(paper.floor_runs(DOCK).size() == snow + 2, "east tip arrives last")
	Input.action_release("brake")
	await _coast(18300)
	for mark in Bridge.MARKS:
		_expect(not GameManager.has_story_flag(mark), "the valley stays open below the lamps")
	await _arrive("crossbeam", 6200)
	paper.collect(_map, [])
	_expect(paper.floor_runs(DOCK).size() == snow + 2, "both spans still on the chart from the next room")


func _reload_while_lowering() -> void:
	GameManager.set_story_flag("lunar_drive")
	GameManager.set_story_flag("night_baton")
	await _load_hill("MoonTraverse")
	await _arrive(DOCK, 17106)
	_press_interact()
	await _frames(19)
	var checkpoint := SaveSystem.read_slot(SaveSystem.active_slot)
	await _leave_hill()
	SaveSystem.apply_progress(checkpoint, true)
	await _load_hill("MoonTraverse")
	await _arrive(DOCK, 17106)
	var bridge: Bridge = _map.active.get_node("MoonBridge")
	for shape in bridge._tops:
		_expect(not shape.disabled, "settle both decks before control returns")
	_expect(not _map.active.marks[Bridge.JOB].can_focus(), "winch cannot be spent twice")


func _ride(way: int, repeat := false) -> void:
	await _arrive(DOCK, 17069 if way == 1 else 18215)
	var runs: Array = _room.quay.runs
	_rider.hp = 48
	GameManager.player_hp = 48
	var first := 0 if way > 0 else 1
	await _jump(runs[first], way)
	_expect(GameManager.has_story_flag(Bridge.MARKS[first]) and _rider.hp == 48, "one half is not the pair")
	await _coast(17454 if way > 0 else 17662)
	await _jump(runs[1 - first], way)
	var receipt := SaveSystem.read_slot(SaveSystem.active_slot)
	for mark in Bridge.MARKS:
		_expect(receipt.story_flags.get(mark, false), "retain the real crossing " + mark)
	var amount := 28 if GameManager.has_story_flag("night_baton") else 14
	_expect(_rider.hp == (48 if repeat else 48 + amount), "one home flight only")
	var bridge: Bridge = _map.active.get_node("MoonBridge")
	_expect(not is_instance_valid(bridge._flock) if repeat else bridge._way == way, "birds face the exit")


func _fly(lens: bool) -> void:
	for key in ["lunar_drive", Bridge.JOB, Gifts.LAMP.part]:
		GameManager.set_story_flag(key)
	GameManager.set_story_flag(Gifts.LAMP.service, lens)
	await _load_hill("MoonTraverse")
	await _arrive(DOCK, 18540)
	await _coast(18370)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(9)
	await _land()
	_expect(GameManager.has_story_flag(Bridge.MARKS[1]), "fast approach from the ice")
	await _coast(17658)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(8)
	await _land()
	_expect(_rider.hp == GameManager.player_max_hp, "wind off the raised road catches a long jump")
	_expect(GameManager.has_story_flag(Bridge.MARKS[0]) == lens, "the fitted lamp reaches a high crossing")
	await _leave_hill()

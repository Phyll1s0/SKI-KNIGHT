extends "res://tests/RidgeRide.gd"

const Pass := preload("res://scripts/patrol/PassBook.gd")
const Stock := preload("res://scripts/systems/WorkshopStock.gd")
const Sight := preload("res://scripts/effects/PairedScopes.gd")
const Sun := preload("res://scripts/effects/SkyEngine.gd")
const SHOPS := ["ore_tally", "whistle_free", "molten_gold", "iris_set", "sun_knocker"]
const INPUTS := ["iris_set", "sun_knocker", "water_echo"]
const ORDERS := [[0,1,2], [0,2,1], [1,0,2], [1,2,0], [2,0,1], [2,1,0]]
var _sites := {}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	_index()
	for bench in SHOPS:
		await _tool(bench)
	for order: Array in ORDERS:
		await _solar(order)
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("MoonTraverse")
	_index()
	for pair in [Sight.STARS, Sight.SKY]:
		for start in 2:
			await _observe(pair[start], pair[1 - start])
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("CELESTIAL_WORKS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _index() -> void:
	_sites.clear()
	for room in _map.book.routes.values():
		for item in room.stops:
			_sites[item.flag] = [room.id, item]


func _reach(key: String):
	var pair: Array = _sites[key]
	var job: Dictionary = pair[1]
	_room = _map.book.routes[pair[0]]
	var at := Pass.stop_seat(_room, job).origin
	var bed := Pass.support(_room, job.place)
	await _on_snow(bed, clampf(at.x - 59, bed[0].x + 5, bed[-1].x - 5))
	Input.action_press("brake")
	await _frames(8)
	var mark = _map.active.marks[key]
	if not mark.taken:
		_expect(InteractionFocus.focused == mark, key + " sight line")
	return mark


func _reload(key: String):
	var row := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(row.get("story_flags", {}).get(key, false), "saved during motion " + key)
	var chapter := _map.scene_file_path.get_file().get_basename()
	await _leave_hill()
	SaveSystem.apply_progress(row, true)
	await _load_hill(chapter)
	_index()
	var stop = await _reach(key)
	_expect(stop.taken and not stop.can_focus(), key + " no second award after a return")
	return stop


func _tool(key: String) -> void:
	var site: Dictionary = _sites[key][1]
	var items: Array = site.get("requires", [site.get("needs", "")])
	for part in items:
		GameManager.set_story_flag(part, false)
	var mark = await _reach(key)
	_press_interact()
	await _frames(4)
	_expect(not mark.taken, key + " a bare mount never answers as a completed job")
	for part in items:
		GameManager.set_story_flag(part)
		await _frames(3)
	_press_interact()
	await _frames(12)
	_expect(mark.taken and not mark.can_focus(), key + " lock on the first press")
	if mark.forge:
		_expect(mark.forge._printing and not mark.forge._seated, key + " in hand before impact")
	else:
		_expect(not mark.mechanism._lit and _rider._gesture == "haul", "hammer before contact")
	var saved = await _reload(key)
	if saved.forge:
		_expect(saved.forge._seated and not saved.forge._printing, key + " installed without another strike")
	else:
		_expect(saved.mechanism._lit and saved.mechanism._face.visible, "settled sun gong")


func _solar(order: Array) -> void:
	const KEY := "bronze_eclipse"
	for id in INPUTS + [KEY]:
		GameManager.set_story_flag(id, false)
	var mark = await _reach(KEY)
	var wheel: Sun = mark.mechanism
	for k in order:
		_press_interact()
		await _frames(4)
		_expect(not mark.taken and not wheel._lit and is_zero_approx(wheel._lamp.energy),
				"the sun needs all three parts " + str(order))
		GameManager.set_story_flag(INPUTS[k])
		await _frames(4)
		_expect(wheel._eye.visible == GameManager.has_story_flag("iris_set")
				and wheel._face.visible == GameManager.has_story_flag("sun_knocker")
				and wheel._water == GameManager.has_story_flag("water_echo"), "one distinct change per part")
	_press_interact()
	_press_interact()
	await _frames(10)
	_expect(mark.taken and wheel._running and not wheel._lit, "the work is saved before the sun rises")
	if order[0] == 2:
		mark = await _reload(KEY)
		wheel = mark.mechanism
	else:
		await _frames(80)
	var angle := wheel._turn
	await _frames(14)
	_expect(wheel._lit and wheel._lamp.energy > 0.55 and wheel._turn != angle,
			"the sun reflects in running water " + str(order))


func _observe(first: String, second: String) -> void:
	for key in [first, second]:
		GameManager.set_story_flag(key, false)
		GameManager.set_story_flag(_sites[key][1].needs, false)
	for key in [first, second]:
		var target = await _reach(key)
		_press_interact()
		await _frames(8)
		_expect(not target.taken and not target.reading.visible and not target.glass.visible,
				key + " no light or glass until the filter arrives")
		GameManager.set_story_flag(target.data.needs)
		await _frames(4)
		_expect(target.glass.visible and not target.reading.visible, key + " loose glass in its tray")
		if target.data.needs in ["moon_dust", "gather_brass"]:
			var part := Stock.icon(target.data.needs)
			var box: Sprite2D = target.lens_case
			_expect(box.visible and box.texture == part.atlas and box.region_rect == part.region,
					key + " the case matches the one in the pack")
		_press_interact()
		await _frames(10)
		_expect(target.taken and _rider._gesture == "fit" and not target.reading.visible,
				key + " no ray while the glass is still moving")
		if key == first:
			target = await _reload(key)
		else:
			await _frames(49)
		_expect(not target.lens_case or not target.lens_case.visible, key + " pack away the open case")
		var reading: Sight = target.reading
		_expect(reading.visible and reading.paired == (key == second), key + " correct half of the pair")
		_expect(reading.position.distance_to(target.glass.position) < 0.5, key + " light starts at the lens")
	var peer = await _reach(first)
	_expect(peer.reading.paired, first + " gets its other half on the way back")
	if first in Sight.SKY:
		for key in Sight.WINDOWS:
			GameManager.set_story_flag(key)
		_expect(peer.reading._windows.size() == 3, "three lights remember three village deliveries")

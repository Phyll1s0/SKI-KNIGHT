extends "res://tests/RidgeRide.gd"

const Pass := preload("res://scripts/patrol/PassBook.gd")
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Stock := Pack.Stock
const Ink := preload("res://scripts/ui/SummitUI.gd")

var _visits := 0
var _fits := 0


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	var clean := SaveSystem.capture_progress().duplicate(true)
	for first in [true, false]:
		for zone in ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]:
			SaveSystem.apply_progress(clean.duplicate(true), true)
			await _load_hill(zone)
			await _workshops(zone, first)
			await _leave_hill()
	_expect(_visits == 2 * Stock.PARTS.size() and _fits == 2 * Stock.PLACES.size(), "all workshop trails")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WORKSHOP_STOCK_AUDIT_OK ", _visits, " items, ", _fits, " fittings")
	get_tree().quit(int(not failures.is_empty()))


func _workshops(zone: String, first: bool) -> void:
	var sources := {}
	var stops := {}
	for room in _map.book.routes.values():
		for stop in room.stops:
			if Stock.PARTS.has(stop.flag):
				sources[stop.flag] = [room.id, stop]
			elif Stock.PLACES.has(stop.flag):
				stops[stop.flag] = stop
	for job: String in stops:
		var bench: Dictionary = stops[job]
		var site: Array = Stock.PLACES[job]
		var room: Dictionary = _map.book.routes[site[1]]
		_expect(site[0] == zone and site[2] == room.name, job + " map name")
		var parts := Stock.parts_for(bench)
		for key in bench.get("requires", []):
			if key not in parts:
				GameManager.set_story_flag(key)
		if first:
			await _visit(room.id, bench)
			_press_interact()
			await _frames(6)
			_expect(not _saved(job) and not InteractionFocus._observation.is_empty(), job + " missing part")
			_expect(_pins(room.id).is_empty(), job + " an empty pack is not a pin")
		for part in parts:
			_expect(sources.has(part), part + " missing source")
			if sources.has(part):
				await _take(part, sources[part], job)
			var pins := _pins(room.id)
			_expect(pins.size() == int(first), part + " no pin from the shelf alone or duplicate ingredients")
			_expect((site[2] in Stock.description(part)) == first, part + " address after the visit")
		# Reload after the pickups. Use the actual saved chart, not the book's
		# list of rooms, even when the receiver had been there on the first trip.
		var slot := SaveSystem.read_slot(SaveSystem.active_slot)
		await _leave_hill()
		SaveSystem.apply_progress(slot, true)
		await _load_hill(zone)
		_expect(_pins(room.id).size() == int(first), job + " restore visit")
		await _visit(room.id, bench)
		var target = _map.active.marks[job]
		var pins := _pins(room.id)
		_expect(pins.size() == 1 and pins[0].pos.distance_to(target.global_position) < 0.1,
				job + " one stamp on the real shelf")
		for part in parts:
			_expect(Pack.contents().has(part), part + " travelled in the pack")
		_press_interact()
		_expect(_saved(job) and _pins(room.id).is_empty(), job + " released on the first press")
		var balance := GameManager.gold
		_press_interact()
		await _frames(4)
		_expect(GameManager.gold == balance, job + " no duplicate reward")
		for part in parts:
			_expect(not Pack.contents().has(part) and _saved(part), part + " installed, original find retained")
		_fits += 1


func _visit(key: String, stop: Dictionary) -> void:
	_room = _map.book.routes[key]
	var point := Pass.stop_seat(_room, stop).origin
	await _on_snow(Pass.support(_room, stop.place), point.x - 46.0)
	Input.action_press("brake")
	GameManager.chart_ground(_map.scene_file_path, key, _rider.global_position)
	_map.get_node("HUD/Minimap")._prints.encounter(_map, key)
	await _frames(12)
	_expect(InteractionFocus.focused == _map.active.marks[stop.flag], stop.flag + " focus on the fixture")


func _take(part: String, source: Array, job: String) -> void:
	var item: Dictionary = source[1]
	if item.has("needs"):
		GameManager.set_story_flag(item.needs)
	await _visit(source[0], item)
	var bench = _map.active.marks[part]
	var icon := Stock.icon(part)
	_expect(bench.main.texture == icon.atlas and bench.main.region_rect == icon.region,
			part + " same shape at the source")
	_press_interact()
	await _frames(5)
	_expect(_saved(part) and not _saved(job) and Pack.contents().has(part), part + " collected separately")
	var bag = get_tree().get_first_node_in_group("backpack_ui")
	bag.open_pack()
	if bag.entries.has(part):
		bag.selected = bag.entries.find(part)
		bag._fill()
		_expect(bag.title.text == Stock.PARTS[part][0] and bag.title.get_theme_font("font") == Ink.BRUSH_FACE
				and bag.stamp.texture.region == icon.region and bag.stamp.texture.atlas == icon.atlas,
				part + " caption and drawing in the pack")
	else:
		_expect(false, part + " not present in opened pack")
	bag.closed.emit()
	_visits += 1


func _pins(id: String) -> Array:
	var sheet = _map.get_node("HUD/Minimap")._prints
	return sheet.known(id).filter(func(entry): return entry.has("supplies"))


func _saved(key: String) -> bool:
	return SaveSystem.read_slot(SaveSystem.active_slot).get("story_flags", {}).get(key, false)

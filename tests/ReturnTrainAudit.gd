extends "res://tests/HomecomingAudit.gd"

const Train := preload("res://scripts/patrol/ReturnTrain.gd")
const Links := preload("res://scripts/patrol/PatrolLinks.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")


# A new slot, no grants or repositioning. Earn the fare on the mail run
# but leave the bag behind, with the next door still locked.
func _run() -> void:
	pad = false
	if not await _start_journey() or not await _cross_pass("TestMap") or not await _cross_pass("ForestPost"):
		return
	var journey := preload("res://tests/PatrolRider.gd").new()
	journey.attach(self, true)
	await journey.door("siding")
	await journey.door("red_intake")
	await journey.door("mail_pit")
	await journey.use("purse_mail_pit")
	await journey.door("red_intake")
	if journey.failed or GameManager.gold < Train.FARE or not journey.map.active.gates.bore_round.locked():
		_fail("missing fare or unlocked mail road")
		return
	var wallet := GameManager.gold
	if not await _ride(false):
		return
	if not SaveSystem.load_save() or not await _arrive("ForestPost"):
		_fail("resume at the terminal")
		return
	await _frames(25)
	_expect(GameManager.current_room_id == "fir_line" and rider.is_on_floor() \
			and absf(rider.position.x - 640) < 4 and GameManager.gold == wallet - Train.FARE \
			and not GameManager.has_story_flag("rail_letter") and not GameManager.has_story_flag("take_canvas"),
			"reload on the arrival platform without clearing the assignment")
	print("RETURN_TRAIN_NEW_SLOT_OK")
	await _other_lines()
	_hold([])
	if not failures.is_empty():
		_fail(str(failures))
		return
	print("RETURN_TRAIN_AUDIT_OK")
	get_tree().quit()


# Isolated late-game camps start just outside reach. Use the normal ridge
# loader, focus, input dispatch, passage and autosave for every ticket.
func _other_lines() -> void:
	for region in Links.STOPS:
		var zone: String = Links.STOPS[region].scene
		var scene := Links._file(zone)
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[zone]).new()
		var home: Dictionary = book.routes[book.first]
		var seen := {}
		for lane in book.routes.values():
			if not lane.has("assignment"):
				continue
			seen.get_or_add(lane.assignment, 0)
			if not lane.has("return_train"):
				continue
			seen[lane.assignment] += 1
			_expect(not lane.ports.any(func(p): return p.has("spur")), "free link in station room: " + lane.id)
			for bend in lane.sections:
				if bend.has("signal") or bend.has("leap"):
					_expect(absf(bend.mid - lane.return_train.x) > bend.length * 0.5 + 300, "inside a trial: " + lane.id)
			for site in lane.stops + lane.ports:
				_expect(absf(site.place.x - lane.return_train.x) > 520, "crowded siding: " + lane.id)
			if lane.assignment == "rail_letter":
				continue
			var negative: bool = lane.assignment == "blue_harbour"
			pad = book.chapter % 2 == 0
			GameManager.add_gold(Train.FARE - GameManager.gold)
			GameManager.discover_room(scene, book.first)
			var foot := Book.Land.foot(home.ground, 4500 if negative else 428)
			GameManager.chart_ground(scene, book.first, home.origin + foot + Vector2.UP * 24)
			GameManager.respawn_scene = scene
			GameManager.respawn_position = lane.origin + Book.Land.foot(lane.ground, lane.return_train.x - 205) + Vector2.UP * 26
			SceneManager.go_to(scene, SceneManager.SAVE_RESPAWN_POINT)
			if not await _arrive(zone) or not await _ride(negative):
				return
		_expect(seen.size() == 3 and seen.values().all(func(n): return n == 1), "one stop per assignment: " + zone)


func _ride(negative: bool) -> bool:
	var map := rider.get_parent()
	var wing: Node2D = map.active
	var station := wing.get_node_or_null("ReturnTrain") as Train
	if not station or not wing.has_node("ReturnPlatform/ReturnCoach/Engine"):
		_fail("missing train " + wing.route.id)
		return false
	var home: Dictionary = map.book.routes[map.book.first]
	var target: Vector2 = home.origin + home.return_train
	var from: String = wing.route.id
	var wallet := GameManager.gold
	await _stop_at(roundi(station.position.x))
	_hold([])
	await _frames(20)
	if InteractionFocus.focused != station or rider.is_traversing_depth() or get_tree().paused:
		_fail("no passive approach: " + from)
		return false
	if negative:
		await _tap(KEY_F)
		_expect(InteractionFocus.caption.text.contains("起点站"), "a distant survey is not a visit")
		GameManager.chart_ground(map.scene_file_path, home.id, target + Vector2.UP * 24)
		await _frames(105)
		await _tap(KEY_F)
		GameManager.add_gold(-1)
		await _tap(KEY_F)
		_expect(InteractionFocus.caption.text.contains("还差") and GameManager.gold == wallet - 1 \
				and not rider.is_traversing_depth(), "recheck purse at confirmation")
		GameManager.add_gold(1)
		await _frames(105)
	var flags := GameManager.story_flags.duplicate()
	var camp := GameManager.respawn_position
	await _tap(KEY_F)
	_expect(InteractionFocus.caption.text.contains(home.name) and InteractionFocus.caption.text.contains("6 金") \
			and GameManager.gold == wallet and not rider.is_traversing_depth(), "display fare first: " + from)
	await _tap(KEY_ESCAPE)
	_expect(not get_tree().paused and GameManager.gold == wallet and GameManager.respawn_position == camp \
			and not rider.is_traversing_depth() and not InteractionFocus.caption.text.contains(home.name), "cancel: " + from)
	await _tap(KEY_F)
	var coach: Node2D = wing.get_node("ReturnPlatform/ReturnCoach")
	await _tap(KEY_F)
	if not rider.is_traversing_depth():
		_fail("ticket did not dispatch: " + from)
		return false
	var runs := [0.0, 0.0]
	var previous := [INF, INF]
	for tick in 220:
		if not rider.is_traversing_depth():
			break
		var leg := int(map.active.route.id == home.id)
		var body := coach.get_node("Engine") as Sprite2D
		var sprite: Sprite2D = rider.sprite
		var deck := body.to_global(body.offset + Vector2(855, 328))
		var boots := sprite.to_global(Vector2(0, sprite.get_rect().position.y + 189))
		if rider._passage_shade.modulate.a < 0.12 and boots.distance_to(deck) < 1.0 \
				and sprite.is_visible_in_tree() and sprite.modulate.a > 0.95 and body.is_visible_in_tree() \
				and sprite.get_viewport_rect().has_point(sprite.get_global_transform_with_canvas().origin):
			if is_finite(previous[leg]):
				runs[leg] += previous[leg] - deck.x
			previous[leg] = deck.x
		await _frames(1)
	await _frames(20)
	if map.active.route.id != home.id or not rider.is_on_floor() or rider.is_traversing_depth():
		_fail("missed terminal from " + from)
		return false
	_expect(runs[0] > 75 and runs[1] > 75, "live passenger motion: " + str(runs))
	_expect(rider.position.distance_to(target + Vector2.UP * 24) < 4 and rider.sprite.get_node("TwinSkis").visible \
			and map.active.has_node("ReturnPlatform") and not map.active.has_node("ReturnTrain"), "safe landing: " + from)
	var save := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(GameManager.gold == wallet - Train.FARE and save.gold == GameManager.gold \
			and save.respawn_scene == map.scene_file_path and Vector2(save.respawn_x, save.respawn_y).distance_to(rider.position) < 4,
			"single payment and autosave: " + from)
	_expect(GameManager.story_flags == flags and not GameManager.developer_mode_enabled, "unchanged story: " + from)
	print("TRAIN ", from, " -> ", home.id, " visible=", runs, " gold=", wallet, "->", GameManager.gold)
	return true

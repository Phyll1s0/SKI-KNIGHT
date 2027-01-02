extends "res://tests/RidgeRide.gd"

const Grove := preload("res://scripts/patrol/FoxGrove.gd")
const COURSES := {
	"head_gate":["RimeWorks",13920, 14570, 15606, Vector2(15925,933)],
	"lost_train":["WindAbbey",13362, 14060, 14750, Vector2(15575,650)],
	"vesper_dam":["ChimeFault",9955, 9495, 9655, 9000, Vector2(8375,526)],
	"split_bark":["MoonTraverse",14387, 15030, 15802, 16100, Vector2(16875,526)],
}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	# Shake the branch with the sword. Don't claim a seed on the other
	# side of a tree and don't require another hit after saving.
	await _load_hill("ForestPost")
	for key in Grove.GROVES:
		var plan: Dictionary = Grove.GROVES[key]
		await _arrive(key, plan.stem - 57)
		var tree: Grove = _map.active.get_node("FoxGrove")
		_expect(not tree._fed and not tree._claimed, key + " coming close is not a strike")
		await _swing(1)
		_expect(tree._fed and not tree._claimed, key + " berries reached from the snow")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ForestPost")
	for key in Grove.GROVES:
		await _arrive(key, Grove.GROVES[key].stem)
		var tree: Grove = _map.active.get_node("FoxGrove")
		_expect(tree._fed and tree._pip.visible and not tree._claimed, key + " restored fox")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _load_hill("ForestPost")
	_expect(not _map.book.routes.sled_shop.has("saplings"), "no high route for a fresh save")
	for key in Grove.GROVES:
		await _harvest(key)
		if key == "timber_cut": await _workshop()
	await _leave_hill()
	var complete := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(start, true)
	GameManager.set_story_flag(Grove.harvest("sun_tree"))
	for key in COURSES:
		await _load_hill(COURSES[key][0])
		var path: Dictionary = _map.book.routes[key]
		_expect(path.has("saplings") == (key == "vesper_dam"), key + " only its own seed")
		await _leave_hill()
	SaveSystem.apply_progress(complete, true)
	for key in COURSES:
		await _return_path(key)
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("FOX_GROVE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _harvest(key: String) -> void:
	var p: Dictionary = Grove.GROVES[key]
	var way := -1 if key == "frost_hand" else 1
	var start: int = p.boughs[0][0 if way > 0 else -2]
	await _arrive(key, start - 77 * way)
	var tree: Grove = _map.active.get_node("FoxGrove")
	_expect(not tree._fed and not tree._claimed, key + " no seed in fresh slot")
	await _jump(tree._limbs[0], way)
	_expect(tree._fed, key + " first landing dropped fruit")
	match key:
		"timber_cut":
			await _coast(3600, true)
			await _jump(tree._limbs[1], -1)
			await _coast(3300, true)
			await _jump(tree._limbs[2], 1)
		"frost_hand":
			await _coast(21460, true)
			await _jump(tree._limbs[1], 1)
			await _coast(21770, true)
			await _jump(tree._limbs[2], -1)
		"sun_tree":
			await _coast(9940, true)
			await _jump(tree._limbs[1], 1)
			await _leap(10557, 1)
			_expect(_on(tree._limbs[2]), key + " cross the break")
	if not tree._claimed:
		await _coast(p.pip, true)
	_expect(tree._claimed and GameManager.has_story_flag(Grove.harvest(key)), key + " collect in crown")
	Input.action_press("move_left" if way < 0 else "move_right")
	for i in 280:
		await get_tree().physics_frame
		if _on(_room.ground) or (_foot().x - p.pip) * way > 1150:
			break
	_release()
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			key + " riding out of the canopy does not cost health")


func _workshop() -> void:
	const Guide := preload("res://scripts/systems/AscentGuide.gd")
	var shop: Dictionary = _map.book.routes.sled_shop
	_expect(shop.has("saplings"), "the first seed reaches the neighbouring shop before reloading")
	await _coast(6594, true)
	_expect(InteractionFocus.focused == _map.active.gates.lamp_sled_shop, "the lower door on the run out of the crown")
	_press_interact()
	await _frames(89)
	_expect(_map.active.route.id == "sled_shop", "direct crossing from the tree")
	if _map.active.route.id != "sled_shop": return
	_room = shop
	var kit = _map.active.get_node_or_null("SaplingPass")
	if not kit:
		_expect(false, "missing perch")
		return
	var sign := Guide.ridge(_map, _rider.global_position)
	_expect(sign.get("boarding") == "石桥右端", "the map leads to the bridge with a seed")
	await _left(17842)
	_expect(_on(kit._bridge), "land by the boiler spur")
	var goal := Guide.ridge(_map, _rider.global_position)
	_expect(goal.get("boarding") == "石桥左端", "stay on this bridge to take off")
	await _left(16462)
	_expect(_on(kit._along), "reach the new branch from the bridge")
	await _frames(6)
	_press_interact()
	await _frames(41)
	var talk = _map.get_node("HUD").dialogue
	_expect(talk.visible and "滑木" in talk.line.text, "speak to the fox again at the shop")
	_press_interact()
	await _frames(46)
	_press_interact()
	await _frames(14)
	await _coast(15264, true)
	_expect(InteractionFocus.focused == _map.active.marks.post_sled_runner, "ride onto the bench")
	for down in [true, false]:
		var press := InputEventKey.new()
		press.keycode = KEY_F
		press.physical_keycode = KEY_F
		press.pressed = down
		Input.parse_input_event(press)
		await _frames(61 if down else 9)
	_expect(GameManager.has_story_flag("post_sled_runner") and not GameManager.has_story_flag("post_courier_relief")
			and GameManager.player_hp == GameManager.player_max_hp, "open by hand without fighting below")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ForestPost")
	await _arrive("sled_shop", 18510)
	_expect(_room.has("saplings") and _room.saplings.size() == 1
			and GameManager.has_story_flag("post_sled_runner"), "one saved crossing")


func _left(x: float) -> void:
	await _coast(x)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(16)
	await _land()


func _leap(x: float, way: int, drop := false) -> void:
	Input.action_press("move_right" if way > 0 else "move_left")
	for i in 270:
		await get_tree().physics_frame
		if (_foot().x - x) * way >= 0:
			break
	if drop:
		await _frames(8)
	else:
		Input.action_press("jump")
		await _frames(1)
	await _land()


func _return_path(key: String) -> void:
	var route: Array = COURSES[key]
	await _load_hill(route[0])
	var way := -1 if key == "vesper_dam" else 1
	await _arrive(key, route[1])
	_expect(_room.has("saplings"), key + " seed survived reload")
	if not _room.has("saplings"):
		await _leave_hill()
		return
	var limbs: Array = _room.saplings
	await _jump(limbs[0], way)
	for i in range(1, limbs.size()):
		if (i == 1 and key in ["vesper_dam", "lost_train"]) or (i == 2 and key in ["vesper_dam", "split_bark"]):
			await _coast(route[i + 1], true)
			way = -way
			await _jump(limbs[i], way)
		else:
			await _leap(route[i + 1], way)
			_expect(_on(limbs[i]), key + " step " + str(i))
	await _leap(route[-2], -1 if key == "vesper_dam" else 1, key == "head_gate")
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp
			and _foot().distance_to(route.back()) < 310, key + " meet the old crossing " + str(_foot()))
	for lock in ["rime_inlet", "light_for_help", "sun_seed", "rise_two"]:
		_expect(not GameManager.has_story_flag(lock), key + " no bypass of " + lock)
	await _leave_hill()

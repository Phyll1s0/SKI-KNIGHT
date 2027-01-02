extends "res://tests/RidgeRide.gd"

const Post := preload("res://scripts/patrol/SwallowPost.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Flight := preload("res://scripts/patrol/LanternFlight.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ForestPost")
	await _birds()
	await _lanterns()
	await _tethers(false)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(Post.stamps() == 3 and GameManager.has_story_flag(Flight.LAKE), "the flock and lake survive a reload")
	SaveSystem.apply_progress(start, true)
	await _load_hill("ForestPost")
	await _goggles()
	await _tethers(true)
	await _rabbits()
	await _tie_bell()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("FOREST_LIGHTS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _tie_bell() -> void:
	await _arrive("racer_gate", 9460)
	var hook = _map.active.marks.night_baton
	for part in hook.data.requires:
		GameManager.set_story_flag(part)
	await _frames(6)
	_press_interact()
	await _frames(8)
	_expect(_on(_room.ground) and not GameManager.has_story_flag("night_baton"),
			"the low bank cannot reach through the bell loft")
	var shelf := preload("res://scripts/patrol/PassBook.gd").support(_room, hook.position)
	await _on_snow(shelf, hook.position.x)
	_press_interact()
	await _frames(8)
	_expect(GameManager.has_story_flag("night_baton"), "tie the bell on its own landing")


func _birds() -> void:
	for key in Post.STAGES:
		var x: float = Post.STAGES[key][0]
		await _arrive(key, x - 510)
		var roost: Post
		for node in _map.active.get_children():
			if node is Post and not node._flag.is_empty(): roost = node
		await _coast(x + 1130)
		_expect(roost._flew and GameManager.has_story_flag(roost._departure), key + " one departure")
		var lead := roost._lead
		await _arrive(key, x - 510)
		await _frames(9)
		_expect(roost._lead >= lead, key + " flying forward as the rider turns")
		var remaining := roost._seat.x + 980.0 - roost._lead
		await _frames(maxi(1, ceili(remaining * 60.0 / 414.0) + 5))
		_expect(not roost._birds.visible, key + " no respawn behind the rider")
		_expect(not GameManager.has_story_flag("post_swallow_" + key), key + " low road stays open without signing")
		await _arrive(key, x - 510)
		await _coast(x)
		await _takeoff()
		_expect(_on(_room.roost[0]), key + " take the wake up to the first roof")
		if key == "post_yard":
			await _coast(6990)
			await _takeoff()
		if key == "wind_fir":
			await _coast(18750, true)
			await _jump(_room.roost[1], -1)
		_expect(_on(_room.roost[-1]), key + " reach the last roof")
		if key == "post_yard":
			# Turn immediately on touchdown, at full speed, above the patrol.
			await _coast(7520, true)
		else:
			await _coast(Post.STAGES[key][1], true)
		_expect(GameManager.player_hp == GameManager.player_max_hp, key + " safe turn on the receiving roof")
		_expect(GameManager.has_story_flag("post_swallow_" + key), key + " free the bird")


func _takeoff() -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(3)
	await _land()


func _lanterns() -> void:
	for key in Flight.FLIGHTS:
		var line: Array = Flight.FLIGHTS[key]
		await _arrive(key, line[0][0] - 422)
		var field: Flight = _map.active.get_node("PaperLights")
		for point in line:
			if point[1] >= 90:
				await _coast(point[0] - 157)
				Input.action_press("jump")
			await _coast(point[0] + 50)
		await _land()
		_expect(field._lit == line.size(), key + " light the whole row on starter skis")
		_expect(GameManager.player_hp == GameManager.player_max_hp, key + " no blind drop after a high light")
		if key == "racer_gate":
			var train: Node = _map.active.get_node("MailTrain")
			_expect(not train._riding, "light the last lantern without catching a passing roof")
			await _coast(4860, true)
			Input.action_press("brake")
			await _frames(18)
			Input.action_press("jump")
			await _frames(4)
			await _land()
			_expect(train._last == 0 and train._taken[0], "board at the bench beyond the hollow")
			# Miss the high lamp coming the other way. The runout itself
			# must catch the landing without help from a lit lantern.
			await _arrive("racer_gate", 4684)
			await _coast(4521)
			Input.action_press("jump")
			await _coast(4171)
			await _land()
			_expect(GameManager.player_hp == GameManager.player_max_hp, "clear the hollow in reverse")


func _tethers(lens: bool) -> void:
	for key in ["lantern_mile", "lantern_tarn", "short_rise"]:
		var x: float = _map.book.routes[key].lantern_run.start
		await _arrive(key, x - 565)
		var relay: Node2D = _map.active.get_node("LastLantern")
		await _coast(x + 375)
		_expect(not relay._aboard and not relay._home, key + " stay in the valley")
		if lens:
			await _arrive(key, x - 565)
			await _coast(x - 35)
			await _takeoff()
		else:
			await _arrive(key, x - 76)
			Input.action_press("brake")
			await _frames(20)
			Input.action_press("jump")
			await _frames(3)
			await _land()
		_expect(_on(_room.lantern_run.beds[0]) and relay._aboard, key + " catch the ribbon from below")
		_expect(not relay._home and not GameManager.has_story_flag(relay._stamp), key + " still have to escort the sleigh")
		_expect(GameManager.player_hp == GameManager.player_max_hp, key + " reach the sleigh unharmed")


func _goggles() -> void:
	GameManager.set_story_flag(Gifts.LAMP.part)
	await _arrive("lantern_tarn", 16420)
	var field: Flight = _map.active.get_node("PaperLights")
	_expect(field._lit == 0, "an unfilled lamp cannot reach the high paper")
	GameManager.set_story_flag(Gifts.LAMP.service)
	_expect(Gifts.hint(Gifts.LAMP).contains("天灯"), "show the lantern technique near the actual row")
	for point in Flight.FLIGHTS.lantern_tarn:
		await _arrive("lantern_tarn", point[0])
	_expect(GameManager.has_story_flag(Flight.LAKE), "brake with the lit goggles to reach each light from below")
	_expect(Gifts.hint(Gifts.LAMP).contains("灯鲤"), "the next step changes after the last light")
	await _frames(318)
	_expect(field._bank.is_empty(), "all the distant lamps have flown away")


func _rabbits() -> void:
	for i in 3:
		await _arrive("lantern_tarn", 17730)
		var race = _map.active.get_node("HareRace")
		if i == 1:
			# The family can be reunited earlier in this same room.
			GameManager.set_story_flag(Gifts.HARE_HOME)
		await _coast(18260)
		if i == 2:
			Input.action_press("jump")
		await _coast(19240)
		if i < 2:
			var bank: Patch = _rider._underfoot()
			_expect(bank and bank.kind == (Patch.TRACK if i else Patch.POWDER), "only the doe can pack the low bank")
		_expect(race.visible == (i > 0) and race._won == (i == 2), "two trails over the lake")
		await _coast(20720, true)
		await _frames(65)
		if i > 0:
			_expect(race._step == Vector2i(8, 8), "kit and doe meet again at the end of the bridge")
		await _arrive("night_green", 1020)

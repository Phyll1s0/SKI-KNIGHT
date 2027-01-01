extends "res://tests/RidgeRide.gd"

const Stage := preload("res://scripts/patrol/MoonTheatre.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const START := ["return_glow", "lens_cell"]
const END := ["white_bow", "snow_glass"]


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	for k in 2:
		await _at_screen(k, false)
		await _case(k)
		await _at_screen(k, true)
		var saved := SaveSystem.read_slot(SaveSystem.active_slot)
		await _leave_hill()
		SaveSystem.apply_progress(saved, true)
		await _load_hill("MoonTraverse")
		_expect(GameManager.has_story_flag(Stage.PRINTS[k]), "the shadow left the screen before reload")
		await _meet(k)
		await _arrive("drift_quiet", 5975)
		var pair := _map.active.get_node_or_null("MoonTheatre") as Stage
		if k == 0:
			_expect(not pair, "no pair after the hare alone")
		elif pair:
			_expect(pair._prints.size() == 2, "both shadows wait below the return arch")
			await _takeoff()
			_expect(_foot().distance_to(pair._scope) < 40 and not GameManager.has_story_flag("earthshine"),
					"reach the door without opening it")
		else:
			_expect(false, "missing companions")
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	GameManager.set_story_flag(Gifts.HARE_HOME)
	GameManager.set_story_flag("post_swallow_fir_line")
	await _load_hill("MoonTraverse")
	for k in 2:
		GameManager.set_story_flag(Stage.PIECES[k])
		await _at_screen(k, true, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("MOON_THEATRE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _case(k: int) -> void:
	var key: String = Stage.PIECES[k]
	for job in _room.stops:
		if job.flag != key:
			continue
		var at := Book.stop_seat(_room, job).origin
		await _on_snow(Book.support(_room, job.place), at.x - 47)
		Input.action_press("brake")
		await _frames(8)
		_expect(InteractionFocus.focused == _map.active.marks[key], key + " focus")
		_press_interact()
		await _frames(28)
		_expect(GameManager.has_story_flag(key), key + " comes out of its case")
		return
	_expect(false, "missing " + key)


func _at_screen(k: int, lit: bool, known := false) -> void:
	var center: float = Stage.STOPS[k][0]
	await _arrive(START[k], center - 36)
	var play: Stage = _map.active.get_node("MoonTheatre")
	_expect(play._lit == lit and play._known == known and not play._left, "correct paper and glass")
	if known and k == 0:
		Input.action_press("brake")
	elif k == 0 or known:
		Input.action_press("jump")
	else:
		Input.action_press("attack")
	await _frames(32)
	_release()
	await _land()
	_expect(play._left == lit and GameManager.has_story_flag(Stage.PRINTS[k]) == lit,
			"the paper only responds to its own lens " + START[k])
	_expect(not GameManager.has_story_flag(Stage.SEATS[k]), "the instrument is still empty")
	if lit:
		await _coast(center + 1750, true)
		_expect(play._next >= 3 and GameManager.player_hp == GameManager.player_max_hp,
				"the freed shadow leads the way")


func _takeoff() -> void:
	Input.action_press("brake")
	await _frames(14)
	Input.action_press("jump")
	await _frames(5)
	await _land()
	Input.action_press("brake")
	await _frames(14)


func _meet(k: int) -> void:
	var key: String = Stage.SEATS[k]
	var center := 12925 if k else 8825
	# Approach the beam from both sides of the original stop.
	for dx in [-85, 85]:
		await _arrive(END[k], center + dx)
		_expect(not _map.active.marks[key].can_focus(), key + " stays out of reach below")
		await _takeoff()
		_expect(_rider.is_on_floor() and InteractionFocus.focused == _map.active.marks[key],
				key + " land in reach from " + str(dx))
		_expect(not GameManager.has_story_flag(key), key + " requires a real press")
	for cancel in [true, false]:
		await _arrive(END[k], center)
		var bench = _map.active.marks[key]
		Input.action_press("brake")
		await _frames(20)
		Input.action_press("jump")
		var pressed := false
		for frame in 120:
			await get_tree().physics_frame
			if frame < 7:
				continue
			if _rider.is_on_floor():
				break
			_expect(not bench.taken, key + " cannot install in midair")
			if not pressed and _rider.velocity.y > 0 and bench.position.y - _foot().y <= 25:
				_press_interact()
				pressed = true
				_expect(InteractionFocus._pending == bench, key + " ready during descent")
				if cancel:
					Input.action_release("brake")
		_expect(pressed and _rider.is_on_floor(), key + " approached from above")
		await _frames(54)
		_expect(bench.taken != cancel and not InteractionFocus._pending, key + " deliberate landing only")
	_expect(GameManager.has_story_flag(key) and _map.active.marks[key].reading.visible,
			key + " responds and projects the light")

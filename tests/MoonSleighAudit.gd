extends "res://tests/RidgeRide.gd"

const Ferry := preload("res://scripts/patrol/MoonSleigh.gd")
const Album := Ferry.Album
const ROLL := preload("res://tests/LightRunAudit.gd").ROLL


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	StoryLogManager.ridge_album.restore(ROLL)
	for key in Album.REELS + ["moon_vernier", "lunar_drive", "focus_halo"]:
		GameManager.set_story_flag(key)
	for move in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(move)
	await _load_hill("MoonTraverse")
	await _arrive("wane_dock", Ferry.START)
	SaveSystem.save()
	var old := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(_wind() < 0, "the first crossing is into the wind")
	await _ride(false, false)
	_expect(_windows() == [true, false, true] and _wind() < 0, "release the brake to reach both high stars")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("wane_dock", Ferry.END)
	_expect(_windows() == [true, false, true] and _wind() < 0, "both caught stars remembered")
	await _ride(true, false)
	_expect(_windows() == [true, true, true] and _wind() > 0, "low return changes the wind")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(GameManager.has_story_flag(Album.WIND), "the wind stays turned")
	SaveSystem.apply_progress(old, true)
	await _load_hill("MoonTraverse")
	await _arrive("wane_dock", Ferry.START)
	await _ride(false, true)
	_expect(_wind() > 0, "play the whole high-low-high line at once")
	await _edge(1, 737, -112)
	await _edge(-1, 175, -176)
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("MOON_SLEIGH_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _windows() -> Array:
	return Album.WINDOWS.map(func(key): return GameManager.has_story_flag(key))


func _wind() -> int:
	for activity in _map.active.activities:
		if activity.kind == "gust":
			return int(activity.heading)
	return 0


func _ride(low: bool, both: bool) -> void:
	var sled: Ferry = _map.active.get_node("MoonSleigh")
	var hp := GameManager.player_hp
	var dock := sled._x
	Input.action_press("brake")
	Input.action_press("jump")
	var seen := false
	var kept := true
	for t in 780:
		await get_tree().physics_frame
		if t == 32:
			Input.action_release("jump")
		if sled._occupied:
			seen = true
		elif seen:
			kept = false
		if not seen:
			continue
		var brake := low or (both and absf(_foot().x - Ferry.STARS[1] + 190) < 364)
		if brake:
			Input.action_press("brake")
		else:
			Input.action_release("brake")
		if sled._docked:
			break
	_release()
	_expect(sled._docked and kept and absf(sled._x - dock) > 3800, "stay aboard from bank to bank")
	_expect(GameManager.player_hp == hp, "clear landing on the snow")


func _edge(side: int, speed: int, aim: int) -> void:
	await _arrive("crossbeam", 407)
	var x := Ferry.START if side > 0 else Ferry.END
	await _arrive("wane_dock", x - side * (speed * 0.82 - aim))
	var sled: Ferry = _map.active.get_node("MoonSleigh")
	var hp := GameManager.player_hp
	_rider.velocity.x = side * speed
	Input.action_press("jump")
	await _frames(30)
	Input.action_release("jump")
	await _frames(89)
	_expect(sled._occupied and hp == GameManager.player_hp, "settle on a rounded edge without a hit")
	Input.action_press("move_right" if side > 0 else "move_left")
	Input.action_press("jump")
	await _frames(45)
	_release()
	_expect(not sled._occupied, "a deliberate jump still leaves the sleigh")
	await _frames(94)
	_expect(_rider.is_on_floor() and GameManager.player_hp == hp, "leave for the snow without harm")

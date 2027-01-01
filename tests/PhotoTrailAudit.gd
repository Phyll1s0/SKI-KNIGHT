extends "res://tests/RidgeRide.gd"

const Studio := preload("res://scripts/patrol/FieldCamera.gd")
const Album := Studio.Album
const Plates := preload("res://scripts/systems/GlassPlate.gd")
var _album: Album


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	_album = StoryLogManager.ridge_album
	_bad_stock()
	for move in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(move)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	GameManager.set_story_flag("moon_vernier")
	var old := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _uphill_cut()
	await _leave_hill()
	SaveSystem.apply_progress(old, true)
	await _load_hill("MoonTraverse")
	await _first()
	await _retake()
	await _leave_hill()
	var first := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(first, true)
	_expect(_album.pictures.size() == 1 and _album.pictures.dawn_scope.air, "a single pose after restart")
	for flag in Studio.Clock.FLAGS:
		GameManager.set_story_flag(flag)
	GameManager.set_story_flag(Studio.Dog.FREE)
	await _load_hill("MoonTraverse")
	await _line(1)
	await _friends()
	await _line(3)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(GameManager.has_story_flag(Studio.DEVELOPED), "light on return")
	await _load_hill("MoonTraverse")
	await _line(3, true)
	await _leave_hill()
	for id in Plates.TRAIL:
		_expect(not StoryLogManager.is_read(id), "a souvenir counted as " + id)
	_expect(not StoryLogManager.is_read("home_negatives"), "a ski photograph is not the ending")
	SaveSystem.apply_progress(old, true)
	_expect(_album.pictures.is_empty() and not GameManager.has_story_flag(Studio.DEVELOPED), "empty roll in an older slot")
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("PHOTO_TRAIL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _bad_stock() -> void:
	var spare := Album.new()
	for frame in [null, "2", -1, 2.5, Album.CELLS, INF, NAN, true]:
		spare.restore({"shadow_cup":{"frame":frame}, "dawn_scope":[], "other":{"frame":1}})
		_expect(spare.pictures.is_empty(), "invalid motion cell")
	spare.restore({"brass_ridge":{"frame":5.0, "left":"false", "dawn":1, "air":true}})
	var pose: Dictionary = spare.pictures.brass_ridge
	_expect(pose.air and not pose.left and not pose.dawn and not pose.friend, "no fabricated pose")


# The left approach climbs onto the pedal. The strike slows the
# approach enough that the blade may be sheathed by the click.
func _uphill_cut() -> void:
	var point: float = Studio.PRESSES.dawn_scope
	await _arrive("dawn_scope", point + 390)
	_rider.velocity.x = -185
	Input.action_press("move_left")
	var swung := false
	var seen := {}
	for i in 171:
		await get_tree().physics_frame
		if not swung and _foot().x - point < 185:
			Input.action_press("attack")
			swung = true
		if _rider.attack_area.monitoring:
			seen[_rider.sprite.frame] = true
		if _album.pictures.has("dawn_scope"):
			break
	_release()
	var plate: Dictionary = _album.pictures.get("dawn_scope", {})
	_expect(plate.get("cut", false) and seen.has(plate.frame) and Studio.Blade.blade_tip(plate.frame).x > 90,
			"uphill keeps a real extended blade from this strike")
	_expect(not _album.pictures.has("brass_ridge"), "a different pedal remains clear")


func _first() -> void:
	var point: float = Studio.PRESSES.dawn_scope
	await _arrive("dawn_scope", point + 445)
	SaveSystem.save()
	var before := SaveSystem.read_slot(SaveSystem.active_slot)
	GameManager.take_damage(27)
	GameManager.gold += 288
	GameManager.set_story_flag("do_not_bank")
	await _coast(point - 170, true)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.player_hp == before.player_hp and saved.gold == before.gold
			and not saved.story_flags.get("do_not_bank", false), "passive shutter saved unsheltered progress")
	var photo: Dictionary = saved.story_log.ridge_album.dawn_scope
	_expect(photo.left and not photo.air and not photo.friend, "first run faces down the hill")
	await _on_snow(_room.ground, point)
	Input.action_press("brake")
	await _frames(100)
	_release()
	_expect(JSON.parse_string(JSON.stringify(_album.pictures.dawn_scope)) == photo,
			"looking at the print replaced it with an idle pose")


func _retake() -> void:
	var point: float = Studio.PRESSES.dawn_scope
	GameManager.set_story_flag(Studio.Fox.harvest("timber_cut"))
	await _on_snow(_room.ground, point)
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(19)
	var photo: Dictionary = _album.pictures.dawn_scope
	_expect(photo.air and photo.friend, "jump into a new picture alongside the fox")
	await _land()


func _friends() -> void:
	for id in ["shadow_cup", "brass_ridge"]:
		var point: float = Studio.PRESSES[id]
		await _arrive(id, point - 383)
		if id == "shadow_cup":
			var whale: Studio.Lake = _map.active.get_node("LakeSignal")
			_expect(is_instance_valid(whale._ice), "the two water wheels wake the ice crossing")
		await _coast(point + 165, true)
		var photo: Dictionary = _album.pictures[id]
		_expect(not photo.left and photo.friend, id + " follow the skier in reverse")
		await _on_snow(_room.ground, point)
		await _frames(37)
		await _swing(-1)
		_expect(_album.pictures[id].left and _album.pictures[id].cut, id + " sword shutter")


func _line(count: int, returning := false) -> void:
	await _arrive(Studio.LINE, Studio.BATH - 541)
	var rig: Studio = _map.active.get_node("FieldCamera")
	var hung := 0
	for photo in rig._table._photos:
		_expect(photo.visible and photo._mountain != null, "landscape under every peg")
		if not photo.exposed():
			_expect(photo._rider == null and not _album.pictures.has(photo._place), "no invented exposure")
		else:
			hung += 1
	_expect(hung == count, "only photographed stations on the line")
	if count == 1:
		var missing: String = _map.book.routes.shadow_cup.name
		_expect(missing in rig._caption(0) and _map.book.routes.brass_ridge.name in rig._caption(257),
				"read the closest missing view, never the exposed plate")
		var hints: bool = TrailOptions.values.input_hints
		TrailOptions.values.input_hints = false
		await _on_snow(_room.ground, Studio.BATH)
		Input.action_press("brake")
		await _frames(63)
		_expect(rig._shown.is_empty(), "the quiet bench respects input preferences")
		TrailOptions.values.input_hints = true
		await _frames(65)
		_expect(rig._shown.size() == 1 and missing in rig._shown.keys()[0], "one clue after stopping")
		_release()
		TrailOptions.values.input_hints = hints
		await _on_snow(_room.ground, Studio.BATH - 541)
	else:
		_expect(_map.book.routes.crossbeam.name in rig._caption(0), "the bridge follows a full set")
	GameManager.take_damage(38)
	var hp := GameManager.player_hp
	await _coast(Studio.BATH + 160, true)
	_expect(GameManager.has_story_flag(Studio.DEVELOPED) == (count == 3), "the complete roll warms the bench")
	_expect(GameManager.player_hp == hp + (18 if count == 3 and not returning else 0), "only one warm-up")

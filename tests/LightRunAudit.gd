extends "res://tests/RidgeRide.gd"

const Course := preload("res://scripts/patrol/LightRun.gd")
const Album := Course.Album
const ROLL := {
	"dawn_scope":{"frame":37, "left":true, "friend":true},
	"shadow_cup":{"frame":74, "air":true},
	"brass_ridge":{"frame":11, "cut":true, "dawn":true},
}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	GameManager.set_story_flag("lunar_drive")
	await _load_hill("MoonTraverse")
	await _arrive("crossbeam", 1090)
	_expect(not _map.active.has_node("LightRun"), "an old slot has no exposed film")
	StoryLogManager.ridge_album.restore(ROLL)
	await _arrive("wane_dock", 740)
	_expect(not _map.active.has_node("MoonSleigh"), "wait for the three actions")
	await _arrive("crossbeam", 1090)
	await _lower()
	await _upper()
	await _leave_hill()
	var partial := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(partial, true)
	_expect(GameManager.has_story_flag(Album.REELS[0]) and not Album.lit()
			and GameManager.has_story_flag(Album.REELS[2]), "two warm lenses survive a reload")
	_expect(StoryLogManager.ridge_album.pictures.brass_ridge.cut, "sword pose after Continue")
	await _load_hill("MoonTraverse")
	await _arrive("crossbeam", Course.STANDS[1])
	await _rise()
	_expect(not Album.lit(), "the light itself is not the requested leap")
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(12)
	_expect(Album.lit(), "only the missing leap needed repeating")
	await _land()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(Album.lit(), "three lenses after restart")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("LIGHT_RUN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _lower() -> void:
	await _coast(3560, true)
	for i in 3:
		var x: float = Course.STANDS[i]
		await _on_snow(_room.ground, x)
		await _swing(1)
		await _on_snow(_room.ground, x - 145)
		await _rise()
		_expect(not GameManager.has_story_flag(Album.REELS[i]), "the lower road cannot play a reel")


func _rise() -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(36)
	Input.action_release("jump")
	await _land()
	_expect(_on(_room.light_run), "brake and jump to the arch")


func _upper() -> void:
	await _on_snow(_room.light_run, 1360)
	SaveSystem.save()
	var old := GameManager.gold
	GameManager.gold += 233
	await _coast(3080, true)
	_expect(GameManager.has_story_flag(Album.REELS[0]) and not GameManager.has_story_flag(Album.REELS[1]),
			"skiing cannot match a jump")
	await _on_snow(_room.light_run, Course.STANDS[2])
	Input.action_press("brake")
	await _swing(-1)
	_release()
	_expect(GameManager.has_story_flag(Album.REELS[2]), "strike in reverse")
	var partial := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(partial.gold == old, "the replay never banks a stray pickup")

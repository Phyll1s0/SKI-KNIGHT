extends "res://scripts/systems/InteractionTarget.gd"

# One empty frame, two small chimes and two pairs of big bells. Shooting
# a portrait and reading the glass negative are independent interactions.
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const Glide := preload("res://scripts/patrol/BellGlide.gd")
const Art := preload("res://scripts/effects/SolsticeFrame.gd")
const Pin := preload("res://scripts/patrol/AfterlightArt.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Coffer := preload("res://scripts/patrol/TrailCoffer.gd")
const SITE := 7050.0
const DELAY := 0.53
const BELT := "afterlight_lune"
var _rider: CharacterBody2D
var _film: Album
var _box: Coffer
var _camera := Art.new()
var _span := Glide.new()
var _last := Vector2.INF
var _delay := 0.0
var _lock := 0.0


static func dress(wing) -> void:
	if wing.route.id != "moon_eye":
		return
	var timer := new()
	timer.name = "MoonPortrait"
	timer._rider = wing.rider
	timer._film = StoryLogManager.ridge_album
	timer._box = wing.marks.twin_moon_eye
	timer.process_physics_priority = wing.rider.process_physics_priority + 3
	var spot := Land.foot(wing.ground, SITE)
	timer.position = spot
	wing.add_child(timer)
	timer._span.pair_rung.connect(timer._chord)
	timer._span.mount(wing, spot)


func _init() -> void:
	var label := Label.new()
	label.name = "PromptLabel"
	add_child(label)
	collision_layer = 0
	collision_mask = 0
	z_index = -5


func _ready() -> void:
	var snow: PackedVector2Array = get_parent().ground
	var east := Land.foot(snow, SITE + 251)
	var west := Land.foot(snow, SITE - 251)
	_camera.position.y = maxf(west.y, east.y) - position.y + 7
	_camera.scale = Vector2.ONE * 0.476
	add_child(_camera)
	_camera.develop(_film.portrait)
	_label()


func _label() -> void:
	if Pin.complete(BELT) and not _film.portrait.get("friend", false):
		prompt_label.text = "拍合影"
	else:
		prompt_label.text = "照相" if _film.portrait.is_empty() else "重拍"


func approach_radius() -> float:
	if _lock > 0 or _delay > 0 or not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		return 0
	return 146.0


func can_focus() -> bool:
	var reach := approach_radius()
	return reach > 0 and _rider.is_on_floor() and within_reach(_rider, reach)


func use_focused() -> void:
	if can_focus():
		_delay = DELAY
		SoundManager.play_pipe(4)


func _physics_process(dt: float) -> void:
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	_lock = maxf(0, _lock - dt)
	# Stepping out of shot, a hit or a rescue cancels the pending
	# exposure, preserving the last print even on the same bank.
	if not live or absf(foot.x) > 405 or absf(foot.y) > 385:
		_delay = 0
	if absf(foot.x) > 1480:
		return
	if _delay > 0:
		_delay = maxf(0, _delay - dt)
		if _delay == 0:
			_expose()
	_label()
	_camera.tick(dt, absf(foot.x) < 229, 1.0 - _delay / DELAY if _delay > 0 else 0.0, _span._lit)


func _expose() -> void:
	_film.portrait = Album.pose(_rider, Pin.complete(BELT))
	_camera.develop(_film.portrait, true)
	_lock = 0.65
	SoundManager.play_pipe(4)
	SoundManager.play_clasp()
	_develop()


func _chord(index: int) -> void:
	if GameManager.has_story_flag(Album.CHIMES[index]):
		return
	GameManager.set_story_flag(Album.CHIMES[index])
	_develop()


func _develop() -> void:
	if not _box._unlatched() and not _box._opened and not _film.portrait.is_empty() \
			and GameManager.has_story_flag(Album.CHIMES[0]) and GameManager.has_story_flag(Album.CHIMES[1]):
		_box.answer_from_snow("大大小小大大", SaveSystem.save_ridge_album)
	else:
		SaveSystem.save_ridge_album()

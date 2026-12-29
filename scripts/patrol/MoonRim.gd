extends Node2D

# An optional phrase, never a key. A touch on the road below cannot play
# the next note, even though it has the same x as a landing overhead.
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Song := preload("res://scripts/systems/RimSong.gd")
const LIP := 104.0
const DRIVE := "lunar_drive"

var snow: Array[PackedVector2Array]
var flags: Array[Sprite2D] = []
var skier: CharacterBody2D
var takeoff := -1
var phrase := 0
var _between := 0.0
var _beats: Array[int] = []
var _practice := false


func _ready() -> void:
	var hill = get_parent()
	skier = hill.rider
	snow = hill.route.rim
	_practice = hill.route.has("practice_phrase")
	for i in snow.size() - 1:
		var bank := snow[i]
		var base := Land.foot(bank, bank[-1].x - LIP)
		var flag := Goods.at(self, Goods.PENNANT, base + Vector2.DOWN * 6, 85, -1)
		flags.append(flag)
	_power(DRIVE, _practice or GameManager.has_story_flag(DRIVE))
	skier.landed.connect(_landing)
	if not _practice:
		GameManager.story_flag_changed.connect(_power)


func _power(key: String, live: bool) -> void:
	if key != DRIVE:
		return
	set_physics_process(live)
	takeoff = -1
	phrase = 0
	for mark in flags:
		mark.modulate = Color(1.24, 1.06, 0.95) if live else Color("#677b93")
		mark.rotation = 0.0 if live else 0.24


func _physics_process(delta: float) -> void:
	_between = minf(_between + delta, 10.0)
	if skier._is_dead or skier.is_traversing_depth():
		takeoff = -1
		return
	if not skier.is_on_floor():
		return
	var foot := to_local(skier.global_position) + Vector2.DOWN * 24
	takeoff = -1
	for i in flags.size():
		var lip := snow[i][-1]
		if foot.x > lip.x - 380.0 and foot.x < lip.x + 18.0 and absf(foot.y - Land.foot(snow[i], foot.x).y) < 13:
			takeoff = i
			return


func _landing(_height: float) -> void:
	if takeoff < 0 or not is_physics_processing():
		return
	var i := takeoff
	takeoff = -1
	var foot := to_local(skier.global_position) + Vector2.DOWN * 24
	var bank := snow[i + 1]
	if foot.x < bank[0].x - 14 or foot.x > bank[-1].x + 14 or absf(foot.y - Land.foot(bank, foot.x).y) > 14:
		phrase = 0
		return
	SoundManager.play_pipe_note(Song.NOTES[i])
	phrase = i + 1 if i == 0 or phrase == i else 0
	if phrase == 1:
		_beats.clear()
	elif phrase > 1:
		_beats.append(roundi(_between * 1000))
	_between = 0.0
	if phrase == flags.size():
		if _practice:
			# A two-jump response cannot replace the recorded four intervals.
			skier.warm_runners()
			return
		StoryLogManager.moon_song.restore(_beats)
		SaveSystem.save()
		var echo := create_tween()
		echo.tween_interval(0.48)
		echo.tween_callback(SoundManager.play_home_bell.bind(true))

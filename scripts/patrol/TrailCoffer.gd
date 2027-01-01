extends "res://scripts/systems/InteractionTarget.gd"

const Art := preload("res://scripts/systems/TrailHardware.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Bell := preload("res://scenes/systems/RescueBell.tscn")
const Land := preload("res://scripts/patrol/Relief.gd")
const SPAN := 182.0
const Chime := preload("res://scripts/patrol/ClimbBell.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")

var rider: CharacterBody2D
var data: Dictionary
var _opened := false
var _phrase := ""
var _heard := ""
var _box: Art
var _letter: Art
var _bells := {}
var _studs: Array[Sprite2D] = []
var _seal: Sprite2D
var chorus: Array[Chime] = []
var _next := 0
var _direction := 0
var _window := 0.0


func _init() -> void:
	var label := Label.new()
	label.name = "PromptLabel"
	add_child(label)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	add_to_group("hidden_cache")
	_opened = GameManager.has_story_flag(data.flag)
	_phrase = data.get("tune", "")
	_box = _piece(Art.Part.CACHE, Vector2.DOWN * 4)
	set_physics_process(false)
	if data.has("notes") and not _opened and not _unlatched():
		for x: float in data.notes:
			var note := Chime.new()
			note.practice = true
			note.region = get_parent().book.chapter
			note.position = Vector2(x, Land.foot(get_parent().ground, x - 54).y - 73) - position
			add_child(note)
			chorus.append(note)
		set_physics_process(true)
	if data.has("sentry") and not _opened and not _unlatched():
		_seal = _piece(Art.Part.POSTMARK, Vector2(0, -8), 0.55)
		_seal.self_modulate = Color("#ffc17c")
		rider.back_cut.connect(_prise)
	if not _phrase.is_empty():
		set_physics_process(not _opened and not _unlatched())
		for side: int in [-1, 1]:
			var bell := Bell.instantiate()
			var x := position.x + side * SPAN
			bell.position = Land.foot(get_parent().ground, x) - position + Vector2.DOWN * 3
			bell.scale = Vector2.ONE * (1.28 if side < 0 else 0.81)
			bell.modulate = Color("#ffd799") if side < 0 else Color("#b9e8ff")
			add_child(bell)
			_bells[side] = bell
		_letter = _piece(Art.Part.MAIL, Vector2(1, -38), 0.58)
		for i in _phrase.length():
			var x := 12.0 * (i - (_phrase.length() - 1) / 2.0)
			_studs.append(_piece(Art.Part.COIN, Vector2(x, -21), 0.38))
	_refresh()


func _piece(kind: Art.Part, at: Vector2, factor := 1.0) -> Art:
	var item := Art.new()
	item.part = kind
	item.position = at
	add_child(item)
	item.scale *= factor
	return item


func _unlatched() -> bool:
	if data.has("sentry"):
		return GameManager.has_story_flag(data.sentry) or GameManager.has_story_flag(data.flag + "_freed")
	return _phrase.is_empty() or GameManager.has_story_flag(data.flag + "_tuned")

func _prise(actor: Node2D) -> void:
	if _opened or _unlatched() or get_parent().actors.get(data.sentry) != actor:
		return
	GameManager.set_story_flag(data.flag + "_freed")
	release_lock()
	SaveSystem.save()


func release_lock() -> void:
	if not _seal or not _seal.visible:
		return
	var motion := create_tween()
	motion.tween_property(_seal, "position:y", -42, 0.15).set_trans(Tween.TRANS_QUAD)
	motion.parallel().tween_property(_seal, "rotation", 0.56, 0.24)
	motion.tween_property(_seal, "modulate:a", 0.0, 0.28)
	motion.tween_callback(_seal.hide)
	if rider.global_position.distance_to(global_position) < 850:
		SoundManager.play_home_bell(false)
	_refresh()


func _refresh() -> void:
	_box.display(Art.Part.EMPTY_CACHE if _opened else Art.Part.CACHE)
	if _letter:
		_letter.visible = not _opened and not _unlatched()
	for i in _studs.size():
		_studs[i].visible = not _opened
		_studs[i].modulate = Color.WHITE if _unlatched() or i < _heard.length() else Color("#435363")
	for bell in _bells.values():
		bell.latched = _opened or _unlatched()
	if not _bells.is_empty():
		_light_answer()
	if _unlatched():
		set_physics_process(false)
		for bell in chorus:
			bell.latched = true
			bell.modulate = Color("#e0c795")


# Reflect the next beat in the actual bell. No interaction, progress
# or map discovery is granted from the other side of a shelf.
func _light_answer() -> void:
	var next_side := 0
	if not _opened and not _unlatched() and is_instance_valid(rider) and rider._brake_held \
			and not rider._is_dead and rider.is_on_floor() and not rider.is_traversing_depth() \
			and absf(rider.velocity.x) < 25.0 and Gifts.active(Gifts.LAMP):
		var at: Vector2 = get_parent().to_local(rider.global_position)
		if absf(at.x - position.x) <= SPAN + 95.0 and absf(at.y + 25.0 - Land.foot(get_parent().ground, at.x).y) < 30.0:
			next_side = -1 if _phrase[_heard.length()] == "大" else 1
	for side: int in _bells:
		_bells[side].lit_by_lens = side == next_side


func _physics_process(delta: float) -> void:
	if not _bells.is_empty():
		_light_answer()
	if chorus.is_empty():
		return
	if _window > 0:
		_window = maxf(0, _window - delta)
		if _window == 0:
			_next = 0
			for bell in chorus:
				bell.modulate = Color.WHITE
	if not is_instance_valid(rider) or rider._is_dead or rider.is_traversing_depth():
		return
	var way: int = rider._strike_facing
	if rider.velocity.x * way < 145 or (_next and way != _direction):
		return
	var bell := chorus[_next if way > 0 else -1 - _next]
	var center := bell.bronze.to_global(bell.bronze.get_child(0).position)
	if not Brass.cut_reaches(rider, center):
		return
	_direction = way
	bell.strike(0.68 * way)
	bell.modulate = Color(1.36, 1.19, 0.76)
	SoundManager.play_pipe(_next + 1)
	_next += 1
	_window = 3.25
	if _next == chorus.size():
		GameManager.set_story_flag(data.flag + "_tuned")
		_open()


func _side() -> int:
	return roundi((rider.global_position.x - global_position.x) / SPAN)


# Until the lock releases each bell owns its separate reach.
func approach_radius() -> float:
	return 94.0 if not _opened and _unlatched() else 0.0


func can_focus() -> bool:
	if _opened or not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var reach := approach_radius()
	if reach > 0:
		prompt_label.text = "开箱"
		return within_reach(rider, reach)
	if data.has("sentry"):
		return false
	var side := _side()
	if side != 0 and not _bells.has(side):
		return false
	var at: Vector2 = global_position if side == 0 else _bells[side].global_position
	var gap := rider.global_position - at
	if absf(gap.x) > 90 or absf(gap.y + 25) > 42:
		return false
	prompt_label.text = "读信" if side == 0 else ("大钟" if side < 0 else "小钟")
	return true


func use_focused() -> void:
	if not can_focus():
		return
	var side := 0 if _unlatched() else _side()
	if side != 0:
		rider.reach_for_keepsake(_bells[side].global_position, "fit")
		_ring(side)
		return
	rider.reach_for_keepsake(global_position)
	if not _unlatched():
		get_parent().world.get_node("HUD").show_echo(data.letter, data.label)
		return
	_open()


func _open() -> void:
	if _opened or not _unlatched():
		return
	_opened = true
	GameManager.set_story_flag(data.flag)
	_refresh()
	var part := EquipmentManager.part_for_cache(data.flag)
	if not part.is_empty():
		NotificationManager.show_cache_acquired(data.flag, part)
	elif data.flag in SnowOathManager.SOCKETS:
		NotificationManager.show_item_acquired(SnowOathManager.SOCKETS[data.flag].name, "", "誓位 +1")
	if data.gold > 0:
		GameManager.award_keeper_gold(data.gold, get_parent(), global_position + Vector2.UP * 46)
	SoundManager.play_pickup()
	SaveSystem.save()


func _ring(side: int) -> void:
	_bells[side].strike(side * 0.65)
	SoundManager.play_pipe(0 if side < 0 else 4)
	_heard += "大" if side < 0 else "小"
	# A wrong beat can be the beginning of the next attempt.
	while not _phrase.begins_with(_heard):
		_heard = _heard.substr(1)
	if _heard == _phrase:
		_finish_tune()
	else:
		_refresh()


func answer_from_snow(notes: String) -> void:
	if not _opened and not _unlatched() and not notes.is_empty() and notes == _phrase:
		_finish_tune()


func _finish_tune() -> void:
	GameManager.set_story_flag(data.flag + "_tuned")
	SoundManager.play_narrative_chime()
	SaveSystem.save()
	_refresh()

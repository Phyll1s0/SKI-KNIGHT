extends "res://scripts/systems/InteractionTarget.gd"

const Art := preload("res://scripts/systems/TrailHardware.gd")
const Bell := preload("res://scenes/systems/RescueBell.tscn")
const Land := preload("res://scripts/patrol/Relief.gd")
const SPAN := 182.0

var rider: CharacterBody2D
var data: Dictionary
var _opened := false
var _phrase := ""
var _heard := ""
var _box: Art
var _letter: Art
var _bells := {}
var _studs: Array[Sprite2D] = []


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
	if not _phrase.is_empty():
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
	return _phrase.is_empty() or GameManager.has_story_flag(data.flag + "_tuned")


func _refresh() -> void:
	_box.display(Art.Part.EMPTY_CACHE if _opened else Art.Part.CACHE)
	if _letter:
		_letter.visible = not _opened and not _unlatched()
	for i in _studs.size():
		_studs[i].visible = not _opened
		_studs[i].modulate = Color.WHITE if _unlatched() or i < _heard.length() else Color("#435363")
	for bell in _bells.values():
		bell.latched = _opened or _unlatched()


func _side() -> int:
	return roundi((rider.global_position.x - global_position.x) / SPAN)


func can_focus() -> bool:
	if _opened or not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var side := _side()
	if side != 0 and (_unlatched() or not _bells.has(side)):
		return false
	var at: Vector2 = global_position if side == 0 else _bells[side].global_position
	var gap := rider.global_position - at
	if absf(gap.x) > 90 or absf(gap.y + 25) > 42:
		return false
	prompt_label.text = ("读信" if not _unlatched() else "开箱") if side == 0 else ("大钟" if side < 0 else "小钟")
	return true


func use_focused() -> void:
	if not can_focus():
		return
	var side := _side()
	if side != 0:
		rider.reach_for_keepsake(_bells[side].global_position, "fit")
		_ring(side)
		return
	rider.reach_for_keepsake(global_position)
	if not _unlatched():
		get_parent().world.get_node("HUD").show_echo(data.letter, data.label)
		return
	_opened = true
	GameManager.set_story_flag(data.flag)
	_refresh()
	var part := EquipmentManager.part_for_cache(data.flag)
	if not part.is_empty():
		NotificationManager.show_item_acquired(part, "")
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
		GameManager.set_story_flag(data.flag + "_tuned")
		SoundManager.play_narrative_chime()
		SaveSystem.save()
	_refresh()

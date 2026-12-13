extends "res://scripts/systems/InteractionTarget.gd"

const Timber := preload("res://scripts/patrol/Timber.gd")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")

var rider: CharacterBody2D
var data: Dictionary
var place: String
var main: Sprite2D
var fitting: Sprite2D
var taken := false
var _inspected := false


func _init() -> void:
	var text := Label.new()
	text.name = "PromptLabel"
	add_child(text)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	var kind: String = data.kind
	match kind:
		"medicine":
			main = Timber.plant(self, Timber.MEDICINE, Vector2.DOWN * 4, 114, 0)
		"brake":
			main = Timber.plant(self, Timber.BRAKE, Vector2.DOWN * 3, 97, 0)
		"record", "cache":
			main = _mount(data.get("prop", Gear.Part.MAIL))
		"rack":
			main = Timber.plant(self, Timber.RACK, Vector2.DOWN * 3, 140, 0)
		"sled":
			main = Timber.plant(self, Timber.SLED, Vector2.DOWN * 2, 109, 0)
		_:
			main = _mount(data.prop)
	if data.has("part"):
		var size: Vector2 = Gear.SIZES[data.get("prop", Gear.Part.SHUTTLE)]
		var seat: Vector2 = data.get("seat", Vector2(0, -size.y * 0.57))
		var height: float = data.get("height", minf(37.0, size.y * 0.57))
		fitting = Relics.mount(self, data.part, seat, height)
	taken = GameManager.has_story_flag(data.flag)
	_apply()
	GameManager.story_flag_changed.connect(_changed)
	KeybindManager.prompt_changed.connect(_caption)
	_caption()


func _mount(prop: int) -> Sprite2D:
	var mechanism := Gear.new()
	mechanism.part = prop
	mechanism.position.y = 4
	add_child(mechanism)
	return mechanism


func _changed(flag: String, active: bool) -> void:
	if flag == data.flag:
		taken = active
	if flag == data.flag or flag == data.get("needs", ""):
		_apply()
		_caption()


func _apply() -> void:
	if fitting:
		fitting.modulate = Color.WHITE if _fits() else Color("#8299a3ae")
		if taken:
			fitting.rotation = -0.16 if data.kind == "dial" else 0.0
			fitting.modulate = Color("#efcc8e")
			main.modulate = Color("#fff6dc")
	if taken:
		if data.kind in ["record", "cache"]:
			main.modulate = Color("#6f899b")
		elif data.kind == "brake":
			main.flip_h = true
		elif data.kind == "sled":
			main.hide()
			if fitting:
				fitting.hide()
	if main.has_method("set_lit"):
		main.set_lit(taken)


func _fits() -> bool:
	return not data.has("needs") or GameManager.has_story_flag(data.needs)


func _caption() -> void:
	var verb: String = data.get("verb", "调整")
	if not _fits():
		verb = "察看"
	elif data.kind == "medicine":
		verb = "补给"
	elif data.kind == "record":
		verb = "拾取"
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"), verb]


func can_focus() -> bool:
	if data.kind == "medicine" and GameManager.player_hp >= GameManager.player_max_hp:
		return false
	if taken or not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	return (
		absf(rider.global_position.y - global_position.y + 25.0) < 56
		and absf(rider.global_position.x - global_position.x) < 92
	)


func use_focused() -> void:
	if not can_focus():
		return
	if not _fits():
		if not _inspected:
			NotificationManager.show_item_acquired(data.get("hint", "还缺一件。"), "")
		_inspected = true
		return
	if data.kind == "medicine":
		if GameManager.player_hp >= GameManager.player_max_hp:
			return
		GameManager.heal(44)
		rider.hp = GameManager.player_hp
	rider.reach_for_keepsake(global_position)
	if data.has("story"):
		StoryLogManager.record_entry(data.flag, data.label, data.story, place, data.get("paper", "遗物"), false)
	if data.kind == "sled":
		get_parent().release_sled(position)
	GameManager.set_story_flag(data.flag)
	if data.get("camp", false):
		get_parent().world.make_camp(global_position + Vector2.UP * 30)
	if not data.label.is_empty():
		NotificationManager.show_item_acquired(data.label, "")
	SoundManager.play_narrative_chime()
	SaveSystem.save()

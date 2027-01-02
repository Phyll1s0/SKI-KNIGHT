extends Node2D

# The two mailboxes share a single loose letter. It becomes a paper
# swallow only when the rider lands above the press with the impression.
const Mill := preload("res://scripts/effects/MailMill.gd")
const Bird := preload("res://scripts/effects/PaperSwallow.gd")
const LINKS := {
	"rescue_post_sort": ["fir_line", "post_yard"],
	"white_mail": ["forage", "lantern_mile"],
	"spout_run": ["long_wick", "frost_hand"],
}
const DESTINATIONS := {
	"rescue_post_sort": "苍松口、邮橇分拨场",
	"white_mail": "曲木围场、长灯岭",
	"spout_run": "蜡线吊桥、凝霜弯",
}
const POCKET := Vector2.UP * 87.0
var _rider: CharacterBody2D
var _letter := Vector2.INF
var _boxes: Array[Box] = []
var _key := ""
var _age := 0.0
var _phase := 0.0
var _fold := 0.0
var _leave := 0.0
var _sealed := false
var _sent := false
var _swallow := Bird.new()


class Box extends "res://scripts/systems/InteractionTarget.gd":
	func _init() -> void:
		var hint := Label.new()
		hint.name = "PromptLabel"
		hint.text = "带信上桥"
		add_child(hint)
		collision_layer = 0
		collision_mask = 0


	func approach_radius() -> float:
		return 105.0 if get_parent().waiting() else 0.0


	func can_focus() -> bool:
		var player: CharacterBody2D = get_parent()._rider
		return is_instance_valid(player) and player.is_on_floor() and within_reach(player, approach_radius())


	func use_focused() -> void:
		if can_focus():
			get_parent().take(self)


static func mark(key: String) -> String:
	return "pressed_swallow_" + key


static func flies_to(key: String) -> bool:
	for origin in LINKS:
		if key in LINKS[origin]:
			return GameManager.has_story_flag(mark(origin))
	return false


func place(key: String, rider: CharacterBody2D, left: Vector2, right: Vector2) -> void:
	_rider = rider
	_key = key
	z_index = 2
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for base in [left, right]:
		var box := Box.new()
		box.position = base
		add_child(box)
		_boxes.append(box)
	add_child(_swallow)
	_swallow.hide()


func waiting() -> bool:
	return not _sent and not _letter.is_finite() and is_instance_valid(_rider) and _rider.can_take_trail_action()


func take(box: Box) -> void:
	_letter = box.position + POCKET
	_age = 0
	_rider.reach_for_keepsake(to_global(_letter))
	SoundManager.play_clasp()


func cancel() -> void:
	if _sent or not _letter.is_finite():
		return
	_letter = Vector2.INF
	_sealed = false
	_swallow.hide()
	_fold = 0.0
	queue_redraw()


func print_letter() -> void:
	if _letter.is_finite() and not _sent:
		_sealed = true


func arrive() -> void:
	if not _sealed or _sent:
		return
	_sent = true
	GameManager.set_story_flag(mark(_key))
	SaveSystem.save_trail_mark(mark(_key))
	_rider.warm_runners()
	SoundManager.play_home_bell(true)
	if TrailOptions.values.input_hints:
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud:
			hud.show_echo("纸燕会帮你拉近吊绳。", DESTINATIONS[_key])


func follow(dt: float, foot: Vector2) -> void:
	if _sent and _leave >= 1:
		return
	_phase = fposmod(_phase + dt, TAU * 4)
	queue_redraw()
	if not _letter.is_finite():
		return
	_age += dt
	if _sent:
		_leave = minf(1, _leave + dt * 0.89)
		_swallow.modulate.a = 1.0 - smoothstep(0.5, 1.0, _leave)
		_letter += Vector2(_swallow.scale.x * 423, -79 - 177 * _leave) * dt
		if _leave >= 1:
			queue_free()
			return
	else:
		var grip: Vector2 = _rider.work_grip("gather")
		var side: float = _rider._facing
		var pocket := foot + Vector2(-side * (69 if _sealed else 43), -81 + 6 * sin(_phase * 6))
		if grip.is_finite() and _age < 0.24:
			pocket = to_local(grip)
		_letter = _letter.lerp(pocket, 1.0 - exp(-18.0 * dt))
		_swallow.scale.x = side
	if _sealed:
		_fold = minf(1, _fold + dt * 3.7)
		_swallow.visible = true
		_swallow.pose(_letter, _phase * 14, -0.15 * _swallow.scale.x, _fold)


func _draw() -> void:
	if not _letter.is_finite():
		for box in _boxes:
			var at := box.position + POCKET + Vector2.UP * (7 + 6 * sin(_phase * 4))
			_note(at, 25.0, 1.0)
	elif _fold < 1.0:
		_note(_letter, 29, 1 - _fold)


func _note(at: Vector2, size: float, alpha: float) -> void:
	var half := Vector2(Mill.NOTE.size.aspect(), 1) * size * 0.5
	Mill.Wash.glow(self, at, Vector2(66, 49), Color(Mill.GOLD, alpha * 0.55))
	draw_texture_rect_region(Mill.Art, Rect2(at - half, 2 * half), Mill.NOTE, Color(Color.WHITE, alpha))

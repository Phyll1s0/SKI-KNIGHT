extends CanvasLayer
# Only an earned effect can accompany a pickup. The prose stays in the book.
const Ink := preload("res://scripts/ui/SummitUI.gd")

@onready var panel: TextureRect = $Panel
@onready var icon: TextureRect = $Panel/Icon
@onready var item_name_label: Label = $Panel/VBox/ItemName
@onready var effect_label: Label = $Panel/VBox/Effect

var _elapsed := 0.0
var _duration := 0.0
var _done := Callable()

func _ready() -> void:
	layer = 99
	Ink.heading(item_name_label, 26)
	effect_label.add_theme_font_override("font", Ink.PRINT_FACE)
	effect_label.add_theme_color_override("font_color", Ink.GOLD)
	dismiss()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		panel.hide()


func is_showing() -> bool:
	return is_processing()

func dismiss() -> void:
	set_process(false)
	_done = Callable()
	icon.texture = null
	panel.hide()
	hide()

func show_notification(item_name: String, effect: String, done_callback := Callable(), illustration: Texture2D = null) -> void:
	if is_showing():
		return
	const Book := preload("res://scripts/ui/FieldFolio.gd")
	icon.texture = illustration if illustration else Book.icon(Book.MOUNT)
	Ink.set_title(item_name_label, item_name)
	effect_label.text = effect
	effect_label.visible = not effect.is_empty()
	_elapsed = 0.0
	_duration = 2.7 if effect_label.visible else 1.9
	_done = done_callback
	set_process(true)
	show()


func _process(delta: float) -> void:
	# A pocket chart occupies the same margin but doesn't pause the game.
	if get_tree().has_group("pocket_chart") or get_tree().has_group("local_dialogue") \
			or get_tree().has_group("victory_sequence") or SceneManager.is_world_input_blocked() \
			or NotificationManager.trail_covered():
		panel.hide()
		return
	_elapsed += delta
	if _elapsed >= _duration:
		var complete := _done
		dismiss()
		if complete.is_valid():
			complete.call()
		return
	panel.show()
	panel.modulate.a = smoothstep(0, 0.18, _elapsed) * smoothstep(0, 0.32, _duration - _elapsed)

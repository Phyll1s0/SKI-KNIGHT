extends CanvasLayer
# Only an earned effect can accompany a pickup. The prose stays in the book.
const Ink := preload("res://scripts/ui/SummitUI.gd")

@onready var panel: CenterContainer = $Panel
@onready var item_name_label: Label = $Panel/VBox/ItemName
@onready var effect_label: Label = $Panel/VBox/Effect

var _is_showing: bool = false
var _tween: Tween

func _ready() -> void:
	layer = 99
	Ink.heading(item_name_label, 27)
	effect_label.add_theme_font_override("font", Ink.PRINT_FACE)
	effect_label.add_theme_color_override("font_color", Ink.GOLD)
	panel.modulate.a = 0.0
	hide()

func _notification(what: int) -> void:
	# A paused scene stops the tween. Keep it off the pages of an open book.
	if what == NOTIFICATION_PAUSED and is_node_ready():
		panel.hide()
	elif what == NOTIFICATION_UNPAUSED and is_node_ready():
		panel.show()


func is_showing() -> bool:
	return _is_showing

func dismiss() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
	_is_showing = false
	panel.modulate.a = 0.0
	hide()

func show_notification(item_name: String, effect: String, done_callback: Callable = Callable()) -> void:
	if _is_showing:
		return
	_is_showing = true
	Ink.set_title(item_name_label, item_name)
	effect_label.text = effect
	effect_label.visible = not effect.is_empty()
	panel.offset_bottom = -63
	panel.offset_top = -137 if effect_label.visible else -103
	show()

	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	_tween.tween_interval(2.2 if effect_label.visible else 1.4)
	_tween.tween_property(panel, "modulate:a", 0.0, 0.32)
	_tween.tween_callback(func():
		hide()
		_is_showing = false
		if done_callback.is_valid():
			done_callback.call()
	)

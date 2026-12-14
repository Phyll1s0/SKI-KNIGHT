extends CanvasLayer
# Only the name appears in the world. The book holds the description.
const Ink := preload("res://scripts/ui/SummitUI.gd")

@onready var panel: CenterContainer = $Panel
@onready var item_name_label: Label = $Panel/VBox/ItemName

var _is_showing: bool = false
var _done_callback: Callable = Callable()

func _ready() -> void:
	layer = 99
	Ink.heading(item_name_label, 27)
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

func show_notification(item_name: String, _description: String, done_callback: Callable = Callable()) -> void:
	if _is_showing:
		return
	_is_showing = true
	_done_callback = done_callback
	Ink.set_title(item_name_label, item_name)
	show()

	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	tween.tween_interval(1.4)
	tween.tween_property(panel, "modulate:a", 0.0, 0.32)
	tween.tween_callback(func():
		hide()
		_is_showing = false
		if _done_callback.is_valid():
			_done_callback.call()
	)

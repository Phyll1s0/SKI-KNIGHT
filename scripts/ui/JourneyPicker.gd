extends Control
## The highlighted page is only a preview. Commit the slot when leaving for the slopes.

signal back
signal start_fresh

const Ink := preload("res://scripts/ui/SummitUI.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Intro := preload("res://scripts/ui/NewGameIntro.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")

@onready var leaf: Control = $Leaf
@onready var slots: VBoxContainer = $Leaf/Slots
@onready var restart: Button = $Leaf/Restart
@onready var overwrite: VBoxContainer = $Leaf/Overwrite

var _plate: TextureRect
var _place: Label
var _number: Label
var _header: Label
var _stamps := {}
var _page_default: Button
var _highlight := 1


func _ready() -> void:
	Book.bind(self, leaf)
	_number = Book.label(leaf, "", Rect2(112, 94, 452, 64), 40, Ink.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.menu_caption(_number, 40)
	_plate = Book.image(leaf, null, Rect2(112, 198, 452, 240))
	_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Book.band(leaf, 462, 123, 553)
	_place = Book.label(leaf, "", Rect2(106, 482, 464, 56), 30, Ink.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_header = Book.title(leaf, "选择存档", Rect2(710, 94, 450, 64), 49)
	Book.band(leaf, 175, 746, 1124)
	Ink.menu_caption($Leaf/Overwrite/Question, 38)
	for button in [restart, $Leaf/Overwrite/Keep, $Leaf/Overwrite/Replace]:
		_style(button)
	for n in range(1, SaveSystem.SLOT_COUNT + 1):
		var button := _add_button("Slot%d" % n, "", _choose.bind(n))
		button.focus_neighbor_left = button.get_path_to(restart)
		button.focus_entered.connect(_preview_slot.bind(n))
	_add_button("Back", "返回", _back).custom_minimum_size.y = 86


func _style(button: Button) -> void:
	Ink.style_button(button)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Ink.PRINT_FACE)


func _add_button(id: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.custom_minimum_size.y = 64
	button.add_theme_font_size_override("font_size", 29)
	button.pressed.connect(action)
	slots.add_child(button)
	_style(button)
	return button


func open() -> void:
	show()
	_list(SaveSystem.active_slot)


func _list(n: int) -> void:
	overwrite.hide()
	_header.show()
	slots.show()
	for i in range(1, SaveSystem.SLOT_COUNT + 1):
		_stamps[i] = _stamp(i)
		var label := SaveSystem.slot_label(i)
		var button := slots.get_child(i - 1) as Button
		button.text = "%02d    %s" % [i, "新旅程" if label == "空白" else label]
	_page_default = slots.get_child(n - 1)
	if _page_default.has_focus():
		_preview_slot(n)
	else:
		_page_default.grab_focus()


func _preview_slot(n: int) -> void:
	_highlight = n
	var preview := SaveSystem.slot_preview(n)
	var area: String = preview.area
	var empty: bool = preview.label == "空白"
	var action := "新旅程" if empty else "继续游戏"
	_number.text = "存档 %02d" % n if area.is_empty() else "%02d   %s" % [n, action]
	_place.text = "山脚小屋" if empty else preview.label
	restart.visible = not empty and not overwrite.visible
	restart.focus_neighbor_right = restart.get_path_to(slots.get_child(n - 1))
	_plate.visible = not area.is_empty()
	if not _plate.visible:
		_plate.texture = null
		return
	for i in Journey.ACTS.size():
		if area in Journey.ACTS[i] and not area in Journey.VIEWS:
			area = Journey.SPINE[i]
			break
	_plate.texture = load("res://assets/generated/backgrounds/" + Journey.VIEWS.get(area, "dawn_refuge.png"))


# A sync can add, remove or replace a journey while the book is open.
# Never apply an old selection or overwrite consent to the new file.
func _stamp(n: int) -> String:
	var path := SaveSystem.slot_path(n)
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "empty"


func _unchanged(n: int) -> bool:
	if _stamps[n] == _stamp(n) and not _stamps[n].is_empty():
		return true
	_list(n)
	_place.text = "存档已变化，请重新选择"
	return false


func _choose(n: int) -> void:
	if not slots.is_visible_in_tree() or SceneManager.is_transitioning() or not _unchanged(n):
		return
	if SaveSystem.slot_preview(n).area.is_empty():
		_place.text = "无法读取，已保留原存档"
		return
	if _stamps[n] == "empty":
		_begin(n, false)
		return
	SaveSystem.select_slot(n)
	if SaveSystem.active_slot != n:
		return
	if SaveSystem.load_save(true):
		PlaytestTelemetry.discard_session()
	else:
		_list(n)
		_place.text = "无法读取，已保留原存档"


func _offer_restart() -> void:
	if not restart.is_visible_in_tree() or SceneManager.is_transitioning() or not _unchanged(_highlight):
		return
	slots.hide()
	restart.hide()
	_header.hide()
	$Leaf/Overwrite/Question.text = "替换存档 %02d？" % _highlight
	overwrite.show()
	$Leaf/Overwrite/Keep.grab_focus()


func _cancel_restart() -> void:
	if overwrite.is_visible_in_tree() and not SceneManager.is_transitioning():
		_list(_highlight)


func _confirm_restart() -> void:
	if not overwrite.is_visible_in_tree() or SceneManager.is_transitioning() or not _unchanged(_highlight):
		return
	_begin(_highlight, true)


func _begin(n: int, replace_existing: bool) -> void:
	if SaveSystem.begin_journey(n, Intro.GAME_SCENE_PATH, replace_existing):
		start_fresh.emit()
	else:
		_list(n)
		_place.text = "无法替换，已保留原存档" if replace_existing else "暂时无法开始新旅程"


# Start and Keep both overlap other journeys after the page turns. A small
# pointer movement between clicks can also cause a different row to hover.
func _input(event: InputEvent) -> void:
	if slots.is_visible_in_tree() and event is InputEventMouseButton and event.pressed \
			and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_page_default.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and not SceneManager.is_transitioning() and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if SceneManager.is_transitioning():
		return
	if overwrite.visible:
		_cancel_restart()
	else:
		back.emit()

extends Button

# A loose slip in the index. No journal entries, seal changes or new bindings.
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
enum Step { NEGATIVE, TOOL, FIND, PAIRED }
const WORDS := {
	"plate_post": [
		"信封背面的红印，像暖灰暗仓的。",
		"暖灰暗仓，横梁上还有枚回邮戳。",
		"暖灰暗仓，往右下两层调印泥。",
		"回邮戳盖好了。去村口翻相纸。"],
	"plate_ice": [
		"吊篮上那截红绳，垂进了灯芯井。",
		"灯芯井，跳过水口去解红绳结。",
		"灯芯井，去长冰台转绳盘收吊绳。",
		"红绳结收好了。去村口翻相纸。"],
	"plate_wind": [
		"帆的背面，得去叠帆间看看。",
		"叠帆间，沿弯梁上去拆小风带。",
		"叠帆间，去西头转风轮。",
		"小风带展开了。去村口翻相纸。"],
	"plate_forge": [
		"矮杯底下的字，去封炉配重窖拓。",
		"封炉配重窖，往下两层拓杯底。",
		"封炉配重窖，回最上层落铜模。",
		"杯底拓片干了。去村口翻相纸。"],
	"plate_lune": [
		"失焦镜室，背带一直伸到画外。",
		"失焦镜室，沿右边尖脊取背带扣。",
		"失焦镜室，回左边转镜架。",
		"背带扣松了一格。去村口翻相纸。"],
}
var _caption: Label
var _plate := ""
var unfolded := false


func _ready() -> void:
	name = "PlateRibbon"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	position = Vector2(220, 545)
	size = Vector2(350, 36)
	Book.INK.style_button(self)
	_caption = Book.label(self, "", Rect2(23, 0, 303, 36), 18, Book.INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	pressed.connect(_flip)
	KeybindManager.prompt_changed.connect(_caption_text)
	hide()


static func note(id: String) -> String:
	var i := Plates.TRAIL.find(id)
	if i < 0 or not StoryLogManager.is_read(id):
		return ""
	# The shelf and the five prints share an order. A recovered pair can
	# have just the summary, or both halves without the summary.
	var flag: String = Art.FLAGS[i]
	if Art.complete(flag):
		return WORDS[id][Step.PAIRED]
	if GameManager.has_story_flag(flag + "_set"):
		return WORDS[id][Step.TOOL]
	if GameManager.has_story_flag(flag + "_found"):
		return WORDS[id][Step.FIND]
	return WORDS[id][Step.NEGATIVE]


func offer(id: String) -> void:
	# Changing volume may leave the opposite letter in place.
	_plate = id if id in Plates.TRAIL and StoryLogManager.read_entries.has(id) else ""
	unfolded = false
	visible = not _plate.is_empty()
	_caption_text()


func _flip() -> void:
	unfolded = not unfolded
	_caption_text()


# The journal handles navigation before the slip. When the primary brake
# shares a page key, borrow a free field shortcut for this device only.
func _shortcut() -> String:
	var pad := KeybindManager.input_device() == "gamepad"
	# Swapping both sticks onto the shoulders moves their old buttons to zoom.
	for action in ["brake", "field_kit", "toggle_minimap", "minimap_zoom_in", "minimap_zoom_out"]:
		for binding in InputMap.action_get_events(action):
			if pad != (binding is InputEventJoypadButton or binding is InputEventJoypadMotion):
				continue
			if binding is InputEventJoypadButton and binding.button_index in [
				JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
				break
			if binding is InputEventKey and binding.physical_keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP,
				KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_PAGEUP, KEY_PAGEDOWN]:
				break
			if binding is InputEventMouseButton and binding.button_index == MOUSE_BUTTON_LEFT:
				break
			return action
	return ""


func _unhandled_input(event: InputEvent) -> void:
	# Let the book handle navigation, pins, clicks and its sixth-volume
	# chimes first. The same brake binding can unfold a loose slip here.
	if not is_visible_in_tree() or not event.is_pressed():
		return
	var action := _shortcut()
	if action.is_empty() or not event.is_action_pressed(action):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return
	if KeybindManager.fresh_press(event):
		_flip()
		get_viewport().set_input_as_handled()


func _caption_text() -> void:
	if not visible:
		_caption.text = ""
		return
	var words := note(_plate) if unfolded else "回访夹签"
	if not unfolded and TrailOptions.values.input_hints:
		var action := _shortcut()
		if not action.is_empty():
			words += "    " + KeybindManager.get_prompt_text(action)
	_caption.text = words
	queue_redraw()


func _draw() -> void:
	var ink := Book.INK.GOLD if is_hovered() else Book.TEAL
	var h := size.y * 0.5
	var w := size.x
	draw_colored_polygon(PackedVector2Array([Vector2(0, 2), Vector2(w, 2), Vector2(w - 10, h),
		Vector2(w, size.y - 2), Vector2(0, size.y - 2)]), Color("#6d342e") if unfolded else Color("#28444a"))
	draw_line(Vector2(0, 2), Vector2(0, size.y - 2), ink, 3.0)
	Book.lozenge(self, Vector2(13, h), 4.0, ink)

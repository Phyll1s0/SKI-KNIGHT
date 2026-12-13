extends CanvasLayer

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Console := preload("res://scripts/debug/LabConsole.gd")
const SHORTCUTS := {
	KEY_F1: "cursor",
	KEY_T: "cursor",
	KEY_F2: "gold",
	KEY_G: "gold",
	KEY_F3: "rank",
	KEY_L: "rank",
	KEY_F4: "kit",
	KEY_U: "kit",
	KEY_F5: "undo",
	KEY_Z: "undo",
	KEY_F6: "bounds",
	KEY_F7: "mark",
	KEY_F8: "recall",
	KEY_F10: "again",
	KEY_F11: "immune"
}
var _sequence := ""
var _secret := ""
var _screen: Control
var _mask: Label
var _message: Label
var _badge: Label
var _note: Label
var _clock := 0.0
var _last_status := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not TrailLab.configured():
		set_process_input(false)
		set_process(false)
		return
	set_process(GameManager.developer_mode_enabled)


func _process(dt: float) -> void:
	if not GameManager.developer_mode_enabled:
		if is_instance_valid(_badge):
			_badge.hide()
		if is_instance_valid(_note):
			_note.hide()
		set_process(false)
		return
	if not is_instance_valid(_badge):
		var caption := Control.new()
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_badge = Book.label(caption, "", Rect2(-232, 14, 210, 30), 16, Book.INK.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		_note = Book.label(caption, "", Rect2(-560, 47, 538, 31), 17, Book.INK.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
		for line in [_note, _badge]:
			line.anchor_left = 1
			line.anchor_right = 1
			line.add_theme_color_override("font_outline_color", Color("#0a1523"))
			line.add_theme_constant_override("outline_size", 5)
	var quiet := is_instance_valid(_screen) or get_tree().paused or SceneManager.is_world_input_blocked()
	_badge.visible = not quiet
	_badge.text = "试滑   F9" + ("   ·   免伤" if GameManager.developer_invulnerable else "")
	if GameManager.developer_status_message != _last_status:
		_last_status = GameManager.developer_status_message
		_note.text = _last_status
		_clock = 2.0
	_note.visible = not quiet and _clock > 0
	if not quiet:
		_clock = maxf(0.0, _clock - dt)


func _input(event: InputEvent) -> void:
	if is_instance_valid(_screen) and KeybindManager.panel_back(event):
		_close()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed:
		return
	var code: Key = event.keycode if event.keycode else event.physical_keycode
	if is_instance_valid(_screen):
		if code == KEY_F9 and not event.echo:
			_close()
		elif _screen is Console:
			if code >= KEY_F2 and SHORTCUTS.has(code):
				if not event.echo:
					_run(SHORTCUTS[code])
				get_viewport().set_input_as_handled()
				return
			if _screen.handle_key(event):
				get_viewport().set_input_as_handled()
			return
		elif not event.echo:
			_digit(event, code)
		get_viewport().set_input_as_handled()
		return
	if event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or InteractionFocus._blocked():
		return
	var active := GameManager.developer_mode_enabled
	if not active and event.unicode >= 32:
		_sequence = (_sequence + String.chr(event.unicode).to_lower()).right(5)
	if code == KEY_F9 or _sequence == "cheat":
		_sequence = ""
		if active:
			_open()
		else:
			_lock()
	elif active and SHORTCUTS.has(code):
		_run(SHORTCUTS[code])
	else:
		return
	get_viewport().set_input_as_handled()


func _lock() -> void:
	get_tree().paused = true
	_secret = ""
	_screen = Control.new()
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := Book.image(_screen, Book.NIGHT, Rect2())
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var box := Control.new()
	_screen.add_child(box)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.size = Vector2(412, 352)
	box.position = (_screen.size - box.size) * 0.5
	Book.image(box, Book.emblem(Book.SHUT), Rect2(169, 0, 74, 74))
	Book.title(box, "试滑手册", Rect2(0, 80, 412, 73))
	_mask = Book.label(box, "", Rect2(0, 162, 412, 45), 26, Book.INK.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Book.band(box, 211, 49, 363)
	_message = Book.label(box, "访问码", Rect2(0, 226, 412, 38), 17, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	Book.button(box, "返回", Rect2(56, 279, 130, 50), _close)
	Book.button(box, "解锁", Rect2(226, 279, 130, 50), _submit)


func _digit(event: InputEventKey, code: Key) -> void:
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			_submit()
			return
		KEY_BACKSPACE:
			_secret = _secret.left(maxi(0, _secret.length() - 1))
		_:
			if _secret.length() >= 16:
				return
			if event.unicode >= 48 and event.unicode <= 57:
				_secret += String.chr(event.unicode)
			elif code >= KEY_0 and code <= KEY_9:
				_secret += str(code - KEY_0)
			elif code >= KEY_KP_0 and code <= KEY_KP_9:
				_secret += str(code - KEY_KP_0)
	_mask.text = "•".repeat(_secret.length())


func _submit() -> void:
	var allowed := TrailLab.unlock(_secret)
	_secret = ""
	_mask.text = ""
	if allowed:
		set_process(true)
		_open()
	else:
		var delay := TrailLab.cooldown()
		_message.text = "稍后重试 · %d s" % delay if delay > 0 else "访问码不正确"


func _open() -> void:
	if _screen:
		_screen.queue_free()
	get_tree().paused = true
	var panel := Console.new()
	panel.action.connect(_run)
	_screen = panel
	add_child(panel)


func _close() -> void:
	_secret = ""
	if _screen:
		_screen.hide()
		_screen.queue_free()
		_screen = null
	get_tree().paused = false


func _run(verb: String, arg := "") -> void:
	if not GameManager.developer_mode_enabled:
		return
	match verb:
		"close":
			_close()
		"travel":
			_close()
			TrailLab.jump_to(arg)
		"cursor":
			var p = get_tree().current_scene.get_node("Player")
			TrailLab.blink(p.get_global_mouse_position())
		"mark":
			TrailLab.mark()
		"back", "recall", "again", "undo", "leave":
			_close()
			TrailLab.call(verb)
		_:
			TrailLab.tweak(verb)
	if _screen is Console:
		_screen.refresh_actions()

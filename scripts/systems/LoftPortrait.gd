extends "res://scripts/systems/InteractionTarget.gd"

# The loft keeps the actual pose taken on the mountain. There is no
# extra album slot, quest mark or reward to collect on returning home.
const Frame := preload("res://scripts/effects/SolsticeFrame.gd")
var _rider: CharacterBody2D
var _panel: CanvasLayer
var _owns_pause := false


static func hang(cabin) -> void:
	var picture := StoryLogManager.ridge_album.portrait
	if picture.is_empty():
		return
	var print := new()
	print.name = "LoftPortrait"
	print._rider = cabin.get_node("Player")
	print.position = cabin.get_node("MapLoft").position + Vector2(99, 1)
	print.z_index = -3
	cabin.add_child(print)
	var miniature := Frame.new()
	miniature.develop(picture)
	miniature.scale = Vector2.ONE * 0.151
	miniature.modulate = Color("#ffe6c9")
	print.add_child(miniature)


func _init() -> void:
	var hint := Label.new()
	hint.name = "PromptLabel"
	hint.text = "看照片"
	add_child(hint)
	collision_layer = 0
	collision_mask = 0
	process_mode = Node.PROCESS_MODE_ALWAYS


func can_focus() -> bool:
	if get_tree().paused or not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		return false
	var gap := _rider.global_position - global_position
	return _rider.is_on_floor() and absf(gap.y + 25) < 12 and absf(gap.x) <= 94


func has_open_panel() -> bool:
	return _owns_pause


func use_focused() -> void:
	if _owns_pause:
		_close()
	elif can_focus():
		if not _panel:
			_mount()
		_owns_pause = true
		get_tree().paused = true
		_panel.show()
		SoundManager.play_page()


func _mount() -> void:
	_panel = CanvasLayer.new()
	_panel.layer = 209
	add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color("#0f1423ee")
	_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := Frame.new()
	view.develop(StoryLogManager.ridge_album.portrait)
	shade.add_child(view)
	var fit := func():
		var zoom := minf(shade.size.x / 1450, shade.size.y / 849)
		view.scale = Vector2.ONE * zoom
		view.position = shade.size * 0.5 + Vector2.DOWN * (352 * zoom)
	shade.resized.connect(fit)
	fit.call()
	shade.draw.connect(func():
		var point := Vector2(shade.size.x - 44, 44)
		for side in [-1, 1]:
			var arm := Vector2(11, 11 * side)
			shade.draw_line(point - arm, point + arm, Color("#ead2a9"), 3.0, true))


func _input(event: InputEvent) -> void:
	if not _owns_pause or not KeybindManager.fresh_press(event):
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var close: bool = click or KeybindManager.panel_back(event) or event.is_action_pressed("interact") \
			or event.is_action_pressed("ui_accept")
	get_viewport().set_input_as_handled()
	if close:
		# A gamepad back key can also be bound to a field action.
		if event.is_action_pressed("jump") or event.is_action_pressed("attack") or event.is_action_pressed("skill"):
			await get_tree().physics_frame
			_close.call_deferred()
		else:
			_close()


func _close() -> void:
	if _owns_pause:
		_owns_pause = false
		get_tree().paused = false
		_panel.hide()


func _exit_tree() -> void:
	_close()
	super._exit_tree()

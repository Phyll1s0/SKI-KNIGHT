extends Control

signal back

const INK := preload("res://scripts/ui/SummitUI.gd")
const DAWN := preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")
const Details := preload("res://scripts/ui/GearDetails.gd")
var slots := {}
var selected := EquipmentManager.Slot.SNOWBOARD
var heading := Label.new()
var item := Label.new()
var overview := VBoxContainer.new()
var details := Details.new()
var leave := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := overview
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 12)
	add_child(layout)
	_label(layout, heading, 80)
	INK.heading(heading, 51)
	var strip := _strip(layout)
	for slot: EquipmentManager.Slot in EquipmentManager.KIT_ORDER:
		var button := Button.new()
		button.name = EquipmentManager.refit_id(slot)
		button.custom_minimum_size = Vector2(178, 190)
		button.flat = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var blank := StyleBoxEmpty.new()
		for state in ["normal", "hover", "focus", "pressed"]:
			button.add_theme_stylebox_override(state, blank)
		button.draw.connect(_draw_slot.bind(button, slot, EquipmentManager.gear_icon(slot)))
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_select.bind(slot))
		button.pressed.connect(_activate.bind(slot))
		strip.add_child(button)
		slots[slot] = button
	_label(layout, item, 54)
	INK.heading(item, 39)
	leave.text = "返回"
	leave.custom_minimum_size = Vector2(184, 54)
	leave.add_theme_font_size_override("font_size", 22)
	INK.style_button(leave)
	_strip(layout).add_child(leave)
	leave.pressed.connect(back.emit)
	add_child(details)
	details.closed.connect(_return_to_slots)

func _label(layout: Control, label: Label, height: int) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = height
	label.add_theme_font_size_override("font_size", 21)
	layout.add_child(label)

func _strip(layout: Control) -> HBoxContainer:
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 20)
	layout.add_child(strip)
	return strip

func open() -> void:
	details.hide()
	overview.show()
	INK.set_title(heading, "雪具")
	var worn := EquipmentManager.worn_slots()
	for slot in slots:
		slots[slot].visible = slot in worn
	if selected not in worn:
		selected = worn[0]
	show()
	slots[selected].grab_focus()
	_select(selected)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)

func _activate(slot: EquipmentManager.Slot) -> void:
	if EquipmentManager.refit_equipped(slot):
		overview.hide()
		details.open(slot)

func _return_to_slots(slot: EquipmentManager.Slot) -> void:
	overview.show()
	slots[slot].grab_focus()
	_select(slot)

func _select(slot: EquipmentManager.Slot) -> void:
	selected = slot
	for button: Button in slots.values():
		button.queue_redraw()
		button.focus_neighbor_bottom = button.get_path_to(leave)
	INK.set_title(item, EquipmentManager.gear_name(slot))
	leave.focus_neighbor_top = leave.get_path_to(slots[slot])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#06101b"))
	draw_texture_rect(DAWN, Rect2(Vector2.ZERO, size), false, Color(0.6, 0.79, 1, 0.13))

func _draw_slot(button: Button, slot: EquipmentManager.Slot, icon: Texture2D) -> void:
	var active := selected == slot
	var center := button.size * 0.5
	var tint := INK.GOLD if active else Color("#628296")
	for side in [-1, 1]:
		var a := PI if side < 0 else 0.0
		button.draw_arc(center, 77, a - 1.1, a + 1.1, 48, tint, 2 if active else 1, true)
		if active:
			button.draw_circle(center + Vector2(77 * side, 0), 4, tint)
	var span := Vector2.ONE * (132 if active else 111)
	button.draw_texture_rect(icon, Rect2(center - span * 0.5, span), false)

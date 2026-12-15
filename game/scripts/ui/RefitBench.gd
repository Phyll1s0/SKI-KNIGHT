extends Control

signal back

const INK := preload("res://scripts/ui/SummitUI.gd")
const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
const DAWN := preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")
const Details := preload("res://scripts/ui/GearDetails.gd")
var slots := {}
var selected := EquipmentManager.Slot.SNOWBOARD
var workshop := false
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
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		var button := Button.new()
		button.name = EquipmentManager.REFITS[slot].id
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

func open(at_rest: bool) -> void:
	details.hide()
	overview.show()
	workshop = at_rest
	INK.set_title(heading, "改良" if workshop else "雪具")
	show()
	if workshop:
		for slot: EquipmentManager.Slot in slots:
			if EquipmentManager.can_refit(slot):
				selected = slot
				break
	slots[selected].grab_focus()
	_select(selected)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)

func _activate(slot: EquipmentManager.Slot) -> void:
	overview.hide()
	details.open(slot, workshop)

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
	var center := button.size * 0.5 - Vector2(0, 12)
	var tint := INK.GOLD if active else Color("#628296")
	for side in [-1, 1]:
		var a := PI if side < 0 else 0.0
		button.draw_arc(center, 77, a - 1.1, a + 1.1, 48, tint, 2 if active else 1, true)
		if active:
			button.draw_circle(center + Vector2(77 * side, 0), 4, tint)
	var span := Vector2.ONE * (132 if active else 111)
	var color := Color.WHITE if EquipmentManager.refit_equipped(slot) else Color(0.49, 0.62, 0.75, 0.7)
	button.draw_texture_rect(icon, Rect2(center - span * 0.5, span), false, color)
	if Reward.has_part(slot):
		var part := Reward.emblem(slot)
		var bounds := part.get_size() * (43.0 / maxf(part.get_width(), part.get_height()))
		button.draw_texture_rect(part, Rect2(center + Vector2(41, 49) - bounds * 0.5, bounds), false)
	for i in EquipmentManager.MAX_REFIT:
		var p := center + Vector2(i * 21 - 10.5, 83)
		var gem := PackedVector2Array([p + Vector2(0,-7), p + Vector2(5,0), p + Vector2(0,7),
			p - Vector2(5,0), p + Vector2(0,-7)])
		if i < EquipmentManager.refit_rank(slot):
			button.draw_colored_polygon(gem, INK.GOLD)
		elif workshop and EquipmentManager.can_refit(slot) and i == EquipmentManager.refit_rank(slot):
			button.draw_circle(p, 2.5, INK.GOLD)
		button.draw_polyline(gem, tint, 1.5, true)

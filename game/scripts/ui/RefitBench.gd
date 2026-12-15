extends Control

signal back

const INK := preload("res://scripts/ui/SummitUI.gd")
const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
const DAWN := preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")
const FROST := Color("#a8cde1")
var slots := {}
var selected := EquipmentManager.Slot.SNOWBOARD
var workshop := false
var heading := Label.new()
var item := Label.new()
var stat := Label.new()
var stock := Label.new()
var action := Button.new()
var leave := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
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
	_label(layout, stat, 38)
	_label(layout, stock, 36)
	stock.add_theme_color_override("font_color", FROST)
	var commands := _strip(layout)
	for button: Button in [action, leave]:
		button.custom_minimum_size = Vector2(184, 54)
		button.add_theme_font_size_override("font_size", 22)
		INK.style_button(button)
		commands.add_child(button)
	action.text = "改良"
	action.pressed.connect(_fit)
	leave.text = "返回"
	leave.pressed.connect(back.emit)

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
	_select(slot)
	if action.visible:
		action.grab_focus()

func _fit() -> void:
	if workshop and EquipmentManager.refit(selected):
		SoundManager.play_narrative_chime()
		slots[selected].grab_focus()
		_select(selected)
		stock.text = "%s  −1" % EquipmentManager.REFITS[selected].part

func _gear_detail(slot: EquipmentManager.Slot, equipped: bool) -> String:
	const Slots := EquipmentManager.Slot
	const Skills := SkillManager.Skill
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	match slot:
		Slots.SNOWBOARD:
			var moves := PackedStringArray()
			for skill in [Skills.PARALLEL_SKIING, Skills.BACK_FLIP, Skills.CARVING]:
				if SkillManager.has_skill(skill):
					var move := NotificationManager.get_skill_description(skill)
					moves.append(move.name + "  " + move.desc)
			return "    ·    ".join(moves)
		Slots.GOGGLES:
			if Reward.has_part(slot):
				return NotificationManager.LENS + "    ·    雪镜 II"
			if equipped:
				return "伤害 +%d%%" % roundi(100 * EquipmentManager.attack_damage_bonus())
		Slots.SUIT:
			if Reward.has_part(slot):
				return "%s    ·    衣料 %d/%d" % [NotificationManager.PATTERN, Relics.thread_count(), Relics.FABRIC.size()]
		Slots.HELMET:
			if equipped:
				return "坠落减伤 %d%%" % roundi(100 * EquipmentManager.fall_damage_reduction())
	return ""

func _select(slot: EquipmentManager.Slot) -> void:
	selected = slot
	for button: Button in slots.values():
		button.queue_redraw()
	var recipe: Dictionary = EquipmentManager.REFITS[slot]
	var rank := EquipmentManager.refit_rank(slot)
	var count := EquipmentManager.parts_available(slot)
	var equipped := EquipmentManager.refit_equipped(slot)
	var full := rank == EquipmentManager.MAX_REFIT
	INK.set_title(item, EquipmentManager.EQUIPMENT_ICON_PATHS[slot].label)
	var unit := "" if slot == EquipmentManager.Slot.SUIT else "%"
	var current := EquipmentManager.refit_bonus(slot)
	var perk := ""
	match slot:
		EquipmentManager.Slot.HELMET:
			current = roundi(100 * (1.0 - EquipmentManager.knockback_received_multiplier()))
			perk = "碰撞减伤 %d%%" % roundi(100*EquipmentManager.collision_damage_reduction())
		EquipmentManager.Slot.GOGGLES:
			current = roundi(100 * EquipmentManager.attack_range_bonus())
			perk = "照亮冰窟" if EquipmentManager.has_lighting() else "看清破绽"
		EquipmentManager.Slot.SNOWBOARD:
			perk = "疾滑双板" if EquipmentManager.has_equipment(slot) else "初行双板"
		EquipmentManager.Slot.SUIT:
			perk = "抵御严寒"
	if EquipmentManager.fitted(slot) and slot != EquipmentManager.Slot.HELMET:
		var fit: Dictionary = EquipmentManager.FITTINGS[slot]
		perk = fit.label + " " + fit.effect
	if equipped:
		stat.text = perk
		if workshop or current > 0:
			stat.text += "    ·    %s  %d%s" % [recipe.stat, current, unit]
		if workshop and not full:
			stat.text += "  →  %d%s" % [current + (8 if slot == EquipmentManager.Slot.HELMET and EquipmentManager.fitted(slot) else recipe.step), unit]
	else:
		stat.text = "待找回" if EquipmentManager.has_unlocked(slot) else "尚未获得"
	stock.text = "%s  ×%d" % [recipe.part, count]
	if full:
		stock.text = "改良已满"
	if not workshop:
		stock.text = _gear_detail(slot, equipped)
	action.visible = workshop and EquipmentManager.can_refit(slot)
	for button: Button in slots.values():
		button.focus_neighbor_bottom = button.get_path_to(action if action.visible else leave)
	for button: Button in [action, leave]:
		button.focus_neighbor_top = button.get_path_to(slots[slot])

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
		button.draw_polyline(gem, tint, 1.5, true)

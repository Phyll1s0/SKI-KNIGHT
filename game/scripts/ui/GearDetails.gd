extends Control

# Inspection and refitting share the same live readout. Opening a page never
# spends a part, even when the matching item is ready at the bench.
signal closed(slot: int)
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Folio := preload("res://scripts/ui/FieldFolio.gd")
const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Reveal := preload("res://scripts/ui/GearReveal.gd")
const Slot := EquipmentManager.Slot
const ICE := Color("#b8d6e1")
var selected := Slot.SNOWBOARD
var workshop := false
var sheet := Control.new()
var item: Label
var image: TextureRect
var rows := VBoxContainer.new()
var stock: Label
var action: Button
var leave: Button
var _arrival: Tween

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := Folio.image(self, Folio.NIGHT, Rect2())
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color("#849799")
	add_child(sheet)
	sheet.size = Vector2(1280, 720)
	resized.connect(_resize)
	_resize()
	item = Folio.label(sheet, "", Rect2(290, 20, 700, 76), 48, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.heading(item, 48)
	item.add_theme_color_override("font_color", Ink.GOLD)
	sheet.draw.connect(_ornament)
	image = Folio.image(sheet, null, Rect2(539, 98, 202, 202))
	image.pivot_offset = image.size * 0.5
	for side in [-1, 1]:
		var arrow := Folio.button(sheet, "〈" if side < 0 else "〉",
			Rect2(590 + 233 * side, 156, 100, 86), _move.bind(side))
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 36)
	sheet.add_child(rows)
	# Reserve seven lines even when the upgraded pair has every attachment.
	rows.position = Vector2(432, 336)
	rows.size = Vector2(416, 238)
	rows.add_theme_constant_override("separation", 1)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	stock = Folio.label(sheet, "", Rect2(310, 586, 660, 39), 21, ICE, HORIZONTAL_ALIGNMENT_CENTER)
	action = Folio.button(sheet, "改良", Rect2(449, 638, 166, 54), _fit)
	leave = Folio.button(sheet, "返回", Rect2(557, 638, 166, 54), _close)

func _resize() -> void:
	sheet.scale = Vector2.ONE * minf(size.x / sheet.size.x, size.y / sheet.size.y)
	sheet.position = (size - sheet.size * sheet.scale) * 0.5

func _ornament() -> void:
	for side in [-1, 1]:
		var start := Vector2(640 + side * 131, 316)
		Folio.rule(sheet, start, start + Vector2(side * 63, 0))
	for i in EquipmentManager.MAX_REFIT:
		var p := Vector2(629 + 22 * i, 316)
		Folio.lozenge(sheet, p, 7, Ink.GOLD if i < EquipmentManager.refit_rank(selected) else Color("#567179"))
		if i >= EquipmentManager.refit_rank(selected):
			Folio.lozenge(sheet, p, 4, Color("#091920"))

func open(slot: EquipmentManager.Slot, at_rest: bool) -> void:
	workshop = at_rest
	show()
	_select(slot)

func _select(slot: EquipmentManager.Slot) -> void:
	selected = slot
	var worn := EquipmentManager.refit_equipped(slot)
	var recipe: Dictionary = EquipmentManager.REFITS[slot]
	Ink.set_title(item, EquipmentManager.gear_name(slot))
	image.texture = EquipmentManager.gear_icon(slot)
	image.modulate = Color.WHITE if worn else Color("#8096ac99")
	if _arrival: _arrival.kill()
	image.scale = Vector2.ONE * 0.87
	_arrival = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_arrival.tween_property(image, "scale", Vector2.ONE, 0.24)
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	action.visible = workshop and EquipmentManager.can_refit(slot)
	if worn:
		_effects(slot)
	else:
		_line("", "待找回" if EquipmentManager.has_unlocked(slot) else "尚未获得")
	if Reward.has_part(slot):
		if slot == Slot.SUIT:
			_line(NotificationManager.PATTERN, "衣料  %d / %d" % [Relics.thread_count(), Relics.FABRIC.size()])
		else:
			_line(NotificationManager.LENS, "雪镜 II")
	if worn and (EquipmentManager.refit_rank(slot) > 0 or action.visible or slot in [Slot.HELMET, Slot.GOGGLES]):
		_line(recipe.stat, _rating(slot, action.visible))
	stock.visible = workshop and worn
	stock.text = "改良已满" if EquipmentManager.refit_rank(slot) == EquipmentManager.MAX_REFIT else (
		"%s  ×%d" % [recipe.part, EquipmentManager.parts_available(slot)])
	leave.position.x = 665 if action.visible else 557
	(action if action.visible else leave).grab_focus()
	sheet.queue_redraw()

func _effects(slot: EquipmentManager.Slot) -> void:
	match slot:
		Slot.SNOWBOARD:
			if EquipmentManager.has_equipment(slot):
				_line("疾滑双板", "极速 +%d" % EquipmentManager.max_speed_bonus())
			for skill in SkillManager.KEEPER_TURNS:
				if SkillManager.has_skill(skill):
					var move := NotificationManager.get_skill_description(skill)
					_line(move.name, move.desc)
			if GameManager.has_story_flag("cirque_cloud_spurs"):
				_line("逆风齿蜡", "上坡 +24%")
			if EquipmentManager.fitted(slot):
				var fin: Dictionary = EquipmentManager.FITTINGS[slot]
				_line(fin.label, fin.effect)
			if rows.get_child_count() == 0:
				_line("极速", str(EquipmentManager.BASE_SKI_SPEED))
		Slot.GOGGLES:
			_line("攻击伤害", "+%d%%" % roundi(100 * EquipmentManager.attack_damage_bonus()))
			if EquipmentManager.has_lighting():
				_line(NotificationManager.LENS, "冰窟照明")
		Slot.HELMET:
			_line("高速冲撞", "攻击力 ×%.1f" % EquipmentManager.collision_damage_mult())
			_line("碰撞减伤", "%d%%" % roundi(100 * EquipmentManager.collision_damage_reduction()))
			_line("坠落减伤", "%d%%" % roundi(100 * EquipmentManager.fall_damage_reduction()))
		Slot.SUIT:
			_line("", "抵御严寒")

func _line(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	rows.add_child(row)
	if not label.is_empty():
		Folio.label(row, label, Rect2(), 22, ICE)
	var content := Folio.label(row, value, Rect2(), 22, Ink.IVORY,
		HORIZONTAL_ALIGNMENT_CENTER if label.is_empty() else HORIZONTAL_ALIGNMENT_RIGHT)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _rating(slot: EquipmentManager.Slot, preview: bool) -> String:
	var recipe: Dictionary = EquipmentManager.REFITS[slot]
	var value := EquipmentManager.refit_bonus(slot)
	var next := value + int(recipe.step)
	var unit := "" if slot == Slot.SUIT else "%"
	if slot == Slot.HELMET:
		value = roundi(100 * (1.0 - EquipmentManager.knockback_received_multiplier()))
		next = roundi(100 * (1.0 - EquipmentManager.knockback_received_multiplier(1)))
	elif slot == Slot.GOGGLES:
		value = roundi(100 * EquipmentManager.attack_range_bonus())
		next = value + int(recipe.step)
	if preview:
		return "%d%s  →  %d%s" % [value, unit, next, unit]
	return "+%d%s" % [value, unit]

func _fit() -> void:
	if not is_visible_in_tree() or not workshop or not action.visible or Reveal.active(get_tree()):
		return
	var gain := "%s    %s" % [EquipmentManager.REFITS[selected].stat, _rating(selected, true)]
	if EquipmentManager.refit(selected):
		_close()
		Reveal.play(self, selected, item.text, gain)

func _close() -> void:
	hide()
	closed.emit(selected)

func _move(step: int) -> void:
	var keys := EquipmentManager.REFITS.keys()
	_select(keys[posmod(keys.find(selected) + step, keys.size())])

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_move(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_move(1)
	elif action.visible and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
		(leave if action.has_focus() else action).grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

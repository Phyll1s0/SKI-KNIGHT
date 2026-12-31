extends Control

# Only traits effective in this save belong on the inspection page.
signal closed(slot: int)
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Folio := preload("res://scripts/ui/FieldFolio.gd")
const Slot := EquipmentManager.Slot
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Medicine := preload("res://scripts/patrol/PineMedicine.gd")
const ICE := Color("#b8d6e1")
var selected := Slot.SNOWBOARD
var arrows: Array[Button] = []
var sheet := Control.new()
var item: Label
var image: TextureRect
var lesson: Label
var rows := VBoxContainer.new()
var leave: Button
var _arrival: Tween

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := Folio.image(self, Folio.NIGHT, Rect2())
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color("#667c82")
	add_child(sheet)
	sheet.size = Vector2(1280, 720)
	resized.connect(_resize)
	_resize()
	item = Folio.label(sheet, "", Rect2(290, 20, 700, 76), 48, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.heading(item, 48)
	item.add_theme_color_override("font_color", Ink.GOLD)
	sheet.draw.connect(_ornament)
	image = Folio.image(sheet, null, Rect2(551, 94, 178, 178))
	lesson = Folio.label(sheet, "", Rect2(335, 274, 610, 40), 24, ICE, HORIZONTAL_ALIGNMENT_CENTER)
	image.pivot_offset = image.size * 0.5
	for side in [-1, 1]:
		var arrow := Folio.button(sheet, "〈" if side < 0 else "〉",
			Rect2(590 + 233 * side, 156, 100, 86), _move.bind(side))
		arrows.append(arrow)
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 36)
	sheet.add_child(rows)
	rows.position = Vector2(465, 345)
	rows.size = Vector2(350, 232)
	rows.add_theme_constant_override("separation", 10)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	leave = Folio.button(sheet, "返回", Rect2(557, 638, 166, 54), _close)

func _resize() -> void:
	sheet.scale = Vector2.ONE * minf(size.x / sheet.size.x, size.y / sheet.size.y)
	sheet.position = (size - sheet.size * sheet.scale) * 0.5

func _ornament() -> void:
	Folio.rule(sheet, Vector2(485, 320), Vector2(795, 320))

func open(slot: EquipmentManager.Slot) -> void:
	if not EquipmentManager.refit_equipped(slot):
		return
	show()
	_select(slot)

func _select(slot: EquipmentManager.Slot) -> void:
	if not EquipmentManager.refit_equipped(slot):
		return
	selected = slot
	var browse := EquipmentManager.worn_slots().size() > 1
	for arrow in arrows:
		arrow.visible = browse
	Ink.set_title(item, EquipmentManager.gear_name(slot))
	image.texture = EquipmentManager.gear_icon(slot)
	var gift: Dictionary = Gifts.BY_SLOT[slot]
	lesson.text = Gifts.hint(gift)
	lesson.add_theme_color_override("font_color", Ink.GOLD if Gifts.active(gift) else ICE)
	if _arrival: _arrival.kill()
	image.scale = Vector2.ONE * 0.87
	_arrival = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_arrival.tween_property(image, "scale", Vector2.ONE, 0.24)
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	_effects(slot)
	var effect := EquipmentManager.refit_effect(slot)
	if not effect.is_empty():
		_line("锻造加成" if slot == Slot.SWORD else EquipmentManager.REFITS[slot].stat, effect)
	leave.grab_focus()

func _effects(slot: EquipmentManager.Slot) -> void:
	match slot:
		Slot.SWORD:
			_line("挥剑伤害", str(EquipmentManager.standing_cut()))
			_line("弹回飞冰", "追斩，或刹住借力跳")
			_line("斩绳", "更利落" if EquipmentManager.refit_rank(slot) else "可分刀切断")
		Slot.SNOWBOARD:
			_line("滑行极速", str(roundi(EquipmentManager.ski_speed())))
			var soft := GameManager.has_story_flag(EquipmentManager.PINE_WAX)
			if EquipmentManager.refit_rank(slot):
				_line("雪势一档 / 二档剑伤", EquipmentManager.board_cut_text())
				_line("保速", "湿雪、硬辙、松雪轻落" if soft else "湿雪与硬辙")
			elif soft:
				_line("轻落", "落入松雪时保速")
			if GameManager.has_story_flag("cirque_cloud_spurs"):
				_line("逆风齿蜡", "上坡 +24%")
		Slot.GOGGLES:
			_line("雪痕", "近处更清晰" if not EquipmentManager.refit_rank(slot) else "望得更远")
			_line("攻击伤害", "+%d%%" % roundi(100 * EquipmentManager.attack_damage_bonus()))
			if EquipmentManager.has_lighting():
				_line(NotificationManager.LENS, "照明 · 追加斜向冰刃")
			var errand := Medicine.errand()
			if not errand.is_empty():
				_line("药包", errand)
		Slot.HELMET:
			_line("碎岩", "稳身缓冲")
			_line("高速冲撞", "攻击力 ×%.1f" % EquipmentManager.collision_damage_mult())
			_line("碰撞减伤", "%d%%" % roundi(100 * EquipmentManager.collision_damage_reduction()))
			_line("坠落减伤", "%d%%" % roundi(100 * EquipmentManager.fall_damage_reduction()))
		Slot.SUIT:
			_line("", "抵御严寒")
			_line("出水", "起步更快" if EquipmentManager.thaw_seconds() > 0 else "不再拖步")
			if GameManager.has_story_flag(Gifts.WARP):
				_line("回帆", "牵风时反向折返" if Gifts.can_tack() else "在拨云西翼学牵风")
	if EquipmentManager.fitted(slot):
		var fitting: Dictionary = EquipmentManager.FITTINGS[slot]
		_line(fitting.label, fitting.effect)

func _line(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	rows.add_child(row)
	if not label.is_empty():
		Folio.label(row, label, Rect2(), 22, ICE)
	var content := Folio.label(row, value, Rect2(), 22, Ink.IVORY,
		HORIZONTAL_ALIGNMENT_CENTER if label.is_empty() else HORIZONTAL_ALIGNMENT_RIGHT)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _close() -> void:
	hide()
	closed.emit(selected)

func _move(step: int) -> void:
	var keys := EquipmentManager.worn_slots()
	if keys.size() > 1:
		_select(keys[posmod(keys.find(selected) + step, keys.size())])

func _input(event: InputEvent) -> void:
	if not KeybindManager.fresh_press(event): return
	if not is_visible_in_tree():
		return
	if KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_move(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_move(1)
	else:
		return
	get_viewport().set_input_as_handled()

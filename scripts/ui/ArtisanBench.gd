extends Control

# The nearby workshop owns the pause. This page can inspect any worn item,
# but only an explicit second press at the bench can consume a part.
signal closed

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Spread := preload("res://scripts/ui/KeepsakeSpread.gd")
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Reveal := preload("res://scripts/ui/GearReveal.gd")
const Slot := EquipmentManager.Slot
const VOICE := {
	Slot.SNOWBOARD: "「板刃咬住雪，\n出剑就能借上这股劲。」",
	Slot.SWORD: "「旧绞盘的霜铁，正好补剑刃。」",
	Slot.HELMET: "「多垫一层软绒，\n撞上什么，也能少退两步。」",
	Slot.GOGGLES: "「我替你把焦点往远处挪一点。\n试试，剑尖还差多远？」",
	Slot.SUIT: "「银线藏在衣缝里。\n挨一下，力气就散开了。」",
}

var host_name := "修板匠"
var portrait: Texture2D
var greeting := ""
var page := Control.new()
var shelf := Control.new()
var fitting := Control.new()
var voice: Label
const Relic := preload("res://scripts/systems/Heirloom.gd")
var commission: Button
var order := {}
var title: Label
var gear: TextureRect
var part: TextureRect
var cost: Label
var confirm: Button
var cancel: Button
var leave: Button
var details := preload("res://scripts/ui/GearDetails.gd").new()
var choices := {}
var selected := Slot.SNOWBOARD

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	Book.bind(self, page)
	Book.title(page, host_name, Rect2(94, 54, 492, 68), 43)
	if not portrait:
		portrait = preload("res://scripts/ui/OutfitterLeaf.gd").portrait_for(true)
	Book.image(page, portrait, Rect2(129, 139, 422, 300))
	Book.band(page, 460, 149, 531)
	voice = Book.paragraph(page, Rect2(97, 474, 486, 130), 22, Ink.IVORY, 4)
	voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	page.add_child(shelf)
	Book.title(shelf, "雪具", Rect2(697, 54, 486, 68), 43)
	Book.band(shelf, 133, 733, 1147)
	leave = Book.button(shelf, "返回", Rect2(860, 563, 160, 53), closed.emit)
	commission = Book.button(shelf, "为木屋铸铃", Rect2(200, 601, 280, 48), _order)

	page.add_child(fitting)
	title = Book.title(fitting, "", Rect2(697, 54, 486, 68), 43)
	gear = Book.image(fitting, null, Rect2(831, 143, 218, 218))
	Book.band(fitting, 390, 763, 1117)
	part = Book.image(fitting, null, Rect2(808, 414, 80, 80))
	cost = Book.label(fitting, "", Rect2(918, 419, 245, 70), 25, Ink.IVORY)
	confirm = Book.button(fitting, "改良", Rect2(746, 558, 166, 56), _fit)
	cancel = Book.button(fitting, "返回", Rect2(968, 558, 166, 56), back)
	add_child(details)
	details.closed.connect(_inspect_done)
	hide()

func open() -> void:
	show()
	page.show()
	details.hide()
	_list()

func _list() -> void:
	order = {}
	part.show()
	commission.visible = not Relic.next_bell().is_empty()
	fitting.hide()
	shelf.show()
	for button: Button in choices.values():
		button.hide()
		button.queue_free()
	choices.clear()
	var worn := EquipmentManager.worn_slots()
	var ready := worn.filter(EquipmentManager.can_refit)
	if not ready.is_empty():
		selected = ready[0]
	elif selected not in worn:
		selected = worn[0]
	var step := minf(141.0, 408.0 / worn.size())
	var h := minf(100, step - 2)
	for i in worn.size():
		var slot := worn[i]
		var y := 343 + (i - (worn.size() - 1) * 0.5) * step
		var button := Book.button(shelf, "", Rect2(688, y - h / 2, 504, h), _choose.bind(slot))
		button.name = EquipmentManager.refit_id(slot)
		choices[slot] = button
		Book.image(button, EquipmentManager.gear_icon(slot), Rect2(86 - h / 2, 5, h - 10, h - 10))
		Book.label(button, EquipmentManager.gear_name(slot), Rect2(144, 0, 191, h), 25, Ink.IVORY)
		var can_work := slot in ready
		var need := EquipmentManager.parts_required(slot)
		var action := "锻剑" if slot == Slot.SWORD else "改良"
		var verb := Book.label(button, action if can_work or (slot == Slot.SWORD and need > 0) else "查看",
			Rect2(331, 0, 117, h), 22, Ink.GOLD if can_work else Book.SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		button.focus_entered.connect(_select.bind(slot))
		button.mouse_entered.connect(button.grab_focus)
		if can_work and slot != Slot.SWORD:
			Spread.illustrate(Book.image(button, null, Rect2(310, h / 2 - 23, 46, 46)), Pack.PART_ART[slot])
			verb.position.x += 22
		elif need > 1 or (slot == Slot.SWORD and need > 0):
			var stock := "%d / %d" % [EquipmentManager.parts_available(slot), need]
			Spread.illustrate(Book.image(button, null, Rect2(274, h / 2 - 19, 38, 38)), Pack.PART_ART[slot])
			Book.label(button, stock, Rect2(317, 0, 62, h), 18, Book.SOFT)
			verb.position.x += 34
	choices[selected].grab_focus()
	_select(selected)

func _select(slot: EquipmentManager.Slot) -> void:
	selected = slot
	if not greeting.is_empty():
		voice.text = greeting
		return
	voice.text = VOICE[slot] if EquipmentManager.can_refit(slot) else "「进来烤烤手。\n我替你看看雪具。」"

func _choose(slot: EquipmentManager.Slot) -> void:
	if not shelf.is_visible_in_tree() or Reveal.active(get_tree()) or not EquipmentManager.refit_equipped(slot):
		return
	_select(slot)
	shelf.hide()
	var need := EquipmentManager.parts_required(slot)
	if not EquipmentManager.can_refit(slot) and not (slot == Slot.SWORD and need > 0):
		page.hide()
		details.open(slot)
		return
	Ink.set_title(title, EquipmentManager.gear_name(slot))
	gear.texture = EquipmentManager.gear_icon(slot)
	part.show()
	cost.position.x = 918
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Spread.illustrate(part, Pack.PART_ART[slot])
	if slot == Slot.SWORD:
		cost.text = "%s  %d / %d" % [EquipmentManager.STEEL, EquipmentManager.parts_available(slot), need]
	else:
		cost.text = EquipmentManager.REFITS[slot].part
		if need > 1:
			cost.text += " ×%d" % need
	cost.add_theme_font_size_override("font_size", 22 if need > 1 or slot == Slot.SWORD else 25)
	var fee := EquipmentManager.refit_fee(slot)
	voice.text = VOICE[slot]
	var next := EquipmentManager.refit_rank(slot) + 1
	if slot == Slot.SNOWBOARD:
		voice.text = "「这层蜡，过水也能多滑几步。」\n雪势剑伤  " + EquipmentManager.board_cut_text(next)
		voice.text += "\n湿雪与硬辙失速 −%d%%" % roundi(100 * (1.0 - EquipmentManager.runner_drag(next)))
	elif slot == Slot.SUIT:
		voice.text += "\n出水迟滞  %.2f 秒" % EquipmentManager.thaw_seconds(next)
	elif slot == Slot.HELMET:
		voice.text += "\n碎岩与击退减免  +%d%%" % (8 if EquipmentManager.fitted(slot) else 10)
	elif slot == Slot.GOGGLES:
		voice.text += "\n雪痕看得更远"
	elif slot == Slot.SWORD:
		voice.text += "\n本次剑伤 +%d" % EquipmentManager.TEMPER_DAMAGE
	if fee:
		cost.text += " · %d 金" % fee
		voice.text += "\n持有  %d 金" % GameManager.gold
	var short := EquipmentManager.parts_available(slot) < need
	confirm.disabled = short or GameManager.gold < fee
	confirm.text = "锻剑" if slot == Slot.SWORD else "改良"
	if confirm.disabled:
		confirm.text = "霜铁不足" if short else "金币不足"
	fitting.show()
	(cancel if confirm.disabled else confirm).grab_focus()

func _order() -> void:
	order = Relic.next_bell()
	if order.is_empty() or not shelf.is_visible_in_tree():
		return
	shelf.hide()
	fitting.show()
	part.hide()
	gear.texture = Book.pin("pathfinding_bell")
	Ink.set_title(title, order.title)
	voice.text = "「挂在你家的旧铃旁。\n敲一声，它也跟着唱。」"
	cost.position.x = 818
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.text = "工钱  %d 金" % order.fee
	voice.text += "\n持有  %d 金" % GameManager.gold
	confirm.disabled = GameManager.gold < order.fee
	confirm.text = "金币不足" if confirm.disabled else "铸铃"
	cancel.grab_focus()
	SoundManager.play_pipe_note(order.note)

func _fit() -> void:
	if not fitting.is_visible_in_tree() or Reveal.active(get_tree()):
		return
	if not order.is_empty():
		if Relic.commission(order):
			SoundManager.play_home_bell(true)
			_list()
		elif order != Relic.next_bell() or GameManager.gold < order.fee:
			_list()
		else:
			voice.text = "未能存档，金币还在。请重试。"
			confirm.grab_focus()
		return
	var slot := selected
	if not EquipmentManager.refit(slot):
		if EquipmentManager.can_refit(slot) and GameManager.gold >= EquipmentManager.refit_fee(slot):
			voice.text = "未能存档，材料还在。请重试。"
			confirm.grab_focus()
		else:
			_list()
		return
	var stat: String = "近战剑伤" if slot == Slot.SWORD else EquipmentManager.REFITS[slot].stat
	var gain := "%s    %s" % [stat, EquipmentManager.refit_effect(slot)]
	if slot == Slot.SNOWBOARD:
		gain = "雪势一档 / 二档剑伤  %s    ·    %s" % [EquipmentManager.board_cut_text(), gain]
	_list()
	Reveal.play(self, slot, EquipmentManager.gear_name(slot), gain)

func _inspect_done(slot: EquipmentManager.Slot) -> void:
	page.show()
	shelf.show()
	choices[slot].grab_focus()

func back() -> void:
	if Reveal.active(get_tree()):
		return
	if details.visible:
		details._close()
	elif fitting.visible:
		fitting.hide()
		if not order.is_empty():
			order = {}
			part.show()
			shelf.show()
			_select(selected)
			commission.grab_focus()
			return
		shelf.show()
		choices[selected].grab_focus()
		_select(selected)
	else:
		closed.emit()

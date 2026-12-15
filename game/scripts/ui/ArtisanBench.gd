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
	Slot.SNOWBOARD: "「蜡顺着板刃走。\n这样转弯，脚下就听话了。」",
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
	for i in worn.size():
		var slot := worn[i]
		var y := 343 + (i - (worn.size() - 1) * 0.5) * step
		var button := Book.button(shelf, "", Rect2(688, y - 50, 504, 100), _choose.bind(slot))
		button.name = EquipmentManager.REFITS[slot].id
		choices[slot] = button
		Book.image(button, EquipmentManager.gear_icon(slot), Rect2(36, 5, 90, 90))
		Book.label(button, EquipmentManager.gear_name(slot), Rect2(144, 5, 191, 90), 25, Ink.IVORY)
		var can_work := slot in ready
		var verb := Book.label(button, "改良" if can_work else "查看",
			Rect2(331, 5, 117, 90), 22, Ink.GOLD if can_work else Book.SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		button.focus_entered.connect(_select.bind(slot))
		if can_work:
			Spread.illustrate(Book.image(button, null, Rect2(310, 27, 46, 46)), Pack.PART_ART[slot])
			verb.position.x += 22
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
	if not EquipmentManager.can_refit(slot):
		page.hide()
		details.open(slot)
		return
	Ink.set_title(title, EquipmentManager.gear_name(slot))
	gear.texture = EquipmentManager.gear_icon(slot)
	Spread.illustrate(part, Pack.PART_ART[slot])
	cost.text = EquipmentManager.REFITS[slot].part
	voice.text = VOICE[slot]
	fitting.show()
	confirm.grab_focus()

func _fit() -> void:
	if not fitting.is_visible_in_tree() or Reveal.active(get_tree()):
		return
	var slot := selected
	if not EquipmentManager.refit(slot):
		_list()
		return
	var gain := "%s    %s" % [EquipmentManager.REFITS[slot].stat, EquipmentManager.refit_effect(slot)]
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
		shelf.show()
		choices[selected].grab_focus()
		_select(selected)
	else:
		closed.emit()

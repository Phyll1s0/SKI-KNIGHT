extends "res://scripts/ui/KeepsakeSpread.gd"

# Reuse the journal's atlas and page turns, but never its list of discoveries.
const Pack := preload("res://scripts/systems/TrailPack.gd")
var stacks: Dictionary
var amounts: Array[Label] = []
var wallet: Label
var coin: TextureRect
var bag: TextureRect
var _paused_here := false

func _ready() -> void:
	name = "Backpack"
	add_to_group("backpack_ui")
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	closed.connect(_put_away)

func _build() -> void:
	super._build()
	Ink.set_title(heading, "背包")
	coin = Book.image(page, Book.emblem(Book.COIN), Rect2(399, 74, 36, 36))
	wallet = Book.label(page, "", Rect2(447, 66, 140, 52), 25, Ink.GOLD)
	bag = Book.image(page, null, Rect2(207, 209, 266, 266))
	illustrate(bag, "hidden_cache_training_peak")
	stamp.position.y = 165
	effects.hide()
	for mark in marks:
		var amount := Book.label(mark, "", Rect2(104, 85, 45, 35), 19, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		amount.add_theme_constant_override("outline_size", 5)
		amount.add_theme_color_override("font_outline_color", Color("#11181b"))
		amounts.append(amount)

func open_pack() -> void:
	if visible:
		return
	if page == null:
		_build()
	_paused_here = not get_tree().paused
	if _paused_here:
		get_tree().paused = true
	stacks = Pack.contents()
	wallet.text = str(GameManager.gold)
	bag.visible = stacks.is_empty()
	coin.visible = not bag.visible
	wallet.visible = not bag.visible
	heading.position.x = 95 if bag.visible else 20
	if bag.visible:
		entries.clear()
		selected = 0
		for mark in marks:
			mark.hide()
		for button in [previous, next, counter]:
			button.hide()
		Ink.set_title(title, "金币")
		stamp.texture = Book.emblem(Book.COIN)
		stamp.material = null
		letter.text = wallet.text
		letter.add_theme_font_size_override("font_size", 36)
		show()
		leave.grab_focus()
	else:
		letter.add_theme_font_size_override("font_size", 22)
		var items: Array[String] = []
		items.assign(stacks.keys())
		open(items)

func _put_away() -> void:
	hide()
	if _paused_here:
		get_tree().paused = false
	_paused_here = false

func _fill() -> void:
	super._fill()
	var top := selected - selected % COUNT
	for i in amounts.size():
		var amount: int = stacks[entries[top + i]].amount if marks[i].visible else 0
		amounts[i].text = "×%d" % amount if amount else ""
		amounts[i].visible = amount > 0

func _describe(id: String) -> void:
	var entry: Dictionary = stacks[id]
	Ink.set_title(title, entry.label)
	letter.text = entry.text

func _illustrate(image: TextureRect, id: String) -> void:
	image.material = null
	if Pack.Stock.PARTS.has(id):
		image.texture = Pack.Stock.icon(id)
		return
	match id:
		"post_relay": image.texture = Pack.Relay.icon()
		"pattern": image.texture = Pack.Reward.emblem(Pack.Slot.SUIT)
		"lens_piece": image.texture = Pack.Reward.emblem(Pack.Slot.GOGGLES)
		"trail": image.texture = Book.icon(Book.STONE)
		"north_scarf": image.texture = preload("res://scripts/player/NorthScarf.gd").icon()
		_: illustrate(image, stacks[id].art)

func _input(event: InputEvent) -> void:
	if not KeybindManager.fresh_press(event):
		return
	if visible and KeybindManager.navigates(event):
		return # Leave the D-pad to the focused item, even if it opened the pack.
	if visible and KeybindManager.page_step(event) != 0:
		super._input(event)
	elif event.is_action_pressed("open_pack") and not (visible and event is InputEventMouseButton):
		if visible:
			closed.emit()
		elif not InteractionFocus._blocked() and get_tree().has_group("player"):
			open_pack()
		else:
			return
		get_viewport().set_input_as_handled()
	elif visible:
		super._input(event)

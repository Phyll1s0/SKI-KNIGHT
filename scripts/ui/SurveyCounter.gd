extends Control

const Rolls := preload("res://scripts/systems/SurveyRolls.gd")
const Friends := preload("res://scripts/systems/PassFriends.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const GREETING := "按 %s 就能看路线，分文不收。\n这张画能补上远处的山脊。"

var rows: Array[Dictionary] = []
var gold: Label
var greeting: Label
var leave: Button


func prepare(close: Callable, location := "", craft := false) -> void:
	name = "SurveyCounter"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var page := Control.new()
	add_child(page)
	Book.bind(self, page)
	var shop: String = "山脚图铺" if location.is_empty() else location.split("·")[-1]
	var host: String = Friends.NAMES[int(craft)] + " · " + shop
	Book.title(page, host, Rect2(94, 55, 492, 68))
	Book.image(page, Friends.portrait_for(craft), Rect2(136, 121, 412, 338))
	greeting = Book.label(page, "", Rect2(96, 480, 488, 72), 24, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	Book.image(page, Book.emblem(Book.COIN), Rect2(279, 567, 39, 39))
	gold = Book.label(page, "", Rect2(332, 562, 199, 47), 28, INK.GOLD)
	Book.title(page, "山脊全景", Rect2(695, 55, 492, 68))
	leave = Book.button(page, "离开" if location.is_empty() else "返回", Rect2(862, 562, 159, 53), close)
	leave.name = "Leave"
	leave.add_theme_font_size_override("font_size", 24)
	for act in range(1, Rolls.PRICES.size() + 1):
		var line := Control.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(line)
		Book.band(line, -41, 694, 1183)
		Book.image(line, Book.emblem(Book.QUILL), Rect2(702, -32, 64, 64))
		var title: String = GameManager.AREA_NAMES[Rolls.Journey.SPINE[act - 1]]
		Book.label(line, title, Rect2(780, -28, 145, 56), 28, INK.IVORY)
		var coin := Book.image(line, Book.emblem(Book.COIN), Rect2(932, -16, 32, 32))
		var cost := Book.label(line, str(Rolls.price(act)), Rect2(971, -24, 58, 48), 25, INK.GOLD)
		var box := Rect2(1030, -27, 149, 54)
		var buy := Book.button(line, "购买", box, _buy.bind(act))
		buy.name = "BuyRoll%d" % act
		buy.add_theme_font_size_override("font_size", 24)
		var note := Book.label(line, "", box, 23, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
		rows.append({"act": act, "line": line, "buy": buy, "coin": coin, "cost": cost, "note": note})
	GameManager.gold_changed.connect(_refresh)


func open() -> void:
	show()
	greeting.text = GREETING % KeybindManager.get_prompt_text("open_map")
	_refresh(GameManager.gold)
	for row in rows:
		if not row.buy.disabled:
			row.buy.grab_focus()
			return
	leave.grab_focus()


func _refresh(amount: int) -> void:
	if not is_visible_in_tree():
		return
	gold.text = str(amount)
	var stock := rows.filter(func(row: Dictionary): return Rolls.available(row.act))
	var step := minf(120, 410.0 / stock.size())
	var last: Button
	for row in rows:
		var index := stock.find(row)
		row.line.visible = index >= 0
		var buy: Button = row.buy
		var held := Rolls.owned(row.act)
		buy.disabled = index < 0 or held or amount < Rolls.price(row.act)
		buy.visible = not buy.disabled
		if index < 0:
			continue
		row.line.position.y = 342 + (index - (stock.size() - 1) * 0.5) * step
		row.note.text = "已持有" if held else "金币不足"
		row.note.add_theme_color_override("font_color", Book.TEAL if held else Color("#ffbd96"))
		row.note.visible = buy.disabled
		row.coin.visible = not held
		row.cost.visible = not held
		if buy.disabled:
			continue
		buy.focus_neighbor_top = buy.get_path_to(last) if last else NodePath()
		if last:
			last.focus_neighbor_bottom = last.get_path_to(buy)
		last = buy
	leave.focus_neighbor_top = leave.get_path_to(last) if last else NodePath()
	if last:
		last.focus_neighbor_bottom = last.get_path_to(leave)


func _buy(act: int) -> void:
	if not is_visible_in_tree() or rows[act - 1].buy.disabled:
		return
	if not Rolls.buy(act):
		greeting.text = "未能存档，金币已退回。"
		return
	greeting.text = "收进了探索足迹。\n打开地图，在山景图里翻看。"
	SoundManager.play_pickup()
	# Repeated confirm should never buy the adjacent volume.
	leave.grab_focus()

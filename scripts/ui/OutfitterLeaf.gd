extends Control

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const Friends := preload("res://scripts/systems/PassFriends.gd")
var page: Control
var gold: Label
var leave: Button
var refit: Button
var rolls: Button
var rows: Array[Dictionary] = []
var workshop := false
const Relics := preload("res://scripts/systems/TrailRelics.gd")
var portrait: TextureRect
var pattern: Control
var pattern_note: Label
var swatches: Array[Button] = []
var reply: Label
var greeting: Label
var _asked := -1

static func portrait_for(craft: bool) -> AtlasTexture:
	return Friends.portrait_for(craft)

func prepare(location: String, craft: bool, close: Callable, at_bench: Callable, at_rolls: Callable) -> void:
	workshop = craft
	page = Control.new()
	add_child(page)
	Book.bind(self,page)
	var merchant := portrait_for(craft)
	Book.title(page,Friends.NAMES[int(craft)] + " · " + location.split("·")[-1],Rect2(94,55,492,68),42)
	portrait = Book.image(page,merchant,Rect2(136,121,412,338))
	greeting = Book.paragraph(page,Rect2(96,480,488,72),21,INK.IVORY,2)
	greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pattern = Control.new()
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(pattern)
	Book.band(pattern,346,130,550)
	for i in Relics.FABRIC.size():
		var x := 193+i*147
		var item: Array = Relics.GOODS[Relics.FABRIC[i]]
		var swatch := Book.button(pattern,item[1],Rect2(x-70,370,140,103),_ask.bind(i))
		swatch.add_theme_constant_override("icon_max_width",60)
		swatch.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		swatch.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		swatch.expand_icon = true
		var sample := Relics.icon(item[0])
		var size := sample.get_size()
		var pad := Vector2.ONE*maxf(size.x,size.y) - size
		sample.margin = Rect2(pad*0.5,pad)
		swatch.icon = sample
		swatch.focus_exited.connect(fold_pattern)
		swatches.append(swatch)
	reply = Book.paragraph(pattern,Rect2(96,480,488,72),21,INK.IVORY,2)
	reply.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reply.hide()
	pattern_note = Book.label(pattern,"还差旧雪服纸样",Rect2(96,488,488,48),20,Book.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	pattern_note.hide()
	Book.image(page,Book.emblem(Book.COIN),Rect2(279,567,39,39))
	gold = Book.label(page,"",Rect2(332,562,199,47),28,INK.GOLD)
	Book.title(page,"整备" if craft else "货单",Rect2(695,55,492,68),42)
	var can_refit := at_bench.is_valid()
	leave = Book.button(page,"离开",Rect2(1029 if can_refit else 976,562,159,53),close)
	leave.name = "Leave"
	rolls = Book.button(page,"山景图",Rect2(862 if can_refit else 746,562,159,53),at_rolls)
	rolls.name = "SurveyRolls"
	leave.focus_neighbor_left = leave.get_path_to(rolls)
	rolls.focus_neighbor_right = rolls.get_path_to(leave)
	if can_refit:
		refit = Book.button(page,"改良",Rect2(695,562,159,53),at_bench)
		refit.name = "Refit"
		rolls.focus_neighbor_left = rolls.get_path_to(refit)
		refit.focus_neighbor_right = refit.get_path_to(rolls)

func _ask(index: int) -> void:
	if _asked == index:
		fold_pattern()
		return
	_asked = index
	greeting.hide()
	pattern_note.hide()
	reply.text = Relics.STITCH_TALES[index] if workshop else Relics.FABRIC_TALES[index]
	reply.show()
	SoundManager.play_narrative_chime()

func fold_pattern() -> bool:
	if _asked < 0:
		return false
	_asked = -1
	reply.hide()
	_update_note()
	return true

# Keep each bonus together. Put the break on the side of the middle
# bonus that gives the narrower pair of lines in the actual mixed font.
static func _offer_text(effect: String, px: int) -> String:
	const JOIN := " · "
	var parts := effect.split(JOIN)
	var best := effect
	var width := INF
	for i in range(1, parts.size()):
		var option := JOIN.join(parts.slice(0, i)) + "\n" + JOIN.join(parts.slice(i))
		var measure := INK.PRINT_FACE.get_multiline_string_size(option, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		if measure.x < width:
			best = option
			width = measure.x
	return best


func offer(item: String, effect: String, texture: Texture2D, cost: int, action: Callable) -> Button:
	var line := Control.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(line)
	Book.band(line,-51,694,1183)
	Book.image(line,texture,Rect2(691,-45,90,90))
	var title := Book.label(line, item, Rect2(790, -46, 212, 36), 24, INK.IVORY)
	const EFFECT_SIZE := 17
	var detail := Book.label(line, _offer_text(effect, EFFECT_SIZE), Rect2(790, -10, 224, 56), EFFECT_SIZE, Book.TEAL)
	var price := Book.label(line,str(cost),Rect2(1090,-37,81,32),20,INK.GOLD)
	var token := Book.image(line,Book.emblem(Book.COIN),Rect2(1055,-35,26,26))
	var buy := Book.button(line,"购买",Rect2(1022,-2,151,45),action)
	buy.name = "Buy"+str(rows.size())
	var note := Book.label(line,"",Rect2(1014,-5,167,42),19,Book.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	rows.append({"line":line, "title":title, "detail":detail, "buy":buy,
			"note":note, "token":token, "price":price, "cost":cost})
	return buy

func update_offer(index: int, available: bool, owned: bool, limited := false) -> void:
	var row := rows[index]
	row.limited = limited
	# A counter can offer a real purchase, but shouldn't print future tiers.
	row.line.visible = available or owned
	var can_buy: bool = available and not owned and GameManager.gold >= row.cost
	row.note.text = ("售罄" if limited else "已持有") if owned else "金币不足"
	row.note.visible = not can_buy
	row.note.modulate = Color.WHITE if owned else Color("#ffbd96")
	row.price.visible = not owned
	row.token.visible = not owned
	row.note.position.y = -21.0 if owned else -5.0
	row.buy.disabled = not can_buy
	row.buy.visible = can_buy

func _update_note() -> void:
	pattern_note.visible = pattern.visible and workshop and _asked < 0 and not GameManager.has_suit_fragment \
			and Relics.thread_count() == Relics.FABRIC.size()
	greeting.text = Friends.greeting(workshop)
	greeting.visible = _asked < 0 and not pattern_note.visible

func update_pattern() -> void:
	pattern.visible = not EquipmentManager.has_unlocked(EquipmentManager.Slot.SUIT)
	portrait.size.y = 201.0 if pattern.visible else 338.0
	if not pattern.visible: fold_pattern()
	_update_note()
	for i in swatches.size():
		var found := Relics.owns(Relics.FABRIC[i])
		swatches[i].add_theme_color_override("icon_normal_color",Color.WHITE if found else Color("#96a6b4b3"))
		swatches[i].add_theme_color_override("font_color",INK.IVORY if found else Book.SOFT)

func refresh_focus() -> void:
	gold.text = str(GameManager.gold)
	if not is_visible_in_tree(): return
	var stock := rows.filter(func(row: Dictionary): return row.line.visible)
	var first := refit if refit else leave
	var last: Button
	var step := minf(154.0, 408.0 / maxi(1, stock.size()))
	var samples := swatches[-1]
	for i in stock.size():
		var row: Dictionary = stock[i]
		row.line.pivot_offset.x = 940
		row.line.scale = Vector2.ONE * minf(1.0, step / 102.0)
		row.line.position.y = 345 + (i - (stock.size()-1) * 0.5) * step
		var buy: Button = row.buy
		if buy.disabled:
			continue
		# Don't put an expensive optional purchase under the default confirm.
		if last == null and not row.limited:
			first = buy
		buy.focus_neighbor_left = buy.get_path_to(samples) if pattern.visible else NodePath()
		buy.focus_neighbor_top = buy.get_path_to(last) if last else NodePath()
		if last:
			last.focus_neighbor_bottom = last.get_path_to(buy)
		last = buy
	var footer := refit if refit else leave
	var left := refit if refit else rolls
	left.focus_neighbor_left = left.get_path_to(samples) if pattern.visible else NodePath()
	for button: Button in [refit, rolls, leave]:
		if not button: continue
		button.focus_neighbor_top = button.get_path_to(last) if last else NodePath()
	if last:
		last.focus_neighbor_bottom = last.get_path_to(footer)
	samples.focus_neighbor_right = samples.get_path_to(first)
	first.grab_focus()

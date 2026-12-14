extends Control

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const PEOPLE := preload("res://assets/generated/foregrounds/ledger_traders.webp")
var page: Control
var gold: Label
var leave: Button
var rows: Array[Dictionary] = []
var workshop := false
const Relics := preload("res://scripts/systems/TrailRelics.gd")
var portrait: TextureRect
var pattern: Control
var swatches: Array[Button] = []
var reply: Label
var _asked := -1

func prepare(location: String, craft: bool, close: Callable) -> void:
	workshop = craft
	page = Control.new()
	add_child(page)
	Book.bind(self,page)
	var merchant := AtlasTexture.new()
	merchant.atlas = PEOPLE
	var half := PEOPLE.get_size()*Vector2(0.5,1)
	merchant.region = Rect2(Vector2.ZERO if craft else Vector2.RIGHT*half.x,half)
	merchant.filter_clip = true
	Book.title(page,location.split("·")[-1],Rect2(94,55,492,68),42)
	portrait = Book.image(page,merchant,Rect2(136,121,412,390))
	pattern = Control.new()
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(pattern)
	Book.band(pattern,346,130,249)
	Book.band(pattern,346,431,550)
	Book.image(pattern,Relics.icon(Relics.PATTERN),Rect2(273,326,39,39))
	Book.label(pattern,"问衣料",Rect2(324,324,104,43),22,INK.GOLD)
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
	Book.image(page,Book.emblem(Book.COIN),Rect2(279,567,39,39))
	gold = Book.label(page,"",Rect2(332,562,199,47),28,INK.GOLD)
	Book.title(page,"整备" if craft else "行商货单",Rect2(695,55,492,68),42)
	leave = Book.button(page,"离开",Rect2(862,562,159,53),close)
	leave.name = "Leave"

func _ask(index: int) -> void:
	if _asked == index:
		fold_pattern()
		return
	_asked = index
	reply.text = Relics.STITCH_TALES[index] if workshop else Relics.FABRIC_TALES[index]
	reply.show()
	SoundManager.play_narrative_chime()

func fold_pattern() -> bool:
	if _asked < 0:
		return false
	_asked = -1
	reply.hide()
	return true

func offer(item: String, effect: String, texture: Texture2D, cost: int, action: Callable) -> Button:
	var h := 102.0 if workshop else 154.0
	var y := (141.0 if workshop else 185.0) + rows.size()*h
	Book.band(page,y,694,1183)
	var icon := Book.image(page,texture,Rect2(691,y+h/2-45,90,90))
	var mid := y+h*0.5
	Book.label(page,item,Rect2(790,mid-38,212,38),24,INK.IVORY)
	Book.label(page,effect,Rect2(790,mid+6,231,34),18,Book.TEAL)
	var price := Book.label(page,str(cost),Rect2(1090,mid-37,81,32),20,INK.GOLD)
	var token := Book.image(page,Book.emblem(Book.COIN),Rect2(1055,mid-35,26,26))
	var buy := Book.button(page,"购买",Rect2(1022,mid-2,151,45),action)
	buy.name = "Buy"+str(rows.size())
	var note := Book.label(page,"",Rect2(1014,mid-5,167,42),19,Book.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	rows.append({"buy":buy,"icon":icon,"note":note,"token":token,"price":price,"cost":cost})
	return buy

func update_offer(index: int, unavailable: String, owned: bool) -> void:
	var row := rows[index]
	var missing := not unavailable.is_empty()
	var expensive: bool = GameManager.gold < row.cost
	var can_buy := not owned and not missing and not expensive
	row.note.text = "已持有" if owned else (unavailable if missing else "金币不足")
	row.note.visible = not can_buy
	row.note.modulate = Color.WHITE if missing or owned else Color("#ffbd96")
	row.price.visible = not owned
	row.token.visible = not owned
	row.note.position.y = row.icon.position.y + (24.0 if owned else 40.0)
	row.icon.modulate = Color("#81909e") if missing else Color.WHITE
	row.buy.disabled = not can_buy
	row.buy.visible = can_buy

func update_pattern() -> void:
	pattern.visible = not EquipmentManager.has_unlocked(EquipmentManager.Slot.SUIT)
	portrait.size.y = 201.0 if pattern.visible else 390.0
	if not pattern.visible: fold_pattern()
	for i in swatches.size():
		var found := Relics.owns(Relics.FABRIC[i])
		swatches[i].add_theme_color_override("icon_normal_color",Color.WHITE if found else Color("#96a6b4b3"))
		swatches[i].add_theme_color_override("font_color",INK.IVORY if found else Book.SOFT)

func refresh_focus() -> void:
	gold.text = str(GameManager.gold)
	if not is_visible_in_tree(): return
	var first := leave
	for row in rows:
		var buy: Button = row.buy
		if not buy.disabled and first == leave:
			first = buy
		buy.focus_neighbor_left = buy.get_path_to(swatches[-1]) if pattern.visible else NodePath()
	leave.focus_neighbor_left = leave.get_path_to(swatches[-1]) if pattern.visible else NodePath()
	swatches[-1].focus_neighbor_right = swatches[-1].get_path_to(first)
	first.grab_focus()

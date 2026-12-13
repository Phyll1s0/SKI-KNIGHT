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
var samples: Array[TextureRect] = []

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
	var names := location.split("·")
	Book.label(page,names[0],Rect2(112,61,458,46),22,Book.TEAL,HORIZONTAL_ALIGNMENT_CENTER)
	Book.title(page,names[-1],Rect2(94,108,492,61),45)
	portrait = Book.image(page,merchant,Rect2(136,174,412,350))
	pattern = Control.new()
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(pattern)
	Book.band(pattern,367,138,523)
	Book.image(pattern,Relics.icon(Relics.PATTERN),Rect2(242,351,43,43))
	Book.label(pattern,"风雪针样",Rect2(292,349,154,43),21,INK.GOLD)
	for i in Relics.FABRIC.size():
		var x := 186+i*146
		var item: Array = Relics.GOODS[Relics.FABRIC[i]]
		samples.append(Book.image(pattern,Relics.icon(item[0]),Rect2(x-30,397,60,60)))
		Book.label(pattern,item[1],Rect2(x-72,460,144,30),20,INK.IVORY,HORIZONTAL_ALIGNMENT_CENTER)
		Book.label(pattern,Relics.CLUES[i],Rect2(x-72,491,144,31),17,Book.TEAL,HORIZONTAL_ALIGNMENT_CENTER)
	Book.band(page,535,186,491)
	Book.image(page,Book.emblem(Book.COIN),Rect2(272,553,42,42))
	gold = Book.label(page,"",Rect2(329,550,199,47),29,INK.GOLD)
	Book.title(page,"整备" if craft else "行商货单",Rect2(723,65,435,63),39)
	leave = Book.button(page,"离开",Rect2(862,576,159,53),close)
	leave.name = "Leave"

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
	portrait.size.y = 175.0 if pattern.visible else 350.0
	for i in samples.size():
		var found := Relics.owns(Relics.FABRIC[i])
		samples[i].modulate = Color.WHITE if found else Color(0.58,0.69,0.74,0.63)

func refresh_focus() -> void:
	gold.text = str(GameManager.gold)
	if not is_visible_in_tree(): return
	for offer_data in rows:
		if not offer_data.buy.disabled:
			offer_data.buy.grab_focus()
			return
	leave.grab_focus()

extends "res://scripts/systems/InteractionTarget.gd"
# Shop — 商人/铁匠 NPC
# 玩家进入范围后显示 [F] 提示，按 F 开/关购买面板

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var shop_name: String = "冰川营地·驮橇行商"
@export_enum("MERCHANT:0", "WORKSHOP:1") var shop_role: int = 0
@export var interaction_radius: float = 150.0

const ROLE_MERCHANT := 0
const ROLE_WORKSHOP := 1
const HELMET_COST := 45
const SUIT_COST := 80
const SNOWBOARD_COST := 100
const GOGGLES_UPGRADE_COST := 50
const ICE_PULSE_OATH_COST := 60
const ICE_PULSE_OATH_FLAG := "oath_ice_pulse_purchased"

const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Leaf := preload("res://scripts/ui/OutfitterLeaf.gd")
const Slots := preload("res://autoload/EquipmentManager.gd").Slot
const OATH := -1
const OFFERS := {
	Slots.HELMET: ["头盔","碰撞减伤 30% · 击退减半",HELMET_COST],
	Slots.SUIT: ["高级雪服","抵御严寒",SUIT_COST],
	Slots.SNOWBOARD: ["疾滑双板","极速 +150",SNOWBOARD_COST],
	Slots.GOGGLES: ["雪镜 II","照明 · 攻击范围 +20%",GOGGLES_UPGRADE_COST],
	OATH: ["冰脉刃","有雪势时近战 +10%",ICE_PULSE_OATH_COST],
}
@onready var shop_panel: Leaf = $ShopCanvas/ShopPanel
var _player_nearby := false
var _open := false
var _shelf: Array = []

func _ready() -> void:
	add_to_group("shop")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	var craft := shop_role == ROLE_WORKSHOP
	_shelf = [Slots.HELMET,Slots.SUIT,Slots.SNOWBOARD,Slots.GOGGLES] if craft else [Slots.HELMET,OATH]
	shop_panel.prepare(shop_name,craft,_toggle_shop)
	for id: int in _shelf:
		var stock: Array = OFFERS[id]
		var icon := Leaf.Book.pin("ice_pulse_blade") if id == OATH else EquipmentManager.gear_icon(id)
		shop_panel.offer(stock[0],stock[1],icon,stock[2],_purchase.bind(id))
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius)
	GameManager.gold_changed.connect(_refresh_ui)
	KeybindManager.prompt_changed.connect(_refresh_input_hints)
	_refresh_input_hints()
	_refresh_player_presence.call_deferred()

func _process(_delta: float) -> void:
	_refresh_player_presence()

func can_focus() -> bool:
	return _player_nearby and not _open

func has_open_panel() -> bool:
	return _open

func use_focused() -> void:
	_toggle_shop()

func _toggle_shop() -> void:
	if not _open and get_tree().paused: return
	_open = not _open
	shop_panel.visible = _open
	get_tree().paused = _open
	if _open:
		if not EquipmentManager.has_unlocked(Slots.SUIT) and not StoryLogManager.is_read("winter_pattern"):
			var samples: Array[String] = []
			for i in Relics.FABRIC.size():
				samples.append("%s　·　%s" % [Relics.GOODS[Relics.FABRIC[i]][1],Relics.CLUES[i]])
			StoryLogManager.record_entry("winter_pattern","风雪针样",
				"「哪儿最挡风？我总看他们把旧东西留在哪儿。」\n\n"+"\n".join(samples)+"\n\n工坊压缝　·　%d G" % SUIT_COST,
				shop_name, "商人手记")
		_refresh_ui()
	else:
		get_viewport().gui_release_focus()

func _refresh_input_hints() -> void:
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"), "交易" if shop_role == ROLE_MERCHANT else "整备"]

func _owned(id: int) -> bool:
	if id == OATH: return GameManager.has_story_flag(ICE_PULSE_OATH_FLAG)
	var level := 2 if id == Slots.GOGGLES else 1
	return int(EquipmentManager.equipment_level[id]) >= level

func _missing(id: int) -> String:
	match id:
		Slots.SUIT:
			var count := Relics.thread_count()
			if count != Relics.FABRIC.size(): return "衣料  %d / 3" % count
		Slots.GOGGLES:
			if not EquipmentManager.has_equipment(Slots.GOGGLES): return "缺雪镜"
			if not GameManager.has_goggles_part: return "缺镜片零件"
		OATH:
			if not GameManager.has_story_flag("boss1_defeated"): return "第一锁未解"
	return ""

func _refresh_ui(_amount: int = 0) -> void:
	if not _open: return
	for i in _shelf.size():
		var id: int = _shelf[i]
		shop_panel.update_offer(i,_missing(id),_owned(id))
	shop_panel.update_pattern()
	shop_panel.refresh_focus()

func _purchase(id: int, persist := true) -> bool:
	if id not in _shelf or _owned(id) or not _missing(id).is_empty(): return false
	var price: int = OFFERS[id][2]
	if GameManager.gold < price: return false
	if id == OATH:
		GameManager.set_story_flag(ICE_PULSE_OATH_FLAG,true)
		SnowOathManager.sync_progress_unlocks(true)
	else:
		if id == Slots.SUIT: GameManager.has_suit_fragment = false
		if id == Slots.GOGGLES: GameManager.has_goggles_part = false
		var level := 2 if id == Slots.GOGGLES else 1
		var is_new := int(EquipmentManager.unlocked_level.get(id,0)) < level
		EquipmentManager.equip(id,level)
		if is_new:
			var notice := NotificationManager.get_equipment_description(id,level)
			NotificationManager.record_entry(notice.name,notice.desc)
	# gold_changed redraws the shelf after both the item and its ingredients have changed.
	GameManager.add_gold(-price)
	PlaytestTelemetry.record_purchase(OFFERS[id][0],price)
	if persist: SaveSystem.save()
	return true

func purchase_ice_pulse_oath(persist_progress: bool = true) -> bool:
	return _purchase(OATH,persist_progress)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	if not is_inside_tree():
		return
	var player := _get_player()
	if player == null:
		_set_player_nearby(false)
		return
	var distance := global_position.distance_to(player.global_position)
	_set_player_nearby(distance <= interaction_radius)

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	if _player_nearby == is_nearby:
		return
	_player_nearby = is_nearby
	if _player_nearby:
		return
	if _open: _toggle_shop()

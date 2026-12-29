extends "res://scripts/systems/InteractionTarget.gd"

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var shop_name: String = "冰川营地·驮橇行商"
@export_enum("MERCHANT:0", "WORKSHOP:1") var shop_role: int = 0
@export var has_bench := false
@export var steel_stock := ""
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
const Reveal := preload("res://scripts/ui/GearReveal.gd")
const Bench := preload("res://scripts/ui/ArtisanBench.gd")
const Counter := preload("res://scripts/ui/SurveyCounter.gd")
const Leaf := preload("res://scripts/ui/OutfitterLeaf.gd")
const Slots := preload("res://autoload/EquipmentManager.gd").Slot
const OATH := -1
const IRON := -2
const IRON_NAME := "精炼霜铁"
const Notice := preload("res://autoload/NotificationManager.gd")
const OFFERS := {
	Slots.HELMET: ["巡山雪盔",Notice.HELMET_EFFECT,HELMET_COST],
	Slots.SUIT: ["星纹雪服","抵御严寒",SUIT_COST],
	Slots.SNOWBOARD: ["乘风双板","极速 +150",SNOWBOARD_COST],
	Slots.GOGGLES: ["照夜雪镜",Notice.LENS_EFFECT,GOGGLES_UPGRADE_COST],
	OATH: ["冰脉刃","有雪势时近战 +10%",ICE_PULSE_OATH_COST],
}
@onready var shop_panel: Leaf = $ShopCanvas/ShopPanel
@onready var keeper := preload("res://scripts/systems/PassFriends.gd").new()
var _player_nearby := false
var _open := false
var bench: Bench
var counter: Counter
var _shelf: Array = []

func _ready() -> void:
	add_to_group("shop")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	var craft := shop_role == ROLE_WORKSHOP
	keeper.stand(craft, true)
	keeper.position.x = -12 if craft else 35
	add_child(keeper)
	_shelf = [Slots.HELMET,Slots.SUIT,Slots.SNOWBOARD,Slots.GOGGLES] if craft else [Slots.HELMET,OATH]
	shop_panel.prepare(shop_name,craft,_toggle_shop,_open_bench if has_bench else Callable(),_open_rolls)
	for id: int in _shelf:
		var stock: Array = OFFERS[id]
		var icon := Leaf.Book.pin("ice_pulse_blade") if id == OATH else EquipmentManager.gear_icon(id)
		shop_panel.offer(stock[0],stock[1],icon,stock[2],_purchase.bind(id))
	if steel_stock in EquipmentManager.STEEL_STOCK:
		_shelf.append(IRON)
		shop_panel.offer(IRON_NAME, "锻剑用霜铁 ×1", Bench.Spread.iron_icon(),
			EquipmentManager.STEEL_STOCK[steel_stock], _purchase.bind(IRON))
	GameManager.gold_changed.connect(_refresh_ui)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius)
	prompt_label.text = ["交易","整备"][shop_role]
	_refresh_player_presence.call_deferred()

func _process(_delta: float) -> void:
	_refresh_player_presence()

func can_focus() -> bool:
	return _player_nearby and not _open

func has_open_panel() -> bool:
	return _open

func _open_rolls() -> void:
	if not shop_panel.visible or Reveal.active(get_tree()):
		return
	shop_panel.fold_pattern()
	shop_panel.hide()
	if not counter:
		counter = Counter.new()
		$ShopCanvas.add_child(counter)
		counter.prepare(_leave_rolls, shop_name, shop_role == ROLE_WORKSHOP)
	counter.open()

func _leave_rolls() -> void:
	counter.hide()
	shop_panel.show()
	_refresh_ui()
	shop_panel.rolls.grab_focus()

func _open_bench() -> void:
	if not _open or not has_bench or Reveal.active(get_tree()):
		return
	shop_panel.hide()
	if bench == null:
		bench = Bench.new()
		bench.name = "Artisan"
		$ShopCanvas.add_child(bench)
		bench.closed.connect(_leave_bench)
	bench.open()

func _leave_bench() -> void:
	bench.hide()
	shop_panel.show()
	_refresh_ui()
	shop_panel.refit.grab_focus()

func use_focused() -> void:
	if _open and counter and counter.visible:
		_leave_rolls()
		return
	if _open and bench and bench.visible:
		bench.back()
		return
	if _open and shop_panel.fold_pattern():
		return
	_toggle_shop()

func _toggle_shop() -> void:
	if not _open and get_tree().paused: return
	_open = not _open
	shop_panel.visible = _open
	get_tree().paused = _open
	if _open:
		shop_panel.fold_pattern()
		if not StoryLogManager.is_read("winter_pattern"):
			StoryLogManager.record_entry("winter_pattern", "风雪针样", Relics.PATTERN_TEXT, shop_name, "商人手记")
		_refresh_ui()
	else:
		if bench: bench.hide()
		if counter: counter.hide()
		get_viewport().gui_release_focus()

func _owned(id: int) -> bool:
	if id == IRON: return GameManager.has_story_flag(steel_stock)
	if id == OATH: return GameManager.has_story_flag(ICE_PULSE_OATH_FLAG)
	var level := 2 if id == Slots.GOGGLES else 1
	return int(EquipmentManager.equipment_level[id]) >= level

func _available(id: int) -> bool:
	match id:
		IRON:
			return EquipmentManager.temper_limit() > 0 and EquipmentManager.parts_available(Slots.SWORD) < EquipmentManager.steel_needed()
		Slots.SUIT: return GameManager.has_suit_fragment and Relics.thread_count() == Relics.FABRIC.size()
		Slots.GOGGLES: return EquipmentManager.has_equipment(Slots.GOGGLES) and GameManager.has_goggles_part
		OATH: return GameManager.has_story_flag("boss1_defeated")
	return true

func _refresh_ui(_amount: int = 0) -> void:
	if not _open: return
	for i in _shelf.size():
		var id: int = _shelf[i]
		shop_panel.update_offer(i,_available(id),_owned(id),id == IRON)
	shop_panel.update_pattern()
	shop_panel.refresh_focus()

func _purchase(id: int, persist := true) -> bool:
	if is_inside_tree() and Reveal.active(get_tree()): return false
	if id not in _shelf or _owned(id) or not _available(id): return false
	var price: int = EquipmentManager.STEEL_STOCK[steel_stock] if id == IRON else OFFERS[id][2]
	if GameManager.gold < price: return false
	var gain := ""
	if id == IRON:
		GameManager.set_story_flag(steel_stock)
		SoundManager.play_pickup()
		NotificationManager.show_item_acquired(IRON_NAME, "", "霜铁 +1", Bench.Spread.iron_icon())
	elif id == OATH:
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
			gain = notice.desc
	# gold_changed redraws the shelf after both the item and its ingredients have changed.
	GameManager.add_gold(-price)
	PlaytestTelemetry.record_purchase(IRON_NAME if id == IRON else OFFERS[id][0],price)
	if persist: SaveSystem.save()
	if _open and not gain.is_empty():
		Reveal.play(self, id, OFFERS[id][0], gain)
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
	var player := SceneManager.current_rider()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(within_reach(player, interaction_radius))

func _set_player_nearby(is_nearby: bool) -> void:
	if _player_nearby == is_nearby:
		return
	_player_nearby = is_nearby
	if _player_nearby:
		keeper.acknowledge()
		return
	if _open: _toggle_shop()

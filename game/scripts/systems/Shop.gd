extends Area2D
# Shop — 商人/铁匠 NPC
# 玩家进入范围后显示 [F] 提示，按 F 开/关购买面板

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var shop_name: String = "冰川迷宫·铁匠商人"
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

@onready var prompt_label: Label  = $PromptLabel
@onready var shop_panel: Panel    = $ShopCanvas/ShopPanel
@onready var gold_label: Label    = $ShopCanvas/ShopPanel/VBox/GoldRow/GoldAmount
@onready var title_label: Label   = $ShopCanvas/ShopPanel/VBox/Title
@onready var close_tip: Label     = $ShopCanvas/ShopPanel/VBox/CloseTip

@onready var btn_helmet:  Button  = $ShopCanvas/ShopPanel/VBox/HelmetRow/BuyBtn
@onready var lbl_helmet:  Label   = $ShopCanvas/ShopPanel/VBox/HelmetRow/StatusLbl
@onready var btn_suit:    Button  = $ShopCanvas/ShopPanel/VBox/SuitRow/BuyBtn
@onready var lbl_suit:    Label   = $ShopCanvas/ShopPanel/VBox/SuitRow/StatusLbl
@onready var btn_board:   Button  = $ShopCanvas/ShopPanel/VBox/BoardRow/BuyBtn
@onready var lbl_board:   Label   = $ShopCanvas/ShopPanel/VBox/BoardRow/StatusLbl
@onready var btn_goggles: Button  = $ShopCanvas/ShopPanel/VBox/GogglesRow/BuyBtn
@onready var lbl_goggles: Label   = $ShopCanvas/ShopPanel/VBox/GogglesRow/StatusLbl

var _player_nearby: bool = false
var _open: bool = false
var _beacon_time: float = 0.0
var _oath_row: HBoxContainer = null
var _oath_status: Label = null
var _oath_buy_button: Button = null

func _ready() -> void:
	add_to_group("shop")
	# 只感知玩家 (layer 2)
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	prompt_label.visible = false
	shop_panel.visible   = false
	prompt_label.position = Vector2(-76.0, -94.0)
	prompt_label.size = Vector2(152.0, 28.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = "⚒  " + shop_name
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius)
	_INTERACTION_VISUALS.ensure_beacon(self, "ShopBeacon", Color(1.0, 0.76, 0.22, 0.92), 42.0, -78.0, 18)
	GameManager.gold_changed.connect(_refresh_ui)
	KeybindManager.bindings_changed.connect(_refresh_input_hints)
	_refresh_input_hints()
	_ensure_oath_shop_row()
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "ShopBeacon", _beacon_time)
	_refresh_player_presence()
	# 用 Input 轮询，绕过 CanvasLayer GUI 对事件的拦截
	if Input.is_action_just_pressed("interact") and _player_nearby:
		_toggle_shop()
	elif Input.is_action_just_pressed("ui_cancel") and _open:
		_toggle_shop()

func _toggle_shop() -> void:
	_open = not _open
	shop_panel.visible = _open
	prompt_label.visible = _player_nearby and not _open
	if _open:
		_refresh_ui()

func _refresh_input_hints() -> void:
	prompt_label.text = "[%s] 购物" % KeybindManager.get_combined_display_text("interact")
	close_tip.text = "[ %s ] 开/关   [ %s ] 关闭" % [
		KeybindManager.get_combined_display_text("interact"),
		KeybindManager.get_combined_display_text("ui_cancel")
	]

# _dummy 用于兼容 gold_changed(amount: int) 信号签名
func _refresh_ui(_dummy: int = 0) -> void:
	gold_label.text = "%d G" % GameManager.gold
	_refresh_oath_shop_row()

	# ── 头盔 ─────────────────────────────────────────────
	var h_has := EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET)
	if h_has:
		lbl_helmet.text  = "✓ 已持有"
		btn_helmet.disabled = true
	elif GameManager.gold < HELMET_COST:
		lbl_helmet.text  = "%d G  （金币不足）" % HELMET_COST
		btn_helmet.disabled = true
	else:
		lbl_helmet.text  = "%d G" % HELMET_COST
		btn_helmet.disabled = false

	if shop_role == ROLE_MERCHANT:
		lbl_suit.text = "需去工坊合成雪服"
		btn_suit.disabled = true
		lbl_board.text = "商人不升级雪板"
		btn_board.disabled = true
		lbl_goggles.text = "商人不升级雪镜"
		btn_goggles.disabled = true
		return

	# ── 高级雪服 + 雪服碎片 ──────────────────────────────
	var s_has := EquipmentManager.has_equipment(EquipmentManager.Slot.SUIT)
	if s_has:
		lbl_suit.text  = "✓ 已合成"
		btn_suit.disabled = true
	elif not GameManager.has_suit_fragment:
		lbl_suit.text  = "%d G  （需击败Boss1获得碎片）" % SUIT_COST
		btn_suit.disabled = true
	elif GameManager.gold < SUIT_COST:
		lbl_suit.text  = "%d G  （金币不足）" % SUIT_COST
		btn_suit.disabled = true
	else:
		lbl_suit.text  = "%d G  + 雪服碎片 ✓" % SUIT_COST
		btn_suit.disabled = false

	# ── 升级雪板 ──────────────────────────────────────────
	var b_has := EquipmentManager.has_equipment(EquipmentManager.Slot.SNOWBOARD)
	if b_has:
		lbl_board.text  = "✓ 已升级"
		btn_board.disabled = true
	elif GameManager.gold < SNOWBOARD_COST:
		lbl_board.text  = "%d G  （金币不足）" % SNOWBOARD_COST
		btn_board.disabled = true
	else:
		lbl_board.text  = "%d G" % SNOWBOARD_COST
		btn_board.disabled = false

	# ── 雪镜二级 + 升级零件 ───────────────────────────────
	var g_lv: int = int(EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES])
	if g_lv >= 2:
		lbl_goggles.text  = "✓ 已升级"
		btn_goggles.disabled = true
	elif g_lv < 1:
		lbl_goggles.text  = "%d G  （需先获得雪镜）" % GOGGLES_UPGRADE_COST
		btn_goggles.disabled = true
	elif not GameManager.has_goggles_part:
		lbl_goggles.text  = "%d G  （需击败Boss2获得零件）" % GOGGLES_UPGRADE_COST
		btn_goggles.disabled = true
	elif GameManager.gold < GOGGLES_UPGRADE_COST:
		lbl_goggles.text  = "%d G  （金币不足）" % GOGGLES_UPGRADE_COST
		btn_goggles.disabled = true
	else:
		lbl_goggles.text  = "%d G  + 升级零件 ✓" % GOGGLES_UPGRADE_COST
		btn_goggles.disabled = false

# ── 购买回调 ─────────────────────────────────────────────────
func _on_buy_helmet() -> void:
	if EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET) or GameManager.gold < HELMET_COST:
		return
	GameManager.add_gold(-HELMET_COST)
	var unlocked_level: int = int(EquipmentManager.unlocked_level.get(EquipmentManager.Slot.HELMET, 0))
	EquipmentManager.equip(EquipmentManager.Slot.HELMET, 1)
	# 首次购买时显示介绍
	if unlocked_level < 1:
		var notif: Dictionary = NotificationManager.get_equipment_description(EquipmentManager.Slot.HELMET, 1)
		NotificationManager.show_item_acquired(notif["name"], notif["desc"])
	PlaytestTelemetry.record_purchase("头盔", HELMET_COST)
	_refresh_ui()

func _on_buy_suit() -> void:
	if not GameManager.has_suit_fragment or GameManager.gold < SUIT_COST:
		return
	GameManager.add_gold(-SUIT_COST)
	GameManager.has_suit_fragment = false
	var unlocked_level: int = int(EquipmentManager.unlocked_level.get(EquipmentManager.Slot.SUIT, 0))
	EquipmentManager.equip(EquipmentManager.Slot.SUIT, 1)
	if unlocked_level < 1:
		var notif: Dictionary = NotificationManager.get_equipment_description(EquipmentManager.Slot.SUIT, 1)
		NotificationManager.show_item_acquired(notif["name"], notif["desc"])
	PlaytestTelemetry.record_purchase("高级雪服", SUIT_COST)
	_refresh_ui()

func _on_buy_board() -> void:
	if EquipmentManager.has_equipment(EquipmentManager.Slot.SNOWBOARD) or GameManager.gold < SNOWBOARD_COST:
		return
	GameManager.add_gold(-SNOWBOARD_COST)
	var unlocked_level: int = int(EquipmentManager.unlocked_level.get(EquipmentManager.Slot.SNOWBOARD, 0))
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	if unlocked_level < 1:
		var notif: Dictionary = NotificationManager.get_equipment_description(EquipmentManager.Slot.SNOWBOARD, 1)
		NotificationManager.show_item_acquired(notif["name"], notif["desc"])
	PlaytestTelemetry.record_purchase("升级雪板", SNOWBOARD_COST)
	_refresh_ui()

func _on_buy_goggles() -> void:
	var g_lv: int = int(EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES])
	if g_lv < 1 or not GameManager.has_goggles_part or GameManager.gold < GOGGLES_UPGRADE_COST:
		return
	GameManager.add_gold(-GOGGLES_UPGRADE_COST)
	GameManager.has_goggles_part = false
	var unlocked_level: int = int(EquipmentManager.unlocked_level.get(EquipmentManager.Slot.GOGGLES, 0))
	EquipmentManager.upgrade(EquipmentManager.Slot.GOGGLES)
	if unlocked_level < 2:
		var notif: Dictionary = NotificationManager.get_equipment_description(EquipmentManager.Slot.GOGGLES, 2)
		NotificationManager.show_item_acquired(notif["name"], notif["desc"])
	PlaytestTelemetry.record_purchase("雪镜 Lv.2", GOGGLES_UPGRADE_COST)
	_refresh_ui()

func purchase_ice_pulse_oath(persist_progress: bool = true) -> bool:
	if shop_role != ROLE_MERCHANT or not GameManager.has_story_flag("boss1_defeated") \
			or GameManager.has_story_flag(ICE_PULSE_OATH_FLAG) \
			or GameManager.gold < ICE_PULSE_OATH_COST:
		return false
	GameManager.add_gold(-ICE_PULSE_OATH_COST)
	GameManager.set_story_flag(ICE_PULSE_OATH_FLAG, true)
	SnowOathManager.sync_progress_unlocks(true)
	PlaytestTelemetry.record_purchase("雪誓徽记·冰脉刃", ICE_PULSE_OATH_COST)
	if persist_progress:
		SaveSystem.save()
	_refresh_ui()
	return true

func _ensure_oath_shop_row() -> void:
	if shop_role != ROLE_MERCHANT or _oath_row != null:
		return
	var rows := close_tip.get_parent() as VBoxContainer
	if rows == null:
		return
	_oath_row = HBoxContainer.new()
	_oath_row.name = "IcePulseOathRow"
	_oath_row.custom_minimum_size = Vector2(0, 38)
	_oath_row.add_theme_constant_override("separation", 10)
	var name_label := Label.new()
	name_label.text = "冰脉刃"
	name_label.custom_minimum_size = Vector2(120, 32)
	name_label.add_theme_font_size_override("font_size", 15)
	var ui_font := SceneManager.get_ui_font()
	if ui_font != null:
		name_label.add_theme_font_override("font", ui_font)
	_oath_row.add_child(name_label)
	_oath_status = Label.new()
	_oath_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_oath_status.add_theme_font_size_override("font_size", 13)
	if ui_font != null:
		_oath_status.add_theme_font_override("font", ui_font)
	_oath_row.add_child(_oath_status)
	_oath_buy_button = Button.new()
	_oath_buy_button.text = "购买"
	_oath_buy_button.custom_minimum_size = Vector2(76, 32)
	_oath_buy_button.add_theme_font_size_override("font_size", 14)
	if ui_font != null:
		_oath_buy_button.add_theme_font_override("font", ui_font)
	_oath_buy_button.pressed.connect(func(): purchase_ice_pulse_oath())
	_oath_row.add_child(_oath_buy_button)
	rows.add_child(_oath_row)
	rows.move_child(_oath_row, close_tip.get_index())
	_refresh_oath_shop_row()

func _refresh_oath_shop_row() -> void:
	if _oath_row == null:
		return
	if GameManager.has_story_flag(ICE_PULSE_OATH_FLAG):
		_oath_status.text = "✓ 已获得"
		_oath_buy_button.disabled = true
	elif not GameManager.has_story_flag("boss1_defeated"):
		_oath_status.text = "击败第一守锁者后解锁"
		_oath_buy_button.disabled = true
	elif GameManager.gold < ICE_PULSE_OATH_COST:
		_oath_status.text = "%d G（金币不足）" % ICE_PULSE_OATH_COST
		_oath_buy_button.disabled = true
	else:
		_oath_status.text = "%d G" % ICE_PULSE_OATH_COST
		_oath_buy_button.disabled = false

# ── 范围检测 ─────────────────────────────────────────────────
func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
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
		prompt_label.visible = _player_nearby and not _open
		return
	_player_nearby = is_nearby
	prompt_label.visible = _player_nearby and not _open
	if _player_nearby:
		return
	_open = false
	shop_panel.visible = false

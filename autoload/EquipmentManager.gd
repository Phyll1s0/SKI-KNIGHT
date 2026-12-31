extends Node
# EquipmentManager — Autoload
# 管理所有装备的持有状态和效果加成

const SLOT_NAMES := {Slot.HELMET: "雪盔", Slot.GOGGLES: "雪镜", Slot.SNOWBOARD: "双板", Slot.SUIT: "雪服", Slot.SWORD: "巡山剑"}

# ── 装备槽枚举 ────────────────────────────────────────────
enum Slot { HELMET, GOGGLES, SNOWBOARD, SUIT, SWORD }
const KIT_ORDER: Array[Slot] = [Slot.SNOWBOARD, Slot.HELMET, Slot.GOGGLES, Slot.SUIT, Slot.SWORD]
const FIRST_GOGGLES := "旧雪镜"
const PINE_WAX := "post_pine_wax"

# The sword is always carried. Only its temper is saved, never a droppable item.
const TEMPER_FEES := [60, 140, 240, 360]
const TEMPER_DAMAGE := 2
const KEEPER_FLAGS := ["boss1_defeated", "boss2_defeated", "boss3_defeated"]
const STEEL := "霜铁"
const CROSSINGS := ["forest_post_passed", "rime_works_passed", "wind_abbey_passed",
	"chime_fault_passed", "moon_traverse_passed"]
const SIDE_KEEPERS := ["kiln_bell_quiet", "fog_hat_clear", "cloister_sail_furled",
	"bone_scale_still", "dusk_glass_clear"]
const STEEL_STOCK := {"glacier_steel_bought": 320, "wind_steel_bought": 380}

# Each opened cache supplies one part. Deriving stock from the existing flags
# also credits old saves, without giving out the gold or trail reward twice.
const REFITS := {
	Slot.SNOWBOARD: {"id":"wax", "part":"松脂蜡", "stat":"转向辅助",
		"sources":{"hidden_cache_training_peak":"试板坡顶", "hidden_cache_entry_valley_upper":"旧索架",
			"twin_lamp_well":"灯芯井", "twin_fold_closet":"叠帆间", "twin_hammer_crypt":"封炉配重窖",
			"twin_stop_box":"哑管暗箱", "twin_shadow_box":"背月箱"}},
	Slot.HELMET: {"id":"felt", "part":"暖帽绒", "stat":"击退减免", "step":10,
		"sources":{"hidden_cache_glacier_lock":"第一锁门上方", "hidden_cache_watchtower":"哨塔夹层"}},
	Slot.GOGGLES: {"id":"lens", "part":"透晶片", "stat":"攻击距离", "step":5,
		"sources":{"hidden_cache_glacier_archive":"第一锁测绘箱", "well_prism_part":"三晶天井"}},
	Slot.SUIT: {"id":"lining", "part":"织银衬", "stat":"受击减伤", "step":1,
		"sources":{"well_vane_part":"帆轴天窗", "well_lune_part":"月弧天台"}},
}
const BOARD_REFITS := [
	{"wax":1, "fee":0, "bonus":15, "cut":2, "rush":3},
	{"wax":1, "fee":0, "bonus":30, "cut":4, "rush":6},
	{"wax":2, "fee":90, "bonus":38, "cut":6, "rush":9},
	{"wax":3, "fee":150, "bonus":45, "cut":8, "rush":12},
]
const BASE_SKI_SPEED := 580

# Permanent fittings follow their host gear. No mutable stat to stack on reload.
const FITTINGS := {
	Slot.SNOWBOARD: {"flag":"workshop_vane", "label":"帆骨尾翼", "effect":"空中转向 +20%"},
	Slot.HELMET: {"flag":"workshop_prism", "label":"水轮悬衬", "effect":"剩余击退 −20%"},
	Slot.GOGGLES: {"flag":"workshop_lune", "label":"校星镜片", "effect":"攻击加成 +10%"},
}

func fitted(slot: Slot) -> bool:
	return FITTINGS.has(slot) and refit_equipped(slot) and GameManager.has_story_flag(FITTINGS[slot].flag)

func steering_multiplier() -> float:
	return 1.2 if fitted(Slot.SNOWBOARD) else 1.0

func runner_drag(rank := refit_rank(Slot.SNOWBOARD)) -> float:
	return 1.0 - 0.15 * rank

func thaw_seconds(rank := refit_rank(Slot.SUIT)) -> float:
	return [0.65, 0.35, 0.0][rank] if has_equipment(Slot.SUIT) else 1.0

func reading_range(rank := refit_rank(Slot.GOGGLES)) -> float:
	return 160.0 + 100.0 * rank if has_equipment(Slot.GOGGLES) else 0.0

func gear_name(slot: Slot) -> String:
	if slot == Slot.HELMET and has_equipment(slot):
		return "巡山雪盔"
	if slot == Slot.SNOWBOARD:
		return "乘风双板" if has_equipment(slot) else "初行双板"
	if slot == Slot.GOGGLES:
		return "照夜雪镜" if has_lighting() else FIRST_GOGGLES
	if slot == Slot.SUIT and is_cold_proof():
		return "星纹雪服"
	return SLOT_NAMES[slot]

func gear_icon(slot: Slot) -> AtlasTexture:
	if slot == Slot.SWORD:
		const Folio := preload("res://scripts/ui/FieldFolio.gd")
		return Folio.icon(Folio.STEEL)
	var icon := AtlasTexture.new()
	icon.filter_clip = true
	if slot == Slot.SNOWBOARD:
		const Art := preload("res://scripts/systems/TrailHardware.gd")
		icon.atlas = load(Art.KEEPSAKES)
		icon.region = Art.REGIONS[Art.Part.SKIS]
		# Keep the paired skis upright in square slots and on the snow.
		var pad := icon.region.size.y - icon.region.size.x
		icon.margin = Rect2(pad * 0.5, 0, pad, 0)
		return icon
	icon.atlas = load("res://assets/sprites/equipment/alpine_kit.png")
	var cell := icon.atlas.get_size() * 0.5
	var origin: Vector2 = {
		Slot.HELMET: Vector2.RIGHT,
		Slot.GOGGLES: Vector2.DOWN, Slot.SUIT: Vector2.ONE
	}[slot]
	icon.region = Rect2(cell * origin, cell)
	return icon

func part_for_cache(cache_id: String) -> String:
	for recipe: Dictionary in REFITS.values():
		if cache_id in recipe.sources:
			return recipe.part
	return ""

func refit_id(slot: Slot) -> String:
	return "sword" if slot == Slot.SWORD else REFITS[slot].id

func _refit_flag(slot: Slot, rank: int) -> String:
	return "refit_%s_%d" % [refit_id(slot), rank]

func refit_limit(slot: Slot) -> int:
	if slot == Slot.SWORD:
		return TEMPER_FEES.size()
	return BOARD_REFITS.size() if slot == Slot.SNOWBOARD else 2

func refit_rank(slot: Slot, flags: Dictionary = GameManager.story_flags) -> int:
	for rank in range(refit_limit(slot), 0, -1):
		if flags.get(_refit_flag(slot, rank), false):
			return rank
	return 0

func _ready() -> void:
	GameManager.story_flag_changed.connect(_on_steel_found)

func _on_steel_found(flag: String, value: bool) -> void:
	if not value or (flag not in CROSSINGS and flag not in KEEPER_FLAGS and flag not in SIDE_KEEPERS):
		return
	if _steel_balance() <= steel_needed():
		NotificationManager.show_cache_acquired("frost_iron", STEEL)

# Old gold-only tempers have a rank but no debit. Never charge them retroactively.
func _steel_balance() -> int:
	var amount := 0
	for sources in [CROSSINGS, KEEPER_FLAGS, SIDE_KEEPERS, STEEL_STOCK]:
		for flag in sources:
			if GameManager.has_story_flag(flag):
				amount += 1
	for rank in range(1, refit_rank(Slot.SWORD) + 1):
		if GameManager.has_story_flag("spent_steel_%d" % rank):
			amount -= rank
	return amount

func steel_needed() -> int:
	# Cap the stack at the sum of unmade tempers, not just the next pass.
	var need := 0
	for rank in range(refit_rank(Slot.SWORD) + 1, refit_limit(Slot.SWORD) + 1):
		need += rank
	return need

func parts_available(slot: Slot) -> int:
	if slot == Slot.SWORD:
		return clampi(_steel_balance(), 0, steel_needed())
	var count := 0
	for source: String in REFITS[slot].sources:
		if GameManager.has_story_flag(source):
			count += 1
	var rank := refit_rank(slot)
	if slot == Slot.SNOWBOARD:
		for i in rank:
			count -= int(BOARD_REFITS[i].wax)
	else:
		count -= rank
	return maxi(0, count)

func parts_required(slot: Slot) -> int:
	var rank := refit_rank(slot)
	if rank >= refit_limit(slot):
		return 0
	if slot == Slot.SWORD:
		return rank + 1 if rank < temper_limit() else 0
	return BOARD_REFITS[rank].wax if slot == Slot.SNOWBOARD else 1

func temper_limit() -> int:
	for i in range(KEEPER_FLAGS.size() - 1, -1, -1):
		if GameManager.has_story_flag(KEEPER_FLAGS[i]):
			return i + 2
	return int(GameManager.has_story_flag("forest_post_passed") or GameManager.has_story_flag("kiln_bell_quiet"))

func refit_equipped(slot: Slot) -> bool:
	if slot == Slot.SWORD:
		return temper_limit() > 0 or refit_rank(slot) > 0
	return slot == Slot.SNOWBOARD or has_equipment(slot)

# The starter pair is always worn, even before the first purchase.
func worn_slots() -> Array[Slot]:
	var worn: Array[Slot] = []
	for slot: Slot in KIT_ORDER:
		if refit_equipped(slot):
			worn.append(slot)
	return worn

func refit_effect(slot: Slot) -> String:
	var value := refit_bonus(slot)
	if slot == Slot.SWORD:
		return "+%d" % value if value else ""
	if slot == Slot.HELMET:
		value = roundi(100 * (1.0 - knockback_received_multiplier()))
	elif slot == Slot.GOGGLES:
		value = roundi(100 * attack_range_bonus())
	if value == 0:
		return ""
	return "+%d%s" % [value, "" if slot == Slot.SUIT else "%"]

func can_refit(slot: Slot) -> bool:
	var need := parts_required(slot)
	return refit_equipped(slot) and need > 0 and parts_available(slot) >= need

func refit_fee(slot: Slot) -> int:
	if slot == Slot.SWORD:
		return TEMPER_FEES[refit_rank(slot)] if parts_required(slot) else 0
	if slot == Slot.SNOWBOARD:
		var rank := refit_rank(slot)
		return BOARD_REFITS[rank].fee if rank < BOARD_REFITS.size() else 0
	if refit_rank(slot) != 1:
		return 0
	return {Slot.GOGGLES: 80, Slot.SUIT: 105}.get(slot, 0)

func refit(slot: Slot) -> bool:
	var fee := refit_fee(slot)
	if not can_refit(slot) or GameManager.gold < fee:
		return false
	if fee > 0:
		GameManager.add_gold(-fee)
	var rank := refit_rank(slot) + 1
	if slot == Slot.SWORD:
		GameManager.set_story_flag("spent_steel_%d" % rank)
	GameManager.set_story_flag(_refit_flag(slot, rank))
	equipment_changed.emit(slot, rank if slot == Slot.SWORD else equipment_level[slot])
	SaveSystem.save()
	return true

func standing_cut() -> int:
	return roundi(GameManager.player_attack * (1.0 + attack_damage_bonus())) + refit_bonus(Slot.SWORD)

func board_cut(tier: int, rank := refit_rank(Slot.SNOWBOARD)) -> int:
	if tier < 1 or rank == 0:
		return 0
	return BOARD_REFITS[rank - 1].rush if tier >= 2 else BOARD_REFITS[rank - 1].cut

func board_cut_text(rank := refit_rank(Slot.SNOWBOARD)) -> String:
	return "+%d / +%d" % [board_cut(1, rank), board_cut(2, rank)]

func refit_bonus(slot: Slot) -> int:
	var rank := refit_rank(slot)
	if slot == Slot.SWORD:
		return rank * TEMPER_DAMAGE
	if rank == 0 or not refit_equipped(slot):
		return 0
	return BOARD_REFITS[rank - 1].bonus if slot == Slot.SNOWBOARD else rank * int(REFITS[slot].step)

# 每件装备的等级（0 = 未持有，1 = 基础，2 = 升级版）
var equipment_level: Dictionary = {
	Slot.HELMET:    0,
	Slot.GOGGLES:   0,
	Slot.SNOWBOARD: 0,   # 0=普通雪板(内置), 1=升级雪板
	Slot.SUIT:      0,
}

var unlocked_level: Dictionary = {
	Slot.HELMET:    0,
	Slot.GOGGLES:   0,
	Slot.SNOWBOARD: 0,
	Slot.SUIT:      0,
}

# ── 信号 ──────────────────────────────────────────────────
signal equipment_changed(slot: int, level: int)

# A starting item, not a pickup. Some older saves only record a lost pair
# in the drop list, before the separate unlock ledger existed.
func ensure_departure_goggles() -> void:
	if has_equipment(Slot.GOGGLES) or has_unlocked(Slot.GOGGLES):
		return
	for drop in GameManager.pending_equipment_drops:
		if drop.get("slot") == Slot.GOGGLES:
			return
	equipment_level[Slot.GOGGLES] = 1
	unlocked_level[Slot.GOGGLES] = 1

# ── 获取装备 ───────────────────────────────────────────────
func equip(slot: Slot, level: int = 1) -> void:
	if slot == Slot.SWORD: return
	equipment_level[slot] = level
	unlocked_level[slot] = max(unlocked_level.get(slot, 0), level)
	equipment_changed.emit(slot, level)

func unequip(slot: Slot) -> void:
	if slot == Slot.SWORD: return
	equipment_level[slot] = 0
	equipment_changed.emit(slot, 0)

func upgrade(slot: Slot) -> void:
	if slot == Slot.SWORD: return
	equipment_level[slot] += 1
	unlocked_level[slot] = max(unlocked_level.get(slot, 0), equipment_level[slot])
	equipment_changed.emit(slot, equipment_level[slot])

func has_equipment(slot: Slot, min_level: int = 1) -> bool:
	if slot == Slot.SWORD: return refit_rank(slot) >= min_level
	return equipment_level[slot] >= min_level

func has_unlocked(slot: Slot, min_level: int = 1) -> bool:
	if slot == Slot.SWORD: return has_equipment(slot, min_level)
	return unlocked_level.get(slot, 0) >= min_level



func get_label_text(slot: Slot, level: int) -> String:
	var base: String = SLOT_NAMES.get(slot, "装备")
	return "%s Lv.%d" % [base, max(level, 1)]

func get_equipped_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for slot: Slot in [Slot.HELMET, Slot.GOGGLES, Slot.SNOWBOARD, Slot.SUIT]:
		var level: int = equipment_level.get(slot, 0)
		if level > 0:
			items.append({
				"slot": slot,
				"level": level,
				"label_text": get_label_text(slot, level)
			})
	return items

# ── 装备效果查询（供 Player / 地图使用）────────────────────

# 头盔：冲撞伤害加成倍率（基础1.0）
func collision_damage_mult() -> float:
	match equipment_level[Slot.HELMET]:
		1: return 1.5
		_: return 1.0

# 头盔：减少碰撞/冲撞类受伤
func collision_damage_reduction() -> float:
	match equipment_level[Slot.HELMET]:
		1: return 0.30
		_: return 0.0

# 头盔：减少受击时的横向击退速度
func knockback_received_multiplier() -> float:
	if not has_equipment(Slot.HELMET):
		return 1.0
	var bonus := refit_bonus(Slot.HELMET)
	return (0.5 - bonus * 0.01) * (0.8 if fitted(Slot.HELMET) else 1.0)

# 头盔：减少坠落伤害
func fall_damage_reduction() -> float:
	match equipment_level[Slot.HELMET]:
		1: return 0.30
		_: return 0.0

# 雪镜：攻击前向距离百分比加成
func attack_range_bonus() -> float:
	var bonus := refit_bonus(Slot.GOGGLES) * 0.01
	match equipment_level[Slot.GOGGLES]:
		1: return 0.10 + bonus
		2: return 0.20 + bonus
		_: return 0.0

# 雪镜：攻击伤害百分比加成
func attack_damage_bonus() -> float:
	var extra := 0.10 if fitted(Slot.GOGGLES) else 0.0
	match equipment_level[Slot.GOGGLES]:
		1: return 0.10 + extra
		2: return 0.30 + extra
		_: return 0.0

# 雪镜二级：提供照明（布尔值）
func has_lighting() -> bool:
	return equipment_level[Slot.GOGGLES] >= 2

# 升级雪板：最高速度加成
func max_speed_bonus() -> float:
	match equipment_level[Slot.SNOWBOARD]:
		1: return 150.0
		_: return 0.0

# The board page and the movement cap must include the very same earned bonuses.
func ski_speed() -> float:
	return BASE_SKI_SPEED + max_speed_bonus() + SkillManager.parallel_speed_bonus()

# 高级雪服：防寒（布尔值）
func is_cold_proof() -> bool:
	return equipment_level[Slot.SUIT] >= 1

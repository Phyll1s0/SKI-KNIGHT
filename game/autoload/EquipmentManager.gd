extends Node
# EquipmentManager — Autoload
# 管理所有装备的持有状态和效果加成

const EQUIPMENT_ICON_PATHS := {
	Slot.HELMET: {
		1: "res://assets/sprites/equipment/helmet.png",
		"label": "雪盔"
	},
	Slot.GOGGLES: {
		1: "res://assets/sprites/equipment/goggles_1.png",
		2: "res://assets/sprites/equipment/goggles_2.png",
		"label": "雪镜"
	},
	Slot.SNOWBOARD: {
		1: "res://assets/sprites/equipment/snowboard_upgrade.png",
		"label": "双板"
	},
	Slot.SUIT: {
		1: "res://assets/sprites/equipment/suit.png",
		"label": "雪服"
	}
}

# ── 装备槽枚举 ────────────────────────────────────────────
enum Slot { HELMET, GOGGLES, SNOWBOARD, SUIT }

# Each opened cache supplies one part. Deriving stock from the existing flags
# also credits old saves, without giving out the gold or trail reward twice.
const REFITS := {
	Slot.SNOWBOARD: {"id":"wax", "part":"松脂蜡", "stat":"转向辅助", "step":15,
		"sources":{"hidden_cache_training_peak":"试板坡顶", "hidden_cache_entry_valley_upper":"旧索架"}},
	Slot.HELMET: {"id":"felt", "part":"暖帽绒", "stat":"击退减免", "step":10,
		"sources":{"hidden_cache_glacier_lock":"第一锁门上方", "hidden_cache_watchtower":"哨塔夹层"}},
	Slot.GOGGLES: {"id":"lens", "part":"透晶片", "stat":"攻击距离", "step":5,
		"sources":{"hidden_cache_glacier_archive":"第一锁测绘箱", "well_prism_part":"三晶天井"}},
	Slot.SUIT: {"id":"lining", "part":"织银衬", "stat":"受击减伤", "step":1,
		"sources":{"well_vane_part":"帆轴天窗", "well_lune_part":"月弧天台"}},
}
const MAX_REFIT := 2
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

func gear_name(slot: Slot) -> String:
	if slot == Slot.HELMET and has_equipment(slot):
		return "巡山雪盔"
	if slot == Slot.SNOWBOARD:
		return "乘风双板" if has_equipment(slot) else "初行双板"
	if slot == Slot.GOGGLES and has_lighting():
		return "照夜雪镜"
	if slot == Slot.SUIT and is_cold_proof():
		return "星纹雪服"
	return EQUIPMENT_ICON_PATHS[slot].label

func gear_icon(slot: Slot) -> AtlasTexture:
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

func _refit_flag(slot: Slot, rank: int) -> String:
	return "refit_%s_%d" % [REFITS[slot].id, rank]

func refit_rank(slot: Slot, flags: Dictionary = GameManager.story_flags) -> int:
	for rank in range(MAX_REFIT, 0, -1):
		if flags.get(_refit_flag(slot, rank), false):
			return rank
	return 0

func parts_available(slot: Slot) -> int:
	var count := 0
	for source: String in REFITS[slot].sources:
		if GameManager.has_story_flag(source):
			count += 1
	return maxi(0, count - refit_rank(slot))

func refit_equipped(slot: Slot) -> bool:
	return slot == Slot.SNOWBOARD or has_equipment(slot)

# The starter pair is always worn, even before the first purchase.
func worn_slots() -> Array[Slot]:
	var worn: Array[Slot] = []
	for slot: Slot in REFITS:
		if refit_equipped(slot):
			worn.append(slot)
	return worn

func refit_effect(slot: Slot) -> String:
	var value := refit_bonus(slot)
	if slot == Slot.HELMET:
		value = roundi(100 * (1.0 - knockback_received_multiplier()))
	elif slot == Slot.GOGGLES:
		value = roundi(100 * attack_range_bonus())
	if value == 0:
		return ""
	return "+%d%s" % [value, "" if slot == Slot.SUIT else "%"]

func can_refit(slot: Slot) -> bool:
	return refit_equipped(slot) and refit_rank(slot) < MAX_REFIT and parts_available(slot) > 0

func refit_fee(slot: Slot) -> int:
	if refit_rank(slot) != 1:
		return 0
	return {Slot.GOGGLES: 80, Slot.SUIT: 105}.get(slot, 0)

func refit(slot: Slot) -> bool:
	var fee := refit_fee(slot)
	if not can_refit(slot) or GameManager.gold < fee:
		return false
	if fee > 0:
		GameManager.add_gold(-fee)
	GameManager.set_story_flag(_refit_flag(slot, refit_rank(slot) + 1))
	equipment_changed.emit(slot, equipment_level[slot])
	SaveSystem.save()
	return true

func refit_bonus(slot: Slot) -> int:
	return refit_rank(slot) * int(REFITS[slot].step) if refit_equipped(slot) else 0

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

# ── 获取装备 ───────────────────────────────────────────────
func equip(slot: Slot, level: int = 1) -> void:
	equipment_level[slot] = level
	unlocked_level[slot] = max(unlocked_level.get(slot, 0), level)
	equipment_changed.emit(slot, level)

func unequip(slot: Slot) -> void:
	equipment_level[slot] = 0
	equipment_changed.emit(slot, 0)

func upgrade(slot: Slot) -> void:
	equipment_level[slot] += 1
	unlocked_level[slot] = max(unlocked_level.get(slot, 0), equipment_level[slot])
	equipment_changed.emit(slot, equipment_level[slot])

func has_equipment(slot: Slot, min_level: int = 1) -> bool:
	return equipment_level[slot] >= min_level

func has_unlocked(slot: Slot, min_level: int = 1) -> bool:
	return unlocked_level.get(slot, 0) >= min_level

func get_icon_path(slot: Slot, level: int) -> String:
	var meta: Dictionary = EQUIPMENT_ICON_PATHS.get(slot, {})
	if slot == Slot.GOGGLES and level >= 2:
		return meta.get(2, meta.get(1, ""))
	return meta.get(1, "")

func get_label_text(slot: Slot, level: int) -> String:
	var base: String = EQUIPMENT_ICON_PATHS.get(slot, {}).get("label", "装备")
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

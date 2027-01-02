extends Node

const _GOLD_PICKUP_SCENE := preload("res://scenes/systems/GoldPickup.tscn")
const _GOLD_STACK_SIZE: int = 40
const _MAX_GOLD_STACKS: int = 5
const BASE_PLAYER_MAX_HP: int = 100
const BASE_PLAYER_ATTACK: int = 13
const HP_PER_LEVEL := 12
const FOOTHILL_CAP := 3
const SUMMIT_HP_PER_LEVEL := 9
const GUIDE_COMPASS := "rescue_flag_run_prize"
const HOME_COMPASS := "rescue_crown_run_prize"
const GUIDE_VITALITY := 12
const BOSS_HIT_HEAL_RATIO := 0.02
const FULL_BOSS_HIT_HEAL_RATIO := 0.03
const LEVEL_UP_HEAL_RATIO: float = 0.10

# ── Player persistent data ──────────────────────────────────
var player_max_hp: int = BASE_PLAYER_MAX_HP
var player_hp: int = BASE_PLAYER_MAX_HP
var player_exp: int = 0
var player_level: int = 1
var player_attack: int = BASE_PLAYER_ATTACK
# 最近激活的重生点（Vector2.ZERO 表示未指定）
var respawn_position: Vector2 = Vector2.ZERO
# 最近存档点所在的场景路径（空字符串表示未存档）
var respawn_scene: String = ""
# Unlocked abilities（兼容旧存档）
var has_double_jump: bool = false
var has_ice_blade: bool = false

# ── 进化系统 ───────────────────────────────────────────────
# evolution_count: 0=初始  1=打败boss1  2=打败boss2  3=打败boss3
# 对应等级上限: 3 / 5 / 7 / 10
var evolution_count: int = 0
const LEVEL_CAPS: Array[int] = [FOOTHILL_CAP, 5, 7, 10]

# ── 金币 & 道具碎片 ─────────────────────────────────────────
var gold: int = 0
var has_suit_fragment: bool = false   # Boss1（冰川雪豹）掉落，合成高级雪服需要
var has_goggles_part: bool = false    # Boss2（风门巫师）掉落，升级雪镜二级需要
var pending_equipment_drops: Array[Dictionary] = []
var death_retry_pending: bool = false
var story_flags: Dictionary = {}
var discovered_rooms: Dictionary = {}
# Logical room entry still drives checkpoints. Ink is earned separately by skiing.
const Rows := preload("res://scripts/systems/SurveyRows.gd")
const CHART_CELL := Vector2(96,72)
const AREA_NAMES := {
	"IntroCabin":"山脚小屋", "TestMap":"北岭山口", "GlacierMaze":"星霜冰川",
	"BlizzardHighlands":"折风高脊", "IceCave":"深井冰窟", "SnowyPeak":"雪冠绝顶",
	"ForestPost":"雪松邮路", "RimeWorks":"冰川引水", "WindAbbey":"风轮修院",
	"ChimeFault":"井下钟班", "MoonTraverse":"弦月台",
	"PackTraverse":"横山驮道", "NorthTraverse":"北壁冰脊", "EndingVillage":"山脚村庄",
}
var charted_tracks: Dictionary = {}
var atlas_goal := ""
var atlas_room := ""
var sighted_places: Dictionary = {}
var current_room_scene: String = ""
var current_room_id: String = ""
var current_room_name: String = ""
var developer_mode_enabled: bool = false
var developer_room_debug_visible: bool = false
var developer_status_message := ""
var developer_invulnerable := false
var rest_pacing_samples: Array[Dictionary] = []

# ── Signals ────────────────────────────────────────────────
signal hp_changed(current: int, maximum: int)
signal exp_changed(current: int, needed: int)
signal level_up(new_level: int)
signal gold_changed(amount: int)
signal evolved(evolution_count: int)
signal game_completed
signal story_flag_changed(flag_name: String, value: bool)
signal room_discovered(scene_path: String, room_id: String)
signal room_changed(scene_path: String, room_id: String, room_name: String)
signal destination_changed

# Cumulative thresholds. Unspent experience carries over between locks.
const EXP_TABLE: Array[int] = [0,300,850,1500,2250,3060,3930,4820,5760,6750,99999999]

func expected_max_hp_for_level(level: int) -> int:
	var early := clampi(level,1,FOOTHILL_CAP)-1
	var late := maxi(0,level-FOOTHILL_CAP)
	var bonus := GUIDE_VITALITY if has_story_flag(GUIDE_COMPASS) else 0
	return BASE_PLAYER_MAX_HP + early*HP_PER_LEVEL + late*SUMMIT_HP_PER_LEVEL + bonus

func expected_attack_for_level(level: int) -> int:
	return BASE_PLAYER_ATTACK + 2 * (clampi(level,1,LEVEL_CAPS.back())-1)

# ── HP management ──────────────────────────────────────────
func heal(amount: int) -> void:
	if amount > 0 and SnowOathManager.is_equipped("dusk_spring"):
		amount = roundi(amount * 1.2)
	player_hp = min(player_hp + amount, player_max_hp)
	hp_changed.emit(player_hp, player_max_hp)

func take_damage(amount: int) -> void:
	player_hp = max(player_hp - amount, 0)
	hp_changed.emit(player_hp, player_max_hp)

func on_boss_hit() -> void:
	if player_hp <= 0:
		return
	var full := (evolution_count == 0 and not has_story_flag("boss1_defeated")) or has_story_flag(HOME_COMPASS)
	var ratio := FULL_BOSS_HIT_HEAL_RATIO if full else BOSS_HIT_HEAL_RATIO
	var restore := maxi(1, ceili(player_max_hp * ratio))
	heal(restore)

# ── EXP / Level ────────────────────────────────────────────
func _get_level_cap() -> int:
	return LEVEL_CAPS[min(evolution_count, LEVEL_CAPS.size() - 1)]

func gain_exp(amount: int) -> void:
	player_exp += amount
	var cap := _get_level_cap()
	while player_level < cap and player_level < EXP_TABLE.size() - 1 \
			and player_exp >= EXP_TABLE[player_level]:
		player_level += 1
		_apply_level_bonus()
		level_up.emit(player_level)
	# 升级循环结束后再发信号，确保 HUD 拿到最终等级
	exp_changed.emit(player_exp, exp_needed_for_next_level())

func exp_needed_for_next_level() -> int:
	var cap := _get_level_cap()
	if player_level >= cap:
		return 0   # 已达上限，HUD 显示锁定
	if player_level >= EXP_TABLE.size() - 1:
		return 0
	return EXP_TABLE[player_level]

func _apply_level_bonus() -> void:
	var growth := expected_max_hp_for_level(player_level)-expected_max_hp_for_level(player_level-1)
	player_max_hp = expected_max_hp_for_level(player_level)
	player_attack = expected_attack_for_level(player_level)
	# 越过山脚后，升级只补回新增生命与最大生命的 5%。
	var ratio := LEVEL_UP_HEAL_RATIO if player_level<=FOOTHILL_CAP else 0.05
	var restore := int(player_max_hp * ratio) + growth
	player_hp = min(player_hp + restore, player_max_hp)
	hp_changed.emit(player_hp, player_max_hp)

# ── 进化（击败 Boss 后调用）──────────────────────────────────
func evolve() -> void:
	if evolution_count >= SkillManager.KEEPER_TURNS.size():
		# A save can retain the level cap but still need the third lock.
		# Its actual victory must teach the missing turn exactly once.
		if has_story_flag("boss3_defeated"):
			SkillManager.unlock(SkillManager.Skill.CARVING)
		return
	evolution_count += 1
	SkillManager.unlock(SkillManager.KEEPER_TURNS[evolution_count - 1])
	gain_exp(0)
	evolved.emit(evolution_count)

# After the first keeper, patrols no longer refund an entire hit.
func on_enemy_killed() -> void:
	if player_hp<=0: return
	var early := evolution_count==0 and not has_story_flag("boss1_defeated")
	var restore := int(player_max_hp * (0.05 if early else 0.04))
	heal(restore)

# ── 游戏通关 ───────────────────────────────────────────────
func complete_game() -> void:
	game_completed.emit()

# ── 金币 ──────────────────────────────────────────────────
func add_gold(amount: int) -> void:
	gold = max(gold + amount, 0)
	gold_changed.emit(gold)

# Victory can save and pause the room in this same frame. Credit the full
# purse first; flying stacks are feedback, not a second payout.
func award_keeper_gold(amount: int, parent_node: Node, world_position: Vector2) -> void:
	if amount <= 0:
		return
	add_gold(amount)
	if parent_node != null:
		_scatter_gold(amount, parent_node, world_position, true)

func drop_gold(amount: int, parent_node: Node, world_position: Vector2) -> void:
	if amount <= 0:
		return
	if parent_node == null:
		add_gold(amount)
		return
	_scatter_gold(amount, parent_node, world_position, false)

func _scatter_gold(amount: int, parent_node: Node, world_position: Vector2, prepaid: bool) -> void:
	var stack_count: int = clampi(int(ceil(float(amount) / float(_GOLD_STACK_SIZE))), 1, _MAX_GOLD_STACKS)
	var remaining: int = amount
	for stack_index in range(stack_count):
		var stacks_left: int = stack_count - stack_index
		var stack_amount: int = int(ceil(float(remaining) / float(stacks_left)))
		remaining -= stack_amount
		_spawn_gold_pickup(parent_node, world_position, stack_amount, stack_index, stack_count, prepaid)

func _spawn_gold_pickup(parent_node: Node, world_position: Vector2, amount: int,
		stack_index: int, stack_count: int, prepaid: bool) -> void:
	var pickup: Area2D = _GOLD_PICKUP_SCENE.instantiate() as Area2D
	if pickup == null:
		if not prepaid:
			add_gold(amount)
		return
	pickup.set("prepaid", prepaid)
	pickup.set("amount", amount)
	pickup.set("launch_velocity", Vector2(randf_range(-70.0, 70.0), randf_range(-120.0, -60.0)))
	parent_node.add_child(pickup)
	var stack_center: float = (float(stack_count - 1) * 0.5)
	var spread_x: float = (float(stack_index) - stack_center) * 12.0 + randf_range(-6.0, 6.0)
	pickup.global_position = world_position + Vector2(spread_x, randf_range(-8.0, 4.0))

func add_pending_equipment_drop(scene_path: String, position: Vector2, slot: int, level: int, label_text: String) -> String:
	var drop_id := "%s:%d:%d:%d" % [scene_path, Time.get_ticks_msec(), slot, pending_equipment_drops.size()]
	pending_equipment_drops.append({
		"id": drop_id,
		"scene_path": scene_path,
		"x": position.x,
		"y": position.y,
		"slot": slot,
		"level": level,
		"label_text": label_text,
	})
	return drop_id

func get_pending_equipment_drops(scene_path: String) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	for entry in pending_equipment_drops:
		if String(entry.get("scene_path", "")) == scene_path:
			matched.append(entry)
	return matched

func remove_pending_equipment_drop(drop_id: String) -> void:
	var remaining: Array[Dictionary] = []
	for entry in pending_equipment_drops:
		if String(entry.get("id", "")) != drop_id:
			remaining.append(entry)
	pending_equipment_drops = remaining

func begin_death_retry_state() -> void:
	death_retry_pending = true

func clear_death_retry_state() -> void:
	death_retry_pending = false

func has_story_flag(flag_name: String) -> bool:
	return bool(story_flags.get(flag_name, false))

func set_story_flag(flag_name: String, value: bool = true) -> void:
	if flag_name.strip_edges().is_empty():
		return
	if bool(story_flags.get(flag_name, false)) == value:
		return
	story_flags[flag_name] = value
	if flag_name == GUIDE_COMPASS:
		player_max_hp += GUIDE_VITALITY if value else -GUIDE_VITALITY
		heal(GUIDE_VITALITY if value and player_hp > 0 else 0)
	story_flag_changed.emit(flag_name, value)

func discover_room(scene_path: String, room_id: String) -> bool:
	if scene_path.strip_edges().is_empty() or room_id.strip_edges().is_empty():
		return false
	var scene_rooms: Dictionary = discovered_rooms.get(scene_path, {})
	if bool(scene_rooms.get(room_id, false)):
		return false
	scene_rooms[room_id] = true
	discovered_rooms[scene_path] = scene_rooms
	room_discovered.emit(scene_path, room_id)
	return true

func is_room_discovered(scene_path: String, room_id: String) -> bool:
	var scene_rooms: Variant = discovered_rooms.get(scene_path, {})
	return scene_rooms is Dictionary and bool((scene_rooms as Dictionary).get(room_id, false))

func chart_ground(scene: String, id: String, at: Vector2) -> void:
	if not is_room_discovered(scene,id): return
	var sheet: Dictionary = charted_tracks.get(scene,{})
	var cells: Dictionary = sheet.get(id,{})
	if cells.has("*"): return
	var center := Vector2i((at/CHART_CELL).floor())
	var reach := 2
	if has_story_flag(StoryLogManager.LENS_FLAG) and EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES):
		reach += 1
	for y in range(center.y-1,center.y+2):
		Rows.add(cells, y, center.x-reach, center.x+reach)
	sheet[id] = cells
	charted_tracks[scene] = sheet

func chart_has_room(scene: String, id: String) -> bool:
	return is_room_discovered(scene,id) and charted_tracks.get(scene,{}).has(id)

func chart_shows(scene: String, id: String, at: Vector2) -> bool:
	var cells: Dictionary = charted_tracks.get(scene,{}).get(id,{})
	var cell := Vector2i((at/CHART_CELL).floor())
	return Rows.has(cells, cell)

func can_mark(zone: String, room: String = "") -> bool:
	if not AREA_NAMES.has(zone) or zone in ["IntroCabin", "EndingVillage"]:
		return false
	var scene := "res://scenes/maps/%s.tscn" % zone
	if not room.is_empty():
		return chart_has_room(scene, room)
	var sheet: Dictionary = charted_tracks.get(scene, {})
	return sheet.keys().any(func(id): return chart_has_room(scene, id))


func mark_destination(zone: String, room: String = "") -> bool:
	if zone.is_empty():
		room = ""
	elif not can_mark(zone, room):
		return false
	if atlas_goal == zone and atlas_room == room:
		return false
	atlas_goal = zone
	atlas_room = room
	destination_changed.emit()
	return true


func restore_chart(saved: Variant, stamps: Variant = null, goal: Variant = "", room: Variant = "") -> void:
	charted_tracks.clear()
	sighted_places.clear()
	if stamps is Dictionary:
		for name in stamps:
			if not name is String or not stamps[name] is Dictionary:
				continue
			# A stamp is a set member: even a false entry would count as visited.
			var seen := {}
			for key in stamps[name]:
				var mark: Variant = stamps[name][key]
				if key is String and ((mark is bool and mark) or (typeof(mark) in [TYPE_INT, TYPE_FLOAT] and mark == 1)):
					seen[key] = true
			sighted_places[name] = seen
		# The sail loft entrance moved to the meeting of the lake bed and the crest.
		var lake: Dictionary = sighted_places.get("res://scenes/maps/BlizzardHighlands.tscn", {})
		if lake.erase("cave:4380:806"):
			lake["cave:4720:857"] = true
		# The rear entrance to the thaw channel used to sit on the sagging bridge.
		var gallery: Dictionary = sighted_places.get("res://scenes/maps/GlacierMaze.tscn", {})
		if gallery.erase("cave:2020:276"):
			gallery["cave:1404:270"] = true
	# Legacy saves knew whole rooms. Preserve them, never their neighbours.
	for scene in discovered_rooms:
		if not discovered_rooms[scene] is Dictionary: continue
		for id in discovered_rooms[scene]:
			if not is_room_discovered(scene,id): continue
			var cells: Variant = {"*":true}
			if saved is Dictionary:
				var sheet: Variant = saved.get(scene,{})
				if not sheet is Dictionary: continue
				cells = sheet.get(id,{})
			if not cells is Dictionary: continue
			var copy := Rows.from_save(cells)
			if copy.is_empty(): continue
			if not charted_tracks.has(scene): charted_tracks[scene] = {}
			charted_tracks[scene][id] = copy
	# An invalid room must never degrade into a pin for the whole region.
	if goal is String and room is String and can_mark(goal, room):
		mark_destination(goal, room)
	else:
		mark_destination("")

func enter_room(scene_path: String, room_id: String, room_name: String) -> void:
	if not atlas_goal.is_empty() and scene_path.get_file().get_basename() == atlas_goal:
		if atlas_room.is_empty() or room_id == atlas_room:
			mark_destination("")
	if current_room_scene == scene_path and current_room_id == room_id:
		return
	current_room_scene = scene_path
	current_room_id = room_id
	current_room_name = room_name
	room_changed.emit(scene_path, room_id, room_name)

func clear_room_progress() -> void:
	mark_destination("")
	discovered_rooms.clear()
	charted_tracks.clear()
	sighted_places.clear()
	current_room_scene = ""
	current_room_id = ""
	current_room_name = ""

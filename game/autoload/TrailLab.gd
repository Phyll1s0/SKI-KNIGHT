extends Node

# Session data is deliberately separate from the five journeys. Load rooms
# through SceneManager so there is only one map, camera and HUD at a time.
const Index := preload("res://scripts/debug/LabIndex.gd")
const Landing := preload("res://scripts/debug/LabLanding.gd")
const LOCAL_FILE := "res://.trail-lab.cfg"
const HISTORY_LIMIT := 10

var index := Index.new()
var pending := {}
var history: Array[Dictionary] = []
var bookmark := {}
var trial := {}
var retry := {}
var favorites := {}
var recent: Array[String] = []
var last_filter := "全部"
var last_act := 0
var last_query := ""
var last_selection := ""
var _origin := {}
var _undo := {}
var _failures := 0
var _until := 0
var _closing := false
var _restoring := {}
var _pacing: Array[Dictionary] = []


func _pin_file() -> String:
	# Private exports can carry a per-user verifier outside the game pack.
	return LOCAL_FILE if FileAccess.file_exists(LOCAL_FILE) else "user://.trail-lab.cfg"


func configured() -> bool:
	return FileAccess.file_exists(_pin_file())


func cooldown() -> int:
	return maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))


func _verify(secret: String) -> bool:
	if not configured() or secret.length() < 6 or secret.length() > 16:
		return false
	for c in secret:
		if c < "0" or c > "9":
			return false
	var cfg := ConfigFile.new()
	if cfg.load(_pin_file()) != OK:
		return false
	var salt := str(cfg.get_value("access", "salt", ""))
	var verifier := str(cfg.get_value("access", "verifier", ""))
	if salt.length() != 32 or verifier.length() != 64 or not verifier.is_valid_hex_number():
		return false
	return Crypto.new().constant_time_compare(verifier.hex_decode(), (salt + ":" + secret).sha256_buffer())


func unlock(secret: String) -> bool:
	if GameManager.developer_mode_enabled or cooldown() > 0 or SceneManager.is_world_input_blocked():
		return false
	if not _verify(secret):
		_failures += 1
		if _failures >= 3:
			_until = Time.get_ticks_msec() + 10000
			_failures = 0
		return false
	_failures = 0
	_origin = _snapshot()
	if _origin.is_empty():
		return false
	_pacing = GameManager.rest_pacing_samples.duplicate(true)
	GameManager.developer_mode_enabled = true
	GameManager.developer_status_message = ""
	PlaytestTelemetry.suspend_for_lab()
	index.catalogue()
	return true


func _where() -> Dictionary:
	var map := get_tree().current_scene
	if not is_instance_valid(map):
		return {}
	var rider := map.get_node_or_null("Player") as Node2D
	var zone := map.scene_file_path.get_file().get_basename()
	if not rider or not GameManager.AREA_NAMES.has(zone):
		return {}
	var label := GameManager.current_room_name
	if label.is_empty():
		label = GameManager.AREA_NAMES[zone]
	return {
		"zone": zone,
		"at": rider.global_position,
		"room": GameManager.current_room_id,
		"title": label,
		"kind": "位置"
	}


func _snapshot() -> Dictionary:
	var place := _where()
	if place.is_empty():
		return {}
	return {"place": place, "progress": SaveSystem.capture_progress().duplicate(true)}


func _remember(place: Dictionary) -> void:
	if place.is_empty():
		return
	if history.is_empty() or history.back() != place:
		history.append(place)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


func _remember_key(key: String) -> void:
	recent.erase(key)
	recent.push_front(key)
	if recent.size() > HISTORY_LIMIT:
		recent.pop_back()


func mark() -> void:
	if not _available():
		return
	bookmark = _snapshot()
	GameManager.developer_status_message = "已记录 · " + bookmark.place.title


func recall() -> void:
	if not bookmark.is_empty():
		_move(bookmark.place, bookmark)


func back() -> void:
	if not _available() or history.is_empty():
		return
	_move(history.pop_back(), {}, false)


func jump_to(key: String) -> void:
	if not _available() or not index.destinations.has(key):
		return
	var dest: Dictionary = index.destinations[key]
	_remember_key(key)
	_move(dest)


func again() -> void:
	if trial.is_empty() or not _available():
		return
	_move(trial, {}, false)


func retry_on_death() -> bool:
	if not _available() or retry.is_empty():
		return false
	if get_tree().current_scene.scene_file_path != Index.path(retry.zone):
		return false
	_move(retry, {}, false)
	return true


func _available() -> bool:
	return GameManager.developer_mode_enabled and pending.is_empty() and not SceneManager.is_world_input_blocked()


func _move(dest: Dictionary, snapshot := {}, remember := true) -> void:
	if not _available() or dest.is_empty() or not GameManager.AREA_NAMES.has(dest.zone):
		return
	if remember:
		_remember(_where())
	pending = dest
	_restoring = snapshot
	get_tree().paused = true
	await SceneManager.go_to(Index.path(dest.zone))
	get_tree().paused = false
	pending = {}
	_restoring = {}
	if _closing:
		_finish()


func prepare() -> void:
	# This is called under the black curtain before the new map builds its actors.
	if not _restoring.is_empty():
		SaveSystem.apply_progress(_restoring.progress)
	if pending.kind == "首领":
		var defeat: String = Index.KEEPERS[pending.id][1]
		GameManager.story_flags.erase(defeat)
		GameManager.story_flags[defeat.replace("_defeated", "_intro_seen")] = true
	elif pending.kind == "精英":
		GameManager.story_flags.erase(pending.id)
	if pending.kind in ["首领", "精英"]:
		trial = pending
		GameManager.heal(GameManager.player_max_hp)


func arrive(map: Node) -> void:
	await get_tree().physics_frame
	var point := Landing.resolve(map, pending)
	if not point.is_finite():
		GameManager.developer_status_message = "地点暂不可用 · 已停在入口"
		retry = {}
		return
	Landing.land(map, point)
	if _closing:
		map.get_node("Player")._lab_brake = false
		return
	retry = pending
	if _restoring.is_empty():
		GameManager.respawn_scene = map.scene_file_path
		GameManager.respawn_position = point
	GameManager.developer_status_message = pending.title


func leave() -> void:
	if not _available():
		return
	_closing = true
	_move(_origin.place, _origin, false)


func abandon() -> void:
	if not GameManager.developer_mode_enabled:
		return
	SaveSystem.apply_progress(_origin.progress)
	_finish()


func _finish() -> void:
	GameManager.rest_pacing_samples = _pacing
	GameManager.developer_status_message = ""
	GameManager.developer_invulnerable = false
	GameManager.developer_room_debug_visible = false
	GameManager.developer_mode_enabled = false
	PlaytestTelemetry.resume_from_lab()
	_origin = {}
	_undo = {}
	trial = {}
	retry = {}
	bookmark = {}
	favorites.clear()
	recent.clear()
	history.clear()
	last_filter = "全部"
	last_act = 0
	last_query = ""
	last_selection = ""
	_closing = false


func blink(at: Vector2) -> bool:
	if not _available() or not at.is_finite():
		return false
	var map := get_tree().current_scene
	var point := Landing.nearest(map, at, "", 480)
	if not point.is_finite():
		GameManager.developer_status_message = "附近没有落脚点"
		return false
	_undo = _snapshot()
	_remember(_where())
	Landing.land(map, point)
	GameManager.developer_status_message = "落点  %d, %d" % [point.x, point.y]
	return true


func undo() -> void:
	if not _available() or _undo.is_empty():
		return
	var previous := _undo
	_undo = {}
	_move(previous.place, previous, false)


func can_undo() -> bool:
	return not _undo.is_empty()


func tweak(action: String) -> void:
	if not _available():
		return
	match action:
		"immune":
			GameManager.developer_invulnerable = not GameManager.developer_invulnerable
			GameManager.developer_status_message = (
				"免伤 · " + ("开启" if GameManager.developer_invulnerable else "关闭")
			)
			return
		"bounds":
			GameManager.developer_room_debug_visible = not GameManager.developer_room_debug_visible
			GameManager.developer_status_message = (
				"房间边界 · " + ("开启" if GameManager.developer_room_debug_visible else "关闭")
			)
			return
	_undo = _snapshot()
	match action:
		"heal":
			GameManager.heal(GameManager.player_max_hp)
			GameManager.developer_status_message = "体力已恢复"
		"gold":
			GameManager.add_gold(500)
			GameManager.developer_status_message = "金币 +500"
		"rank":
			if GameManager.player_level >= GameManager._get_level_cap():
				GameManager.evolve()
			var target := GameManager.exp_needed_for_next_level()
			if target > 0:
				GameManager.gain_exp(maxi(0, target - GameManager.player_exp))
			GameManager.developer_status_message = "等级 %d" % GameManager.player_level
		"skills":
			for skill in SkillManager.Skill.values():
				SkillManager.unlock(skill)
			GameManager.developer_status_message = "滑行与战斗技能已开放"
		"kit":
			while GameManager.evolution_count < 3:
				GameManager.evolve()
			GameManager.gain_exp(
				maxi(0, GameManager.EXP_TABLE[GameManager._get_level_cap() - 1] - GameManager.player_exp)
			)
			SkillManager.unlock(SkillManager.Skill.ICE_BLADE)
			for slot in EquipmentManager.Slot.values():
				EquipmentManager.equip(slot, 2 if slot == EquipmentManager.Slot.GOGGLES else 1)
			for oath_id in SnowOathManager.OATH_ORDER:
				SnowOathManager.unlock_oath(oath_id, false)
			GameManager.add_gold(2000)
			GameManager.heal(GameManager.player_max_hp)
			GameManager.developer_status_message = "满级 · 全套雪具与徽记"

extends Node

signal report_exported(json_path: String, csv_path: String)

const SESSION_DURATION_SECONDS := 30.0 * 60.0
const NAVIGATION_STALL_SECONDS := 165.0
const REPORT_DIRECTORY := "user://playtests"
const BOSS_ORDER: Array[String] = ["boss1", "boss2", "boss3", "final_boss"]
const COURTS := {"star_vault":"boss1", "wind_chapel":"boss2", "chain_crucible":"boss3", "crown_sanctum":"final_boss"}
var _retry_room := ""
var _retry_start := 0.0
const BOSS_LABELS := {
	"boss1": "巡雪者·岚爪",
	"boss2": "风门巫师·赫尔岑",
	"boss3": "搬链者·奥尔玛",
	"final_boss": "雪王",
}
const BOSS_INTRO_FLAGS := {
	"boss1_intro_seen": "boss1",
	"boss2_intro_seen": "boss2",
	"boss3_intro_seen": "boss3",
	"final_boss_intro_seen": "final_boss",
}
const BOSS_DEFEAT_FLAGS := {
	"boss1_defeated": "boss1",
	"boss2_defeated": "boss2",
	"boss3_defeated": "boss3",
	"final_boss_defeated": "final_boss",
}
const EARLY_CONTENT: Array[Dictionary] = [
	{"id": "mentor_training_rule", "label": "阅读师父训练规则", "source": "story", "priority": "推荐"},
	{"id": "training_control_gate_complete", "label": "完成控速穿门", "source": "flag", "priority": "推荐"},
	{"id": "training_snowflow_strike_complete", "label": "完成带速斩击", "source": "flag", "priority": "推荐"},
	{"id": "entry_route_marker_repaired", "label": "扶正第一锁旧路标", "source": "flag", "priority": "可选"},
	{"id": "glacier_melt_beacon_lit", "label": "点亮融冰营地烽火", "source": "flag", "priority": "推荐"},
	{"id": "glacier_speed_route_complete", "label": "完成冰川疾滑道", "source": "flag", "priority": "可选"},
	{"id": "helmet", "label": "购买巡山雪盔", "source": "equipment", "priority": "主线经济"},
]

var session_active: bool = false
var _lab_pause_msec := -1
var events: Array[Dictionary] = []
# Bounded by creature types, independent of the 30-minute event trace.
var contact_totals := {}
var last_report: Dictionary = {}
var last_report_paths: Dictionary = {}

var _session_id: String = ""
var _session_start_msec: int = -1
var _current_room_key: String = ""
var _current_room_entered_seconds: float = 0.0
var _current_room_stall_recorded: bool = false
var _boss_started_seconds: Dictionary = {}
var _boss_defeated_seconds: Dictionary = {}
var _automatic_report_written: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not GameManager.room_changed.is_connected(_on_room_changed):
		GameManager.room_changed.connect(_on_room_changed)
	if not GameManager.level_up.is_connected(_on_level_up):
		GameManager.level_up.connect(_on_level_up)
	if not GameManager.story_flag_changed.is_connected(_on_story_flag_changed):
		GameManager.story_flag_changed.connect(_on_story_flag_changed)
	if not EquipmentManager.equipment_changed.is_connected(_on_equipment_changed):
		EquipmentManager.equipment_changed.connect(_on_equipment_changed)


func _process(_delta: float) -> void:
	if not session_active:
		return
	var elapsed := get_elapsed_seconds()
	if not _current_room_key.is_empty() and not _current_room_stall_recorded \
			and not _has_active_boss() \
			and elapsed - _current_room_entered_seconds >= NAVIGATION_STALL_SECONDS:
		_current_room_stall_recorded = true
		_record_event("navigation_stall", {
			"duration_seconds": snappedf(elapsed - _current_room_entered_seconds, 0.1),
			"threshold_seconds": NAVIGATION_STALL_SECONDS,
			"note": "同一房间停留超过目标节拍，需复查出口、地标或挑战说明",
		})
	if elapsed >= SESSION_DURATION_SECONDS and not _automatic_report_written:
		_automatic_report_written = true
		finalize_report("automatic_30_minute_snapshot")


func _enabled() -> bool:
	return OS.is_debug_build() or OS.has_feature("playtest")

func _write_contacts() -> void:
	if not _enabled() or contact_totals.is_empty():
		return
	# A continued game doesn't have a new-save trace. Keep only the latest outing.
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT_DIRECTORY)) != OK:
		return
	var file := FileAccess.open(REPORT_DIRECTORY + "/latest_contacts.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(contact_totals, "\t"))


func _exit_tree() -> void:
	_write_contacts()
	if session_active and get_elapsed_seconds() >= 5.0:
		finalize_report("quit_before_30_minutes")


func start_new_save_session() -> void:
	if not _enabled(): return
	_write_contacts()
	contact_totals.clear()
	_retry_room = ""
	events.clear()
	last_report.clear()
	last_report_paths.clear()
	_boss_started_seconds.clear()
	_boss_defeated_seconds.clear()
	_session_start_msec = Time.get_ticks_msec()
	_session_id = "new_save_%d" % int(Time.get_unix_time_from_system())
	_current_room_key = ""
	_current_room_entered_seconds = 0.0
	_current_room_stall_recorded = false
	_automatic_report_written = false
	session_active = true
	_record_event("session_start", {
		"target_seconds": SESSION_DURATION_SECONDS,
		"build": ProjectSettings.get_setting("application/config/version", "development"),
	})
	if not GameManager.current_room_id.is_empty():
		_on_room_changed(GameManager.current_room_scene, GameManager.current_room_id, GameManager.current_room_name)


func suspend_for_lab() -> void:
	if not session_active: return
	_lab_pause_msec = Time.get_ticks_msec()
	session_active = false

func resume_from_lab() -> void:
	if _lab_pause_msec < 0: return
	_session_start_msec += Time.get_ticks_msec() - _lab_pause_msec
	_lab_pause_msec = -1
	session_active = true

func discard_session() -> void:
	_write_contacts()
	contact_totals.clear()
	_lab_pause_msec = -1
	session_active = false
	_session_start_msec = -1
	events.clear()
	_boss_started_seconds.clear()
	_boss_defeated_seconds.clear()
	_current_room_key = ""
	_current_room_stall_recorded = false
	_automatic_report_written = false


func get_elapsed_seconds() -> float:
	if _session_start_msec == -1:
		return 0.0
	return maxf(float(Time.get_ticks_msec() - _session_start_msec) / 1000.0, 0.0)


func record_brake(speed: float) -> void:
	if session_active and _events_of_type("first_brake").is_empty():
		_record_event("first_brake", {"speed":roundi(speed),"device":KeybindManager.input_device()})

func record_hit(source: String, damage: int, body: Node = null, raw := 0, adjusted := 0) -> void:
	if not _enabled() or damage <= 0 or GameManager.developer_mode_enabled or _lab_pause_msec >= 0:
		return
	var detail := {"source":source,"damage":damage,"hp":GameManager.player_hp}
	if body != null:
		var path := body.scene_file_path
		if path.is_empty():
			path = body.get_script().resource_path if body.get_script() else str(body.name)
		var kind := path.get_file().get_basename()
		if not contact_totals.has(kind):
			contact_totals[kind] = {"hits":0, "raw":0, "absorbed":0, "excess":0, "lost_hp":0}
		var row: Dictionary = contact_totals[kind]
		row.hits += 1
		row.raw += raw
		row.absorbed += raw - adjusted
		row.excess += adjusted - damage
		row.lost_hp += damage
		detail.merge({"contact":kind, "raw":raw, "adjusted":adjusted})
	if session_active:
		_record_event("hit", detail)

func record_death(cause: String, world_position: Vector2) -> void:
	if not session_active:
		return
	_retry_room = GameManager.current_room_id
	_retry_start = get_elapsed_seconds()
	_record_event("death", {
		"cause": cause if not cause.strip_edges().is_empty() else "未知伤害",
		"position_x": snappedf(world_position.x, 0.1),
		"position_y": snappedf(world_position.y, 0.1),
	})


func record_purchase(item_name: String, cost: int) -> void:
	if not session_active:
		return
	_record_event("purchase", {
		"item": item_name,
		"cost": cost,
		"gold_after": GameManager.gold,
	})


func record_navigation_note(note: String, world_position: Vector2 = Vector2.ZERO) -> void:
	if not session_active:
		return
	_record_event("navigation_note", {
		"note": note,
		"position_x": snappedf(world_position.x, 0.1),
		"position_y": snappedf(world_position.y, 0.1),
	})


func finalize_report(reason: String = "manual") -> Dictionary:
	if not session_active and not last_report.is_empty():
		return last_report.duplicate(true)
	var report := build_report(reason)
	var stamp := "%s_%d" % [_session_id, int(round(get_elapsed_seconds()))]
	var json_path := "%s/%s.json" % [REPORT_DIRECTORY, stamp]
	var csv_path := "%s/%s.csv" % [REPORT_DIRECTORY, stamp]
	if write_report(report, json_path, csv_path):
		last_report_paths = {"json": json_path, "csv": csv_path}
		report["files"] = last_report_paths.duplicate(true)
		print("[PlaytestTelemetry] report: %s" % ProjectSettings.globalize_path(json_path))
		report_exported.emit(json_path, csv_path)
	last_report = report.duplicate(true)
	session_active = false
	return report


func build_report(reason: String = "preview") -> Dictionary:
	var elapsed := get_elapsed_seconds()
	var deaths := _events_of_type("death")
	var navigation_stalls := _events_of_type("navigation_stall")
	var navigation_notes := _events_of_type("navigation_note")
	var purchases := _events_of_type("purchase")
	var level_events := _events_of_type("level_up")
	var boss_rows := _build_boss_rows(elapsed)
	var skipped := _build_skipped_content()
	return {
		"schema": "skiknight.new_save_playtest.v1",
		"session_id": _session_id,
		"reason": reason,
		"duration_seconds": snappedf(elapsed, 0.1),
		"duration_clock": _format_clock(elapsed),
		"generated_unix_time": int(Time.get_unix_time_from_system()),
		"summary": {
			"death_count": deaths.size(),
			"navigation_stall_count": navigation_stalls.size(),
			"navigation_note_count": navigation_notes.size(),
			"purchase_count": purchases.size(),
			"current_level": GameManager.player_level,
			"current_gold": GameManager.gold,
			"current_scene": _current_scene_path(),
			"current_room_id": GameManager.current_room_id,
			"current_room_name": GameManager.current_room_name,
		},
		"targets": _build_target_results(elapsed, deaths, navigation_stalls, purchases),
		"boss_timing": boss_rows,
		"skipped_content": skipped,
		"deaths": deaths,
		"navigation_stalls": navigation_stalls,
		"navigation_notes": navigation_notes,
		"purchases": purchases,
		"level_progress": level_events,
		"contacts": contact_totals.duplicate(true),
		"events": events.duplicate(true),
	}


func write_report(report: Dictionary, json_path: String, csv_path: String) -> bool:
	var absolute_directory := ProjectSettings.globalize_path(json_path).get_base_dir()
	if DirAccess.make_dir_recursive_absolute(absolute_directory) != OK:
		push_error("PlaytestTelemetry cannot create report directory: %s" % absolute_directory)
		return false
	var json_file := FileAccess.open(json_path, FileAccess.WRITE)
	if json_file == null:
		push_error("PlaytestTelemetry cannot write %s" % json_path)
		return false
	json_file.store_string(JSON.stringify(report, "\t", false))
	json_file.close()
	var csv_file := FileAccess.open(csv_path, FileAccess.WRITE)
	if csv_file == null:
		push_error("PlaytestTelemetry cannot write %s" % csv_path)
		return false
	csv_file.store_line("time,type,scene,room_id,room_name,position_x,position_y,level,gold,detail")
	for event in events:
		var detail := event.duplicate(true)
		for key in ["clock", "type", "scene", "room_id", "room_name", "position_x", "position_y", "level", "gold"]:
			detail.erase(key)
		csv_file.store_line(",".join(PackedStringArray([
			_csv_cell(event.get("clock", "")),
			_csv_cell(event.get("type", "")),
			_csv_cell(event.get("scene", "")),
			_csv_cell(event.get("room_id", "")),
			_csv_cell(event.get("room_name", "")),
			_csv_cell(event.get("position_x", "")),
			_csv_cell(event.get("position_y", "")),
			_csv_cell(event.get("level", "")),
			_csv_cell(event.get("gold", "")),
			_csv_cell(JSON.stringify(detail)),
		])))
	csv_file.close()
	return true


func _on_room_changed(scene_path: String, room_id: String, room_name: String) -> void:
	if not session_active:
		return
	_current_room_key = "%s::%s" % [scene_path, room_id]
	_current_room_entered_seconds = get_elapsed_seconds()
	_current_room_stall_recorded = false
	_record_event("room_enter", {
		"scene": scene_path,
		"room_id": room_id,
		"room_name": room_name,
	})
	if COURTS.has(room_id) and not GameManager.has_story_flag(COURTS[room_id]+"_defeated"):
		var attempt := {"boss":COURTS[room_id],"hp":GameManager.player_hp,
			"device":KeybindManager.input_device(),"purchases":_events_of_type("purchase").size(),
			"equipment":EquipmentManager.get_equipped_items().duplicate(true)}
		if room_id == _retry_room:
			attempt.retry_seconds = snappedf(get_elapsed_seconds()-_retry_start,0.1)
		_retry_room = ""
		_record_event("court_entry",attempt)


func _on_level_up(new_level: int) -> void:
	if session_active:
		_record_event("level_up", {"new_level": new_level})


func _on_equipment_changed(slot: int, level: int) -> void:
	if not session_active:
		return
	_record_event("equipment_change", {
		"slot": slot,
		"item": EquipmentManager.get_label_text(slot as EquipmentManager.Slot, level),
		"equipment_level": level,
	})


func _on_story_flag_changed(flag_name: String, value: bool) -> void:
	if not session_active or not value:
		return
	var elapsed := get_elapsed_seconds()
	if BOSS_INTRO_FLAGS.has(flag_name):
		var boss_id := String(BOSS_INTRO_FLAGS[flag_name])
		_boss_started_seconds[boss_id] = elapsed
		_record_event("boss_start", {"boss_id": boss_id, "boss": BOSS_LABELS.get(boss_id, boss_id)})
	elif BOSS_DEFEAT_FLAGS.has(flag_name):
		var boss_id := String(BOSS_DEFEAT_FLAGS[flag_name])
		_boss_defeated_seconds[boss_id] = elapsed
		var started := float(_boss_started_seconds.get(boss_id, -1.0))
		_record_event("boss_defeat", {
			"boss_id": boss_id,
			"boss": BOSS_LABELS.get(boss_id, boss_id),
			"fight_seconds": snappedf(elapsed - started, 0.1) if started >= 0.0 else -1.0,
		})
	elif _is_early_content_flag(flag_name):
		_record_event("content_complete", {"content_id": flag_name})


func _record_event(event_type: String, detail: Dictionary = {}) -> void:
	if not session_active:
		return
	var elapsed := get_elapsed_seconds()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var event: Dictionary = {
		"seconds": snappedf(elapsed, 0.1),
		"clock": _format_clock(elapsed),
		"type": event_type,
		"scene": _current_scene_path(),
		"room_id": GameManager.current_room_id,
		"room_name": GameManager.current_room_name,
		"position_x": snappedf(player.global_position.x, 0.1) if player != null else 0.0,
		"position_y": snappedf(player.global_position.y, 0.1) if player != null else 0.0,
		"level": GameManager.player_level,
		"gold": GameManager.gold,
	}
	event.merge(detail, true)
	events.append(event)


func _events_of_type(event_type: String) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	for event in events:
		if String(event.get("type", "")) == event_type:
			matched.append(event.duplicate(true))
	return matched


func _build_boss_rows(elapsed: float) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for boss_id in BOSS_ORDER:
		var started := float(_boss_started_seconds.get(boss_id, -1.0))
		var defeated := float(_boss_defeated_seconds.get(boss_id, -1.0))
		var status := "未遇见"
		var duration := -1.0
		if defeated >= 0.0:
			status = "已击败"
			duration = defeated - started if started >= 0.0 else -1.0
		elif started >= 0.0:
			status = "战斗中"
			duration = elapsed - started
		rows.append({
			"boss_id": boss_id,
			"boss": BOSS_LABELS.get(boss_id, boss_id),
			"status": status,
			"started_at_seconds": snappedf(started, 0.1) if started >= 0.0 else -1.0,
			"duration_seconds": snappedf(duration, 0.1) if duration >= 0.0 else -1.0,
		})
	return rows


func _build_skipped_content() -> Array[Dictionary]:
	var skipped: Array[Dictionary] = []
	for definition in EARLY_CONTENT:
		var completed := false
		match String(definition.get("source", "flag")):
			"story":
				completed = StoryLogManager.is_read(String(definition.get("id", "")))
			"equipment":
				completed = EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET)
			_:
				completed = GameManager.has_story_flag(String(definition.get("id", "")))
		if not completed:
			skipped.append(definition.duplicate(true))
	return skipped


func _build_target_results(elapsed: float, deaths: Array[Dictionary], navigation_stalls: Array[Dictionary], purchases: Array[Dictionary]) -> Array[Dictionary]:
	var glacier_entered_at := _first_event_seconds(func(event: Dictionary) -> bool:
		return String(event.get("type", "")) == "room_enter" and String(event.get("scene", "")).ends_with("GlacierMaze.tscn")
	)
	var helmet_bought_at := _first_event_seconds(func(event: Dictionary) -> bool:
		var item := String(event.get("item", ""))
		return String(event.get("type", "")) == "purchase" and (item.contains("雪盔") or item.contains("头盔"))
	)
	var boss1_started_at := float(_boss_started_seconds.get("boss1", -1.0))
	return [
		{"metric": "死亡次数", "target": "<= 3", "actual": deaths.size(), "status": "通过" if deaths.size() <= 3 else "需复查"},
		{"metric": "迷路点", "target": "<= 1 个165秒房间停留", "actual": navigation_stalls.size(), "status": "通过" if navigation_stalls.size() <= 1 else "需复查"},
		{"metric": "进入星霜冰川", "target": "<= 20:00", "actual_seconds": glacier_entered_at, "status": _timing_status(glacier_entered_at, 1200.0, elapsed)},
		{"metric": "购买巡山雪盔", "target": "<= 26:00", "actual_seconds": helmet_bought_at, "status": _timing_status(helmet_bought_at, 1560.0, elapsed)},
		{"metric": "遇见Boss1", "target": "<= 30:00", "actual_seconds": boss1_started_at, "status": _timing_status(boss1_started_at, SESSION_DURATION_SECONDS, elapsed)},
		{"metric": "30分钟等级", "target": "Lv.2-Lv.3", "actual": GameManager.player_level, "status": "通过" if GameManager.player_level >= 2 and GameManager.player_level <= 3 else "需复查"},
		{"metric": "购买记录完整", "target": "每笔含时刻/价格/余额", "actual": purchases.size(), "status": "通过" if _purchase_rows_complete(purchases) else "需复查"},
	]


func _first_event_seconds(predicate: Callable) -> float:
	for event in events:
		if predicate.call(event):
			return float(event.get("seconds", -1.0))
	return -1.0


func _timing_status(actual_seconds: float, target_seconds: float, elapsed: float) -> String:
	if actual_seconds >= 0.0:
		return "通过" if actual_seconds <= target_seconds else "需复查"
	return "未到检查点" if elapsed < target_seconds else "需复查"


func _purchase_rows_complete(purchases: Array[Dictionary]) -> bool:
	for purchase in purchases:
		if not purchase.has("seconds") or not purchase.has("cost") or not purchase.has("gold_after"):
			return false
	return true


func _has_active_boss() -> bool:
	for boss_id in _boss_started_seconds:
		if not _boss_defeated_seconds.has(boss_id):
			return true
	return false


func _is_early_content_flag(flag_name: String) -> bool:
	for definition in EARLY_CONTENT:
		if String(definition.get("source", "")) == "flag" and String(definition.get("id", "")) == flag_name:
			return true
	return false


func _current_scene_path() -> String:
	var scene := get_tree().current_scene
	return String(scene.scene_file_path) if scene != null else ""


func _format_clock(seconds: float) -> String:
	var total := maxi(int(floor(seconds)), 0)
	return "%02d:%02d" % [total / 60, total % 60]


func _csv_cell(value: Variant) -> String:
	return "\"%s\"" % str(value).replace("\"", "\"\"")

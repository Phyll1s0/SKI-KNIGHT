extends Node

const JSON_PATH := "user://playtests/new_save_30min_audit.json"
const CSV_PATH := "user://playtests/new_save_30min_audit.csv"

var _failures: Array[String] = []
var _snapshot: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_take_snapshot()
	_prepare_clean_state()
	PlaytestTelemetry.start_new_save_session()
	_test_independent_pace()
	_set_elapsed_minutes(1.0)
	GameManager.enter_room("res://scenes/maps/TestMap.tscn", "training_ground", "旧试板坪")
	_set_elapsed_minutes(3.8)
	PlaytestTelemetry._process(0.0)
	_set_elapsed_minutes(5.0)
	PlaytestTelemetry.record_death("训练守卫横斩", Vector2(910.0, 640.0))
	GameManager.set_story_flag("training_control_gate_complete", true)
	GameManager.set_story_flag("training_snowflow_strike_complete", true)
	GameManager.set_story_flag("entry_route_marker_repaired", true)
	_set_elapsed_minutes(14.0)
	GameManager.enter_room("res://scenes/maps/GlacierMaze.tscn", "melt_camp", "融冰营地")
	_set_elapsed_minutes(18.0)
	EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET] = 1
	EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET] = 1
	GameManager.gold = 31
	PlaytestTelemetry.record_purchase("巡山雪盔", 45)
	GameManager.player_level = 2
	GameManager.level_up.emit(2)
	_set_elapsed_minutes(23.0)
	GameManager.set_story_flag("boss1_intro_seen", true)
	_set_elapsed_minutes(26.0)
	GameManager.set_story_flag("boss1_defeated", true)
	_set_elapsed_minutes(30.0)
	var report := PlaytestTelemetry.build_report("automated_contract_audit")
	_test_report(report)
	_test_export(report)
	PlaytestTelemetry.discard_session()
	_restore_snapshot()
	_cleanup_report_files()
	if _failures.is_empty():
		print("NEW_SAVE_30_MINUTE_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("NEW_SAVE_30_MINUTE_AUDIT: %s" % failure)
	get_tree().quit(1)


func _take_snapshot() -> void:
	_snapshot = {
		"story_flags": GameManager.story_flags.duplicate(true),
		"player_level": GameManager.player_level,
		"gold": GameManager.gold,
		"current_room_scene": GameManager.current_room_scene,
		"current_room_id": GameManager.current_room_id,
		"current_room_name": GameManager.current_room_name,
		"equipment": EquipmentManager.equipment_level.duplicate(true),
		"unlocked": EquipmentManager.unlocked_level.duplicate(true),
	}


func _prepare_clean_state() -> void:
	PlaytestTelemetry.discard_session()
	GameManager.story_flags = {}
	GameManager.player_level = 1
	GameManager.gold = 0
	GameManager.current_room_scene = ""
	GameManager.current_room_id = ""
	GameManager.current_room_name = ""
	EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET] = 0
	EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET] = 0


func _restore_snapshot() -> void:
	GameManager.story_flags = _snapshot.get("story_flags", {}).duplicate(true)
	GameManager.player_level = int(_snapshot.get("player_level", 1))
	GameManager.gold = int(_snapshot.get("gold", 0))
	GameManager.current_room_scene = String(_snapshot.get("current_room_scene", ""))
	GameManager.current_room_id = String(_snapshot.get("current_room_id", ""))
	GameManager.current_room_name = String(_snapshot.get("current_room_name", ""))
	EquipmentManager.equipment_level = _snapshot.get("equipment", {}).duplicate(true)
	EquipmentManager.unlocked_level = _snapshot.get("unlocked", {}).duplicate(true)


func _set_elapsed_minutes(minutes: float) -> void:
	PlaytestTelemetry._session_start_msec = Time.get_ticks_msec() - int(minutes * 60.0 * 1000.0)


func _test_independent_pace() -> void:
	# A new player can still be exploring when the snapshot is taken.
	_set_elapsed_minutes(30.0)
	var rows: Array = PlaytestTelemetry.build_report("no_purchase").targets
	_expect(rows.size() == 7, "observations stay readable by v1 clients")
	if rows.size() != 7:
		return
	_expect(rows[5].actual == 1 and rows[5].status == "已记录", "slow exploration keeps the actual level")
	for i in [2, 3, 4]:
		_expect(rows[i].actual_seconds == -1.0 and rows[i].status == "未发生", "no invented arrival or purchase")
	_expect(rows[6].actual == 0 and rows[6].status == "通过", "shopping is optional")
	var incomplete: Array[Dictionary] = [{"cost": 45}]
	_expect(not PlaytestTelemetry._purchase_rows_complete(incomplete), "incomplete transactions still fail")


func _test_report(report: Dictionary) -> void:
	_expect(String(report.get("schema", "")) == "skiknight.new_save_playtest.v1", "report uses the stable schema")
	var summary: Dictionary = report.get("summary", {})
	_expect(int(summary.get("death_count", -1)) == 1, "death count records the simulated death")
	_expect(int(summary.get("navigation_stall_count", -1)) == 1, "165-second room stall is recorded as a navigation point")
	_expect(int(summary.get("purchase_count", -1)) == 1, "purchase timing is recorded")
	_expect(int(summary.get("current_level", -1)) == 2, "30-minute level is captured")
	var bosses: Array = report.get("boss_timing", [])
	_expect(bosses.size() == 4, "all four Boss timing rows are present")
	if not bosses.is_empty():
		var boss1: Dictionary = bosses[0]
		_expect(String(boss1.get("status", "")) == "已击败", "Boss1 completion is recorded")
		_expect(absf(float(boss1.get("duration_seconds", -1.0)) - 180.0) <= 0.2, "Boss1 duration is intro-to-defeat time")
	var deaths: Array = report.get("deaths", [])
	if not deaths.is_empty():
		_expect(String((deaths[0] as Dictionary).get("cause", "")) == "训练守卫横斩", "death row keeps its cause")
		_expect(is_equal_approx(float((deaths[0] as Dictionary).get("position_x", 0.0)), 910.0), "death row keeps its world position")
	var skipped: Array = report.get("skipped_content", [])
	_expect(_contains_content(skipped, "glacier_speed_route_complete"), "report lists optional content that was skipped")
	_expect(not _contains_content(skipped, "training_control_gate_complete"), "completed training is removed from skipped content")
	var targets: Array = report.get("targets", [])
	_expect(targets.size() == 7, "all observations present")
	if targets.size() == 7:
		for i in range(6):
			_expect(targets[i].status == "已记录", "report describes play without grading pace")
		_expect(absf(targets[3].actual_seconds - 1080.0) <= 0.2, "keeps the time of the first purchase")


func _test_export(report: Dictionary) -> void:
	_expect(PlaytestTelemetry.write_report(report, JSON_PATH, CSV_PATH), "report exports JSON and CSV")
	_expect(FileAccess.file_exists(JSON_PATH) and FileAccess.file_exists(CSV_PATH), "both report files exist")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	_expect(parsed is Dictionary and String((parsed as Dictionary).get("schema", "")) == "skiknight.new_save_playtest.v1", "exported JSON reads back")
	var csv := FileAccess.get_file_as_string(CSV_PATH)
	_expect(csv.contains("time,type,scene") and csv.contains("death") and csv.contains("purchase"), "CSV contains its header and key event rows")


func _contains_content(rows: Array, content_id: String) -> bool:
	for row in rows:
		if row is Dictionary and String((row as Dictionary).get("id", "")) == content_id:
			return true
	return false


func _cleanup_report_files() -> void:
	for path in [JSON_PATH, CSV_PATH]:
		var absolute := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

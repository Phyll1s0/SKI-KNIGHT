extends Node

const Journey := preload("res://scripts/systems/MountainJourney.gd")
var errors: Array[String] = []
var launches := 0
var gates := 0
var timber_vents := 0


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or SaveSystem.has_save() \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	const Ink := preload("res://scripts/ui/TrailChartInk.gd")
	var sample := Vector2(100, 120)
	for small in [true,false]:
		var clear := Ink.wind_center(sample,Vector2.INF,small)
		var shifted := Ink.wind_center(sample,clear,small)
		_check(clear.x == sample.x and clear.y < sample.y, "a free launch stays over the snow")
		_check(absf(clear.x - shifted.x) >= (23 if small else 40), "wind remains visible under the rider")
	for area in Journey.SPINE + Journey.BOOKS.keys():
		GameManager.clear_room_progress()
		var map = load("res://scenes/maps/%s.tscn" % area).instantiate()
		map.process_mode = Node.PROCESS_MODE_DISABLED
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await get_tree().process_frame
		await get_tree().process_frame
		var mini = map.get_node("HUD/Minimap")
		var paper = mini._survey
		var initial := launches
		if area in Journey.BOOKS:
			for room in map.book.routes.values():
				for pair in room.drafts:
					var key: String = pair[2] if pair.size() > 2 else ""
					var start: Vector2 = room.origin + pair[0]
					var path := PackedVector2Array([start, room.origin + pair[1]])
					_check(paper.drafts.has(path), "lost book shaft " + room.id)
					_test(paper, map.scene_file_path, path, room.id, start, key)
		else:
			# Two shafts are created after the first survey. Do not reopen
			# the map to refresh the live chart.
			if area == "IceCave":
				_check(not map.has_node("ReleasedDraft"), "vent open before ambush")
				map.complete_dark_ambush(false, false)
			if area == "BlizzardHighlands":
				GameManager.set_story_flag("highland_lake_gauge_raised")
				await get_tree().process_frame
				_check(not map.has_node("SurveyLake/GaugeDraft"), "half drive")
				GameManager.set_story_flag("highland_wind_vane_calibrated")
			for n in 3:
				await get_tree().process_frame
			for wind in get_tree().get_nodes_in_group("wind_column"):
				if not map.is_ancestor_of(wind):
					continue
				var path: PackedVector2Array = wind.survey_draft()
				_check(paper.drafts.has(path), "stale survey " + str(wind.name))
				var foot: Vector2 = wind.to_global(Vector2.DOWN * wind.column_size.y * 0.5)
				_check(foot.distance_to(path[0]) < 0.01, "shifted " + str(wind.name))
				var bed := Vector2(foot.x, paper.nearest_floor(foot, 112.0))
				var id: String = paper.room_at(bed + Vector2.UP * 24)
				_test(paper, map.scene_file_path, path, id, bed, "")
			if area == "BlizzardHighlands":
				var prior: int = paper.drafts.size()
				GameManager.set_story_flag("highland_lake_gauge_raised", false)
				for n in 3:
					await get_tree().process_frame
				_check(paper.drafts.size() == prior - 1, "closed lake drive still visible")
		_check(launches - initial == paper.drafts.size() + int(area == "BlizzardHighlands"),
				"unmatched draft on " + area)
		get_tree().current_scene = self
		map.free()
		await get_tree().process_frame
	_check(timber_vents == 1, "expected one firewood vent in the timber cut")
	_check(launches == 65 and gates == 30, "survey found %d launches and %d gates" % [launches, gates])
	for issue in errors:
		push_error(issue)
	if errors.is_empty():
		print("WIND_SURVEY_AUDIT_OK launches=", launches, " gates=", gates)
	get_tree().quit(0 if errors.is_empty() else 1)


func _test(paper, scene: String, path: PackedVector2Array, id: String, foot: Vector2, key: String) -> void:
	launches += 1
	if key == preload("res://scripts/patrol/WoodSled.gd").STACKED:
		_check(id == "timber_cut", "misplaced firewood vent")
		timber_vents += 1
	var label := id + " " + str(path[0])
	_check(not id.is_empty(), "missing room " + label)
	GameManager.discover_room(scene, id)
	GameManager.restore_chart({})
	if not key.is_empty():
		GameManager.set_story_flag(key, true)
		gates += 1
	GameManager.chart_ground(scene, id, path[1])
	_check(not paper.known_launch(scene, path).is_finite(), "top revealed bottom " + label)
	GameManager.chart_ground(scene, id, foot + Vector2.UP * 24)
	_check(paper.known_launch(scene, path).distance_to(foot) < 1.0, "unmarked foot " + label)
	if not key.is_empty():
		GameManager.set_story_flag(key, false)
		_check(not paper.known_launch(scene, path).is_finite(), "closed " + label)
		GameManager.set_story_flag(key, true)
		_check(paper.known_launch(scene, path).is_finite(), "reopened " + label)
		GameManager.set_story_flag(key, false)
	else:
		GameManager.restore_chart(null)
		_check(paper.known_launch(scene, path).is_finite(), "missing old survey " + label)


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)

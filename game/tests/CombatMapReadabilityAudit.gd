extends Node

const ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")
const MINIMAP_SCRIPT := preload("res://scripts/ui/Minimap.gd")

var _failures: Array[String] = []

func _ready() -> void:
	_test_animation_timeline()
	_test_attack_direction_and_rotation()
	_test_marker_clustering_and_spacing()
	_test_map_dimensions()
	_test_survey_boundaries()
	_test_ski_track()
	if _failures.is_empty():
		print("COMBAT_MAP_READABILITY_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error(failure)
	get_tree().quit(1)

func _test_animation_timeline() -> void:
	_expect(ANIMATION_TIMELINE.frame_at([3, 4], 0.0, 0.4) == 3, "windup begins from its transition frame")
	_expect(ANIMATION_TIMELINE.frame_at([3, 4], 0.3, 0.4) == 4, "windup reaches its anticipation frame")
	_expect(ANIMATION_TIMELINE.frame_at([4, 5, 6], 0.19, 0.3) == 5, "active attack advances through the middle pose")
	_expect(ANIMATION_TIMELINE.frame_at([6, 7, 3, 0], 0.99, 1.0) == 0, "recovery settles to idle instead of snapping")
	_expect(ANIMATION_TIMELINE.frame_at([0, 1], 0.55, 0.5, true) == 0, "locomotion timeline loops deterministically")

func _test_attack_direction_and_rotation() -> void:
	var attacks: Array[String] = ["cleave", "charge", "slam"]
	var first := COMBAT_RULES.choose_attack(attacks, "cleave", 0)
	var second := COMBAT_RULES.choose_attack(attacks, "cleave", 1)
	_expect(first == "charge" and second == "slam", "available boss attacks rotate instead of always choosing index zero")
	_expect(COMBAT_RULES.get_spacing_velocity(40.0, 80.0, 150.0, 100.0, 60.0) < 0.0, "enemy retreats when the player is too close")
	_expect(COMBAT_RULES.get_spacing_velocity(220.0, 80.0, 150.0, 100.0, 60.0) > 0.0, "enemy approaches from outside its preferred band")
	_expect(is_zero_approx(COMBAT_RULES.get_spacing_velocity(110.0, 80.0, 150.0, 100.0, 60.0)), "enemy holds inside its preferred range")
	_expect(COMBAT_RULES.get_recovery_velocity(0.0, 40.0, 0.8, 1.0, 90.0, 60.0, 0.1) < 0.0, "late recovery creates a harmless reposition step")

func _test_marker_clustering_and_spacing() -> void:
	var markers: Array[Dictionary] = [
		{"anchor": Vector2(50, 50), "kind": "player", "priority": 100, "locked": true},
		{"anchor": Vector2(52, 52), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(54, 52), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(55, 54), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(50, 50), "kind": "savepoint", "priority": 72},
		{"anchor": Vector2(50, 50), "kind": "shop", "priority": 70},
	]
	var bounds := Rect2(Vector2(10, 10), Vector2(180, 120))
	var laid_out := MARKER_LAYOUT.layout(markers, bounds, 18.0, 8.0)
	_expect(laid_out.size() == 4, "three nearby enemies cluster into one marker")
	var enemy_count := 0
	for marker in laid_out:
		if String(marker.get("kind", "")) == "enemy":
			enemy_count = int(marker.get("count", 0))
		var position: Vector2 = marker.get("position", Vector2.ZERO)
		_expect(bounds.has_point(position), "laid out marker remains inside map bounds")
	_expect(enemy_count == 3, "cluster preserves the hidden enemy count")
	for first_index in range(laid_out.size()):
		for second_index in range(first_index + 1, laid_out.size()):
			var first_position: Vector2 = laid_out[first_index].get("position", Vector2.ZERO)
			var second_position: Vector2 = laid_out[second_index].get("position", Vector2.ZERO)
			_expect(first_position.distance_to(second_position) >= 17.99, "visible map markers keep their minimum spacing")

func _test_map_dimensions() -> void:
	var chart = preload("res://scenes/ui/Minimap.tscn").instantiate()
	add_child(chart)
	_expect(not chart.panel.visible and not chart.full_map.is_open(), "a new HUD leaves the mountain unobstructed")
	_expect(chart.panel.size.is_equal_approx(Vector2(MINIMAP_SCRIPT.MAP_WIDTH,MINIMAP_SCRIPT.MAP_HEIGHT)), "plotted area matches the actual folded chart")
	_expect(chart.panel.size.x<=260 and chart.panel.size.y<=150 and MINIMAP_SCRIPT.PLOT.size.y>=110, "pocket chart keeps its vertical survey in a small footprint")
	var toggle := InputEventAction.new()
	toggle.action = "toggle_minimap"
	toggle.pressed = true
	chart._unhandled_input(toggle)
	_expect(chart.panel.visible and not get_tree().paused, "first press opens the compact map without pausing")
	chart._unhandled_input(toggle)
	_expect(chart.panel.visible, "repeated press events cannot toggle or pin the chart")
	toggle.pressed = false
	chart._input(toggle)
	_expect(not chart.panel.visible, "releasing without a second press stows the chart")
	chart.free()
	_expect(float(MINIMAP_SCRIPT.MINIMAP_ICON_DRAW_SIZE.x) >= 12.0, "minimap icons are drawn at a readable size")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _test_survey_boundaries() -> void:
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	survey.measure_relief = true
	var area := Node2D.new()
	add_child(area)
	var floor_body := StaticBody2D.new()
	area.add_child(floor_body)
	var col := CollisionShape2D.new()
	var surface := RectangleShape2D.new()
	surface.size = Vector2(200, 20)
	col.shape = surface
	col.position = Vector2(100, 90)
	floor_body.add_child(col)
	survey.collect(area, [{"id":"shore","rect":Rect2(0,0,200,150)},{"id":"loft","rect":Rect2(60,40,80,50)}])
	_expect(survey.runs.get("shore",[]).size() == 2 and survey.runs.get("loft",[]).size() == 1, "one physical floor splits at both nested-room boundaries")
	_expect(survey.room_at(Vector2(70,80)) == "loft" and survey.room_at(Vector2(70,100)) == "shore", "smaller overlapping room owns its own landmarks")
	for id in survey.runs:
		for run: Array in survey.runs[id]:
			_expect(run[3].is_equal_approx(Vector2(20,20)), "both sides of a room boundary preserve the catwalk's physical thickness")
	survey.measure_relief = false
	survey.collect(area, [])
	_expect(survey.runs[""][0].size() == 3, "atlas keeps its lightweight survey format")
	area.free()

func _test_ski_track() -> void:
	var mini := MINIMAP_SCRIPT.new()
	for i in 30:
		mini._record_track(Vector2(i*22,0))
	_expect(mini._ski_track.size() == mini.TRAIL_LIMIT and mini._ski_track[-1].x == 638, "tracks keep only the rider's most recent samples")
	mini._record_track(Vector2(640,0))
	_expect(mini._ski_track[-1].x == 638, "standing nearly still does not lay a new track")
	mini._record_track(Vector2(1600,1000))
	_expect(mini._ski_track.size() == 1, "travel to another chamber never draws a false connecting line")
	mini.free()

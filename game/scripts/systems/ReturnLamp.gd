extends Node2D

# The same five station signals illuminate the trail and the village receiving line.
const FLAGS := [
	"entry_route_marker_repaired", "glacier_melt_beacon_lit", "highland_wind_vane_calibrated",
	"ice_cave_blue_lantern_relit", "summit_cable_winch_started",
]
const STATIONS := ["山口", "营地", "风门", "矿井", "缆车"]
const IRON := Color("#344352")
const SNOW := Color("#dfedf2")
var station := 0
var hanging := false
var lit := false

func _ready() -> void:
	lit = GameManager.has_story_flag(FLAGS[station])
	GameManager.story_flag_changed.connect(_on_flag_changed)
	queue_redraw()

func _on_flag_changed(flag: String, value: bool) -> void:
	if flag == FLAGS[station]:
		lit = value
		queue_redraw()

func _draw() -> void:
	if not hanging:
		draw_line(Vector2(-17, 45), Vector2(-20, -28), IRON, 6, true)
		draw_line(Vector2(-19, -11), Vector2(1, -28), IRON, 3, true)
		draw_line(Vector2(-24, -28), Vector2(5, -28), SNOW, 5, true)
	draw_line(Vector2(0, -28), Vector2(0, -13), IRON, 2, true)
	var glass := PackedVector2Array([Vector2(-9, -8), Vector2(9, -8), Vector2(7, 9), Vector2(0, 14), Vector2(-7, 9)])
	if lit:
		draw_circle(Vector2.ZERO, 23.0, Color(1.0, 0.68, 0.32, 0.13), true, -1, true)
	draw_colored_polygon(glass, Color("#ffc36a") if lit else Color("#556674"))
	draw_colored_polygon(PackedVector2Array([Vector2(-13, -8), Vector2(-6, -15), Vector2(3, -17), Vector2(13, -8)]), IRON)
	draw_line(Vector2(-10, -11), Vector2(3, -16), SNOW, 2, true)
	draw_polyline(PackedVector2Array([Vector2(-9, -7), Vector2(-7, 9), Vector2(0, 14), Vector2(7, 9), Vector2(9, -7)]), IRON, 2, true)
	draw_line(Vector2(0, -7), Vector2(0, 12), Color("#fff1bb") if lit else IRON, 2, true)

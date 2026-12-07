extends Node2D

# The same five station signals illuminate the trail and the village receiving line.
const FLAGS := [
	"entry_route_marker_repaired", "glacier_melt_beacon_lit", "highland_wind_vane_calibrated",
	"ice_cave_blue_lantern_relit", "summit_cable_winch_started",
]
const STATIONS := ["山口", "营地", "风门", "矿井", "缆车"]
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
var lamp: Hardware
var station := 0
var hanging := false
var lit := false

func _ready() -> void:
	lit = GameManager.has_story_flag(FLAGS[station])
	GameManager.story_flag_changed.connect(_on_flag_changed)
	lamp = Hardware.new()
	lamp.part = Hardware.Part.PENDANT if hanging else Hardware.Part.POST
	lamp.grounded = not hanging
	lamp.position = Vector2(0, 32) if hanging else Vector2(-22, 45)
	add_child(lamp)
	lamp.set_lit(lit)

func _on_flag_changed(flag: String, value: bool) -> void:
	if flag == FLAGS[station]:
		lit = value
		lamp.set_lit(lit)

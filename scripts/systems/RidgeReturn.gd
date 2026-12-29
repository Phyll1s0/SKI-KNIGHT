extends "res://scripts/patrol/WaysideMouth.gd"

const DOOR := preload("res://scenes/systems/RescueDoor.tscn")
enum { MAIL, CLOCK, SAIL }

var facade: int
var deck: PackedVector2Array


static func install(wing: Node2D, rooms: Array[Dictionary], source: String, floor_line: PackedVector2Array,
		x: float, style: int, target: String, foot: Vector2) -> void:
	var map := wing.get_parent()
	var mouth := new()
	mouth.facade = style
	mouth.deck = floor_line
	var door := DOOR.instantiate()
	door.name = ["BagReturn", "ClockReturn", "SailReturn"][style]
	door.position = Vector2(x, preload("res://scripts/systems/RidgeContour.gd").height_at(floor_line, x))
	door.fit_mouth(mouth)
	door.rider = wing.rider
	door.into_wall = true
	door.park_on_arrival = true
	door.passage_verb = "回山脊"
	wing.add_child(door)

	# RescueDoor needs only a floor position at the far end, never a second trigger.
	var landing := Area2D.new()
	landing.name = str(door.name) + "Landing"
	landing.position = map.to_local(foot)
	landing.collision_layer = 0
	landing.collision_mask = 0
	landing.monitoring = false
	landing.monitorable = false
	map.add_child(landing)
	door.other = landing
	for room in rooms:
		if room.id == source:
			var edge: Dictionary = map.make_room_exit(source + "_descent", door.global_position, "down", target, "shortcut")
			edge.passage_peer = landing.global_position
			edge.survey_at_mouth = true
			room.exits.append(edge)
			return


func _ready() -> void:
	set_physics_process(false)
	arch = Polygon2D.new()
	arch.name = "Lintel"
	if facade == SAIL:
		_fit(2, deck, _landmark(2, 1), 148.0, true)
		light.set_shader_parameter("destination", preload("res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png"))
	else:
		_fit(0, deck, _post_arch(Arch.HORN if facade == MAIL else Arch.CLOCK), 168.0, true)
		light.set_shader_parameter("destination", preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png"))
	light.set_shader_parameter("sight", Vector2(0.52, 0.53))
	light.set_shader_parameter("returning", true)

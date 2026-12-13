extends "res://scripts/systems/RescueDoor.gd"

var connection: Dictionary
var circuit: Node2D


func _ready() -> void:
	caption = connection.name
	unlock_flag = connection.lock
	missing_part = connection.get("hint", "另一端还拴着。")
	passage_verb = "穿过"
	into_wall = true
	timber_hatch = circuit.encounter_chapter in [1, 3, 4]
	return_mark = connection.returning
	depth_marks = 0 if connection.deep else (2 if connection.get("spine", false) else 1)
	super._ready()
	if connection.deep:
		# A recess in the actual hillside, not an unexplored marker on the map.
		$Bell.hide()
		mouth.modulate = Color("#9baeb9")
		mouth.scale = Vector2.ONE * 0.76
	if connection.has("part"):
		socket = preload("res://scripts/systems/TrailRelics.gd").mount(
			self, connection.part, Vector2(47, -66), 36
		)
		_refresh()


func use_focused() -> void:
	if not can_focus():
		return
	if locked():
		NotificationManager.show_item_acquired(missing_part, "")
		return
	circuit.depart(self)

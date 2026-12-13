extends "res://scripts/systems/RescueDoor.gd"

const Prints := preload("res://scripts/systems/SignalArch.gd")
var arch: Sprite2D
var connection: Dictionary
var circuit: Node2D


func _ready() -> void:
	caption = connection.name
	unlock_flag = connection.lock
	missing_part = connection.get("hint", "另一端还拴着。")
	passage_verb = "滑降" if connection.has("downhill") else "穿过"
	into_wall = true
	timber_hatch = circuit.encounter_chapter in [1, 3, 4]
	return_mark = connection.returning or connection.has("downhill")
	depth_marks = 0 if connection.deep else (2 if connection.get("spine", false) else 1)
	super._ready()
	if connection.has("coach"):
		mouth.hide()
		$Bell.hide()
		passage_verb = "回山路"
		preload("res://scripts/patrol/MailCoach.gd").park(self)
		_refresh()
	elif connection.has("chute") or get_parent().route.category == preload("res://scripts/patrol/PassBook.gd").DESCENT:
		mouth.hide()
		$Bell.hide()
		var chapter: int = circuit.encounter_chapter
		arch = Prints.place(self, chapter - 1, [203, 212, 225, 214, 225][chapter - 1], -4)
		get_parent().seat_arch(arch, position)
	elif connection.deep:
		# A recess in the actual hillside, not an unexplored marker on the map.
		$Bell.hide()
		mouth.modulate = Color("#9baeb9")
		mouth.scale = Vector2.ONE * 0.76
	if connection.has("part"):
		socket = preload("res://scripts/systems/TrailRelics.gd").mount(
			self, connection.part, Vector2(47, -66), 36
		)
		_refresh()


func _refresh() -> void:
	super._refresh()
	if connection.has("chute"):
		var closed := not visible
		visible = not locked()
		if arch and closed and visible:
			var day := arch.modulate
			arch.modulate = Color("#90a5b900")
			create_tween().tween_property(arch, "modulate", day, 0.45)


func can_focus() -> bool:
	return visible and super.can_focus()


func use_focused() -> void:
	if not can_focus():
		return
	if locked():
		NotificationManager.show_item_acquired(missing_part, "")
		return
	circuit.depart(self)

extends Node2D
class_name RoomDebugOverlay

var map_root: Node2D = null
var _font: Font = null

func _ready() -> void:
	z_index = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = SceneManager.get_ui_font()

func _process(_delta: float) -> void:
	visible = GameManager.developer_mode_enabled and GameManager.developer_room_debug_visible
	if visible:
		queue_redraw()

func _draw() -> void:
	if map_root == null:
		return
	var rooms: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("map_room"):
		if not map_root.is_ancestor_of(node) or not node.has_method("get_room_data"):
			continue
		var data: Dictionary = node.call("get_room_data")
		rooms.append(data)
	for room in rooms:
		var room_id := String(room.get("id", ""))
		var room_rect: Rect2 = room.get("rect", Rect2())
		var camera_rect: Rect2 = room.get("camera_rect", Rect2())
		var is_current := room_id == GameManager.current_room_id
		if is_current:
			draw_rect(room_rect, Color(0.18, 0.86, 0.52, 0.10), true)
		draw_rect(
			room_rect,
			Color(0.30, 1.0, 0.62, 0.96) if is_current else Color(1.0, 0.72, 0.22, 0.82),
			false,
			3.0 if is_current else 2.0
		)
		if camera_rect.size.x > 0.0 and camera_rect.size.y > 0.0:
			draw_rect(camera_rect, Color(0.32, 0.72, 1.0, 0.74), false, 1.5)
		if _font != null:
			draw_string(
				_font,
				room_rect.position + Vector2(8, 18),
				"%s  %.0fx%.0f" % [room_id, room_rect.size.x, room_rect.size.y],
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				13,
				Color(0.95, 1.0, 0.82, 0.96)
			)
	_draw_room_overlaps(rooms)
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node2D:
		draw_circle((players[0] as Node2D).global_position, 9.0, Color(1.0, 0.22, 0.24, 0.92))

func _draw_room_overlaps(rooms: Array[Dictionary]) -> void:
	for first_index in range(rooms.size()):
		var first_rect: Rect2 = rooms[first_index].get("rect", Rect2())
		for second_index in range(first_index + 1, rooms.size()):
			var second_rect: Rect2 = rooms[second_index].get("rect", Rect2())
			var overlap := first_rect.intersection(second_rect)
			if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
				continue
			draw_rect(overlap, Color(1.0, 0.12, 0.18, 0.22), true)
			draw_rect(overlap, Color(1.0, 0.22, 0.28, 0.94), false, 2.0)

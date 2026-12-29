extends "res://tests/FoldedPassAudit.gd"

const Shores := preload("res://scripts/patrol/IceRead.gd")
const Buttons := preload("res://tests/HomecomingAudit.gd").BUTTONS
var rides := 0
var _pad := OS.get_cmdline_user_args().has("controller")


func _key(key: Key, down: bool) -> void:
	if not _pad:
		super._key(key, down)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = Buttons[key]
	event.pressed = down
	Input.parse_input_event(event)


func _isolated() -> bool:
	var profile := OS.get_user_data_dir().get_file()
	if not profile.begins_with("Skiknight-Campaign-QA-") or profile == "Skiknight-Campaign-QA-" \
			or DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or Engine.physics_ticks_per_second != 60:
		return false
	for index in range(1, SaveSystem.SLOT_COUNT + 1):
		if FileAccess.file_exists(SaveSystem.slot_path(index)):
			return false
	return get_tree().current_scene == self and not SaveSystem.has_save()


func _run() -> void:
	if not _isolated():
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	var book := preload("res://scripts/patrol/RimeBook.gd").new()
	for key in ["flood_lamp", "spill_ice"]:
		var room: Dictionary = book.routes[key]
		var turn: Dictionary = room.switchback
		_expect(turn.glaze == (key == "flood_lamp"), key + " wrong crossing type")
		label = key
		for reverse in [false, true]:
			await _cross_cut(room, reverse, false)
			await _cross_cut(room, reverse, true)
		for gate in room.ports:
			if gate.has("turn"):
				await _turn("RimeWorks", book, room, gate)
	_hold([])
	_expect(rides == 8 and trips == 2, "short test run")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("ICE_READ_AUDIT_OK rides=", rides, " gates=", trips, " controller=", _pad)
	get_tree().quit(0 if failures.is_empty() else 1)


func _cross_cut(room: Dictionary, reverse: bool, intentional_miss: bool) -> void:
	var turn: Dictionary = room.switchback
	var rail: PackedVector2Array = turn.far if reverse else turn.near
	var target: PackedVector2Array = turn.near if reverse else turn.far
	var direction: int = turn.side if reverse else -turn.side
	var lip: Vector2 = rail[-1 if direction > 0 else 0]
	var far_lip: Vector2 = target[0 if direction > 0 else -1]
	var span := absf(far_lip.x - lip.x)
	_expect(span == 191.0 and absf(far_lip.y - lip.y) == 33.0, label + " changed gap")
	var start: float = lip.x - direction * (64 if intentional_miss else 218)
	GameManager.clear_room_progress()
	if not await _camp("RimeWorks", room, start, rail):
		return
	var hill = rider.get_parent().active
	var shore = hill.get_node_or_null("GlacialShores")
	if not is_instance_valid(shore):
		_miss("missing treatment")
		return
	var count: int = hill.get_child_count()
	Shores.dress(hill)
	_expect(count == hill.get_child_count() and shore.get_child_count() == 0
			and shore.is_visible_in_tree() and shore.z_index == -2, label + " displaced or interactive shore")
	var west: PackedVector2Array = turn.far if turn.side > 0 else turn.near
	var east: PackedVector2Array = turn.near if turn.side > 0 else turn.far
	_expect(shore.banks == [west, east] and shore.catchment == turn.recovery
			and shore.glazed == turn.glaze, label + " shore is not on these ledges")
	var panels: Array[CanvasItem] = []
	var other := 0
	for block in hill.get_children():
		if not block.is_in_group("fracture_ice"):
			continue
		var paint = block.get_node_or_null("Visual/TrappedAir")
		# Each room also has a different, unmarked high ice bridge.
		if block.position.x < west[-1].x or block.position.x > east[0].x:
			other += 1
			_expect(paint == null, label + " unrelated ice panel was marked")
			continue
		if not is_instance_valid(paint):
			_miss("missing panel")
			return
		panels.append(paint)
		var face: Rect2 = block.collision.shape.get_rect()
		var basis: Transform2D = block.transform * block.collision.transform
		var left := basis * face.position
		var right := basis * (face.position + Vector2.RIGHT * face.size.x)
		var joint := west[-1].lerp(east[0], 0.5)
		var eastern := left.x > west[-1].x + 1.0
		_expect(block.collision.one_way_collision and not block.collision.disabled
				and left.distance_to(joint if eastern else west[-1]) < 0.1
				and right.distance_to(east[0] if eastern else joint) < 0.1, label + " displaced ice contact")
		_expect(block.visual.get_child_count() == 1 and paint.get_child_count() == 0
				and paint.is_visible_in_tree() and paint.east == eastern and is_equal_approx(paint.width, face.size.x)
				and paint.position == block.visual.polygon[0] and paint.position == face.position,
				label + " floating or duplicated ice paint")
	_expect(other > 0 and panels.size() == (2 if turn.glaze else 0), label + " wrong pane count")
	var hp := GameManager.player_hp
	var steer := KEY_A if direction < 0 else KEY_D
	var guide := Guide.new()
	guide.attach(self, false)
	var hidden := 0
	var open_hole := false
	var stepped := false
	var airborne := 0
	var on_surface := 0
	var slide_contacts := 0
	if intentional_miss and turn.glaze:
		await guide.coast(lip.x + direction * 68)
		_hold([KEY_S])
	else:
		_hold([steer])
	var jumped := false
	var landed := false
	for tick in 164:
		await _frames(1)
		var pos: Vector2 = rider.position - room.origin + BOOTS
		var along: float = direction * (pos.x - lip.x)
		if not rider.is_on_floor():
			airborne += 1
		if along > 22 and along < span - 22:
			var y := lerpf(lip.y, far_lip.y, along / span)
			if rider.is_on_floor() and absf(y - pos.y) < 3.0: on_surface += 1
			for i in rider.get_slide_collision_count():
				if rider.get_slide_collision(i).get_collider().is_in_group("fracture_ice"):
					slide_contacts += 1
		if not intentional_miss and not turn.glaze and not jumped and along > -55.0:
			_hold([steer, KEY_SPACE])
			jumped = true
		if jumped and along > 102:
			_hold([steer])
		for pane in panels:
			if not pane.is_visible_in_tree():
				hidden += 1
				if pane.get_parent().get_parent().collision.disabled:
					open_hole = true
			if pane.get_parent().get_parent()._breaking:
				stepped = true
		if intentional_miss and _on_bank(room, turn.recovery):
			landed = true
			break
		if not intentional_miss and _on_bank(room, target) and along > 244.0:
			landed = true
			break
	var foot: Vector2 = rider.position - room.origin + BOOTS
	_hold([KEY_S])
	_expect(landed and GameManager.player_hp == hp, "contact or damage at %s" % foot)
	if turn.glaze:
		if intentional_miss:
			_expect(stepped and open_hole, label + " stood on thin ice without breaking through")
		else:
			_expect(on_surface > 0, "fast line did not use the actual span")
			_expect(stepped, "the bridge supports the rider, including on a snapped downhill glide")
			_bridge_ink(room, panels)
		await _frames(200)
		_bridge_ink(room, panels)
		for pane in panels:
			_expect(pane.is_visible_in_tree() and not pane.get_parent().get_parent().collision.disabled,
					"pane / collision not restored")
	else:
		_expect(jumped != intentional_miss and airborne > 0 and on_surface == 0 and slide_contacts == 0,
				label + " unexpected support across the open cut")
	print("ICE_LINE ", label, " reverse=", reverse, " miss=", intentional_miss,
			" foot=", foot, " hp_delta=", GameManager.player_hp - hp, " panes=", panels.size(),
			" surface_frames=", on_surface, " hits=", slide_contacts, " stepped=", stepped, " air=", airborne, " hidden_samples=", hidden, " jump=", jumped, " landed=", landed)
	if landed: rides += 1


func _bridge_ink(room: Dictionary, panels: Array[CanvasItem]) -> void:
	for skin in panels:
		var block = skin.get_parent().get_parent()
		var face: Rect2 = block.collision.shape.get_rect()
		var toe: Vector2 = block.collision.to_global(face.position + Vector2.RIGHT * face.size.x * 0.5)
		_mapped_floor(rider.get_parent(), room.id, toe, not block.collision.disabled, "split bridge")

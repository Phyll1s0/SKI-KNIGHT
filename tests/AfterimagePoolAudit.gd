extends "res://tests/FirstAscentAudit.gd"

const Pool := preload("res://scripts/patrol/AfterimagePool.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
var cave: Node
var pool: Pool
var drop := 0.0


func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	cave = preload("res://scenes/maps/ChimeFault.tscn").instantiate()
	cave.area_title = ""
	get_tree().root.add_child(cave)
	get_tree().current_scene = cave
	rider = cave.get_node("Player")
	await _frames(8)
	rider.landed.connect(func(h: float): drop = maxf(drop, h))
	var flags := GameManager.story_flags.duplicate()
	var hp := GameManager.player_hp
	var gold := GameManager.gold
	var xp := GameManager.player_exp
	for room in cave.book.routes.values():
		_expect(room.has("pool_banks") == (room.id in ["vesper_dam", "bell_water"]), room.id + " pool")
	await _enter("vesper_dam", 2700, 21950)
	await _cross(5180)
	await _cross(2700)
	await _stop_at(3920)
	_hold([KEY_SPACE])
	await _frames(36)
	_expect(rider.position.y - cave.active.route.origin.y < 794 and not pool._ice.engaged,
			"jump through the unformed reflection")
	_hold([KEY_S])
	await _frames(48)
	_check_survey()
	_expect(_low(), "no invisible ice catches a jump from below")
	await _stop_at(2700)
	await _cross(5180, 3140)
	await _cross(2700, 4960)
	await _scrub(3140, 3545, 3575)
	await _stop_at(2700)
	_expect(_low(), "turn on the inverted crest and ski home")
	await _scrub(3140, 3545, 3575)
	_hold([KEY_SPACE])
	await _frames(38)
	_hold([KEY_S])
	await _frames(60)
	_check_survey()
	_expect(_low() and pool._cold == 0, "unweight the ice and land in the original water")
	await _stop_at(5180)
	await _cross(2700, 4960)
	await _enter("bell_water", 12900, 23650)
	await _cross(15720)
	await _cross(12900)
	await _cross(15720, 13210)
	await _cross(12900, 15500)
	await _scrub(13125, 13950, 14010)
	_check_survey()
	_expect(_low() and pool._cold == 0 and absf(rider.position.x - Pool.HEARTH) < 110,
			"losing speed over hot copper spills to the low road")
	await _stop_at(15720)
	await _cross(12900, 15500)
	await _enter("vesper_dam", 2700, 21950)
	await _cross(5180, 3140)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	await _leave_pool()
	_hold([])
	_expect(hp == GameManager.player_hp and drop < rider.fall_damage_height_threshold, "unsafe fall: " + str(drop))
	_expect(flags == GameManager.story_flags and gold == GameManager.gold and xp == GameManager.player_exp,
			"water changed a lock, collection or reward")
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("AFTERIMAGE_POOL_AUDIT_OK max_drop=", drop)
	get_tree().quit(int(not failures.is_empty()))


# Stage only the old snow approach on entering a room. All subsequent
# starts, turns and recoveries in that room use keyboard events.
func _enter(id: String, x: int, width: int) -> void:
	var room: Dictionary = cave.book.routes[id]
	_expect(room.width == width, id + " width")
	for gate in room.ports:
		var at: Vector2 = room.origin + gate.place + Vector2.UP * 26
		_expect(cave.book.settle_position(at) == at, id + " lost berth " + gate.target)
	_hold([KEY_S])
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, x) + Vector2.UP * 26)
	cave._refresh_room_membership()
	await _frames(12)
	pool = cave.active.get_node("AfterimagePool")
	_expect(_low() and not pool._ice.engaged and not pool._glow.visible, id + " stale ice on entry")


# The ice under the pump can disappear. The adjacent copper bank
# must still carry the board across its shallow joints on the way out.
func _leave_pool() -> void:
	var bank: PackedVector2Array = pool.banks[1]
	var start := Land.foot(bank, bank[0].x + 39)
	_hold([KEY_S])
	rider.travel_rescue_passage(pool.to_global(start + Vector2.UP * 26))
	await _frames(12)
	_hold([KEY_D])
	for tick in 120:
		await _frames(1)
		var foot := pool.to_local(rider.global_position) + Vector2.DOWN * 24
		if not rider.is_on_floor() or absf(foot.y - Land.foot(bank, foot.x).y) > 6:
			_expect(false, "lost copper bank at " + str(foot))
			return
		if foot.x > bank[-1].x - 38:
			return
	_expect(false, "could not leave the copper lip")


func _low() -> bool:
	var foot := pool.to_local(rider.global_position) + Vector2.DOWN * 24
	return rider.is_on_floor() and absf(foot.y - Land.foot(cave.active.ground, foot.x).y) < 6


func _on_ice() -> bool:
	return rider.is_on_floor() and rider._underfoot() == pool._ice


func _check_survey() -> void:
	var id: String = cave.active.route.id
	var survey = cave.get_node("HUD/Minimap")._survey
	var runs: Array = survey.floor_runs(id)
	var ink: Array = survey.inked_runs(cave.scene_file_path, id)
	var solid_seen := false
	for i in pool._faces.size():
		var a := pool.to_global(pool.channel[i])
		var b := pool.to_global(pool.channel[i + 1])
		var expected := not pool._faces[i].disabled
		_expect(runs.has([a, b, false]) == expected, "%s floating ice panel %d" % [id, i])
		var mid := (a + b) * 0.5
		if GameManager.chart_shows(cave.scene_file_path, id, mid):
			var visible := ink.any(func(edge: Array):
				return Geometry2D.get_closest_point_to_segment(mid, edge[0], edge[1]).distance_to(mid) < 0.1)
			_expect(visible == expected, "%s stale ink over water at %d" % [id, i])
			solid_seen = solid_seen or visible
	_expect(solid_seen == pool._ice.engaged, id + " missing contact over water")


func _check_cast(x: float) -> void:
	_check_survey()
	var at := pool.to_global(Land.foot(pool.channel, x))
	var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 8, at + Vector2.DOWN * 8,
			1, [rider.get_rid()])
	var hit := pool.get_world_2d().direct_space_state.intersect_ray(ray)
	var flow: Vector4 = pool.material.get_shader_parameter("flow")
	_expect(hit.get("collider") == pool and pool._glow.visible and flow.x < x and x < flow.y
			and flow.y - flow.x < 510, "expected local solid ice at %.1f" % x)


# The first skis cannot brake on ice. Stop on snow, then lean back
# against a slow glide. The cold arch turns us around; hot water gives way.
func _scrub(jump: int, stop: int, press: int) -> void:
	await _carry(KEY_D, jump)
	await _hop(KEY_D, 34)
	await _stop_at(stop)
	await _carry(KEY_D, press)
	_expect(_on_ice(), "missed the upper line at " + str(press))
	_hold([KEY_A])
	for i in 550:
		await _frames(1)
		if _low() or (pool._fire == 0 and rider.velocity.x <= 0):
			break
	if pool._fire == 0:
		_expect(_on_ice() and rider.velocity.x <= 0 and rider.position.x > 3650, "turn under load")


func _cross(end: int, jump := 0) -> void:
	var way := signf(end - rider.position.x)
	var key := KEY_D if way > 0 else KEY_A
	var ice := 0.0
	var wet := false
	var active := false
	var middle := (pool.channel[0].x + pool.channel[-1].x) * 0.5
	if jump:
		await _carry(key, jump)
		await _hop(key, 34)
	_hold([key])
	for tick in 900:
		var before := rider.position.x
		await _frames(1)
		active = active or pool._ice.engaged
		wet = wet or rider.snow_contact.surface == Patch.SLUSH
		if _on_ice():
			ice += absf(rider.position.x - before)
			if (before - middle) * way < 0 and (rider.position.x - middle) * way >= 0:
				_check_cast(middle)
		if (end - rider.position.x) * way < 220:
			break
	await _stop_at(end)
	var label := "%s to %d jump=%d ice=%.1f wet=%s" % [cave.active.route.id, end, jump, ice, wet]
	print("POOL ", label)
	_check_survey()
	_expect(_low() and not pool._ice.engaged, label + " missed the low rejoin")
	if jump:
		_expect(ice > pool.channel[-1].x - pool.channel[0].x - 30, label + " lost support")
	else:
		_expect(not active and wet and ice == 0, label + " changed valley")

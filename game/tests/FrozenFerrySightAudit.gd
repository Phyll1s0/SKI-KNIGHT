extends "res://tests/SkiTraversalAudit.gd"

const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Ferry := preload("res://scripts/patrol/FrozenFerry.gd")
const Ice := preload("res://scripts/patrol/ThinIce.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Prints := preload("res://scripts/patrol/QuarryRig.gd")
const Veil := preload("res://scripts/effects/CaveVeil.gd")

var map: Circuit
var rider: CharacterBody2D
var camera: Camera2D
var veil: Veil


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.steady_brake = true
	EquipmentManager.ensure_departure_goggles()
	map = preload("res://scenes/maps/RimeWorks.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	camera = rider.get_node("Camera2D")
	await _frames(8)
	for child in map.get_children():
		if child is Veil:
			veil = child
	for fast in [false, true]:
		if fast:
			EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
			EquipmentManager.equip(EquipmentManager.Slot.GOGGLES, 2)
			GameManager.set_story_flag("refit_wax_4")
			GameManager.set_story_flag("refit_lens_2")
			for skill in [SkillManager.Skill.PARALLEL_SKIING, SkillManager.Skill.BACK_FLIP, SkillManager.Skill.CARVING]:
				SkillManager.unlock(skill)
		await _frames(3)
		_expect(rider.max_ski_speed == (850 if fast else 580), "effective ski limit")
		for way in [1, -1]:
			await _ride("narrows", way)
			await _ride("boot_point", way)
			await _ride("boot_point", way, true)
			if not fast:
				await _check_bank(way)
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for error in failures:
		push_error(error)
	if failures.is_empty():
		print("FROZEN_FERRY_SIGHT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _window() -> Rect2:
	var frame := rider.get_viewport_rect()
	if veil and veil.visible:
		var center: Vector2 = veil.shade.get_shader_parameter("center_uv") * frame.size
		var half: Vector2 = veil.shade.get_shader_parameter("half_size")
		# The feather and local lamp flares do not count as a clear aperture.
		frame = frame.intersection(Rect2(center - half, 2 * half).grow(-10))
	return frame.grow(-6)


func _landmarks(parent: Node2D, toe: float, way: int, edge: float) -> Dictionary:
	var cues := {}
	for sprite in parent.get_children():
		if not sprite is Sprite2D:
			continue
		var ahead: float = (sprite.position.x - toe) * way
		if sprite.texture == Prints.SHEET and sprite.region_rect == Prints.PRINTS and ahead < 0:
			cues.prints = sprite
		if sprite.texture == Ferry.Art.SHEET and sprite.region_rect == Ferry.Art.POST:
			if ahead < 0:
				cues.post = sprite
			elif absf(sprite.position.x - edge) < 100:
				cues.mooring = sprite
	if parent is Ferry:
		cues.floe = parent.get_node("WestSample" if way > 0 else "EastSample")
	else:
		cues.blue = parent.get_node("WestBlueBank" if way > 0 else "EastBlueBank")
	return cues


func _check_bank(way: int) -> void:
	var hill := map.active
	var bank: PackedVector2Array = hill.route.high_span
	var toe := bank[0 if way > 0 else -1].x
	var ice := hill.get_node("WestBlueBank" if way > 0 else "EastBlueBank") as Sprite2D
	var setback := (toe - ice.position.x) * way
	var foot := Land.foot(hill.ground, ice.position.x)
	Input.action_press("brake")
	rider.travel_rescue_passage(hill.to_global(foot) + Vector2.UP * 26)
	await _frames(30)
	Input.action_release("brake")
	var snow: Patch = rider._underfoot()
	_expect(snow != null and snow.kind == Patch.POWDER and not rider._is_on_ice_surface()
			and is_zero_approx(rider.velocity.x) and ice.z_index < snow.z_index,
			"the sample behind the prints must remain powder underfoot")
	# Check the painted tip rather than the transparent corners of the atlas crop.
	var tip := Vector2(671, 600) if way > 0 else Vector2(1452, 584)
	tip -= ice.region_rect.get_center()
	if ice.flip_h:
		tip.x = -tip.x
	tip = ice.transform * (tip + ice.offset)
	var rise := Land.foot(hill.ground, tip.x).y - tip.y
	print("BLUE BANK ", ice.name, " toe=", toe, " local_bounds=", ice.transform * ice.get_rect(),
			" setback=", setback, " tip_above_snow=", rise)
	_expect(setback >= 300 and setback <= 350 and rise > 60 and ice.get_child_count() == 0,
			"exposed, decorative ice behind the drift")


func _ride(id: String, way: int, early := false) -> void:
	var thin := id == "narrows"
	var room: Dictionary = map.book.routes[id]
	var bank: PackedVector2Array = room.sections[0].bridge if thin else room.high_span
	var toe := bank[0 if way > 0 else -1].x
	var start := maxf(60.0, toe - way * 1650)
	Input.action_press("brake")
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, start) + Vector2.UP * 26)
	await _frames(60)
	Input.action_release("brake")
	_expect(map.active.route.id == id and rider.is_on_floor() and camera.is_current(), "approach " + id)
	var site := map.active.get_node("FrozenFerry") as Node2D if thin else map.active
	var pane: Ice
	var patch: Patch
	var edge: float
	if thin:
		for child in site.get_children():
			if child is Ice and (child.position.x < room.sections[0].mid) == (way > 0):
				pane = child
		edge = pane.position.x + (pane.span if way < 0 else 0.0)
	else:
		for strip in rider.snow_patches:
			if strip.kind == Patch.ICE and strip.bed == bank:
				patch = strip
		edge = patch.position.x - way * patch.half_width
	var cues := _landmarks(site, toe, way, edge)
	if thin:
		cues.shard = pane.get_node("BankShard")
	# Ignore the near-transparent first half of the blue ice feather.
	var lip := edge + way * (0 if thin else 60)
	var face := Rect2(Land.foot(bank, lip), Vector2.ZERO).expand(Land.foot(bank, lip + way * 48))
	face = face.grow_individual(0, 2, 0, 14)
	var action := "move_right" if way > 0 else "move_left"
	var takeoff := 113 if thin else 64
	if early:
		# Launch just clear of the drift. The standard board needs the
		# shorter west approach to reach the uphill end in one jump.
		takeoff = 455 if way > 0 and rider.max_ski_speed == 580 else 515
	var jump := -1
	var jumped_at := 0.0
	var speed := 0.0
	var peak := 0.0
	var seen := {}
	var blind_frames := 0
	var approach := {}
	var passed := -1
	var before := 0.0
	var tick := 0
	var frame := Engine.get_process_frames()
	var initial := camera.get_screen_center_position().x
	Input.action_press(action)
	for i in 800:
		await get_tree().physics_frame
		tick += 1
		var foot := site.to_local(rider.global_position).x
		speed = way * rider.velocity.x
		peak = maxf(peak, speed)
		if jump < 0 and (toe - foot) * way < takeoff and rider.is_on_floor():
			jumped_at = speed
			Input.action_press("jump")
			jump = tick
		if jump >= 0 and tick - jump == (42 if early else (9 if thin else 19)):
			Input.action_release("jump")
		if passed < 0 and (foot - edge) * way >= 0:
			passed = tick
		if (thin and pane._loaded) or (not thin and rider._underfoot() == patch):
			break
		before = speed
		# Sample only fresh camera frames. Discard the starting view, including
		# the interval while the camera is pinned to the west end of the room.
		if frame == Engine.get_process_frames():
			continue
		frame = Engine.get_process_frames()
		if tick < 30 or (camera.get_screen_center_position().x - initial) * way < 16:
			continue
		var view := _window()
		var canvas := site.get_global_transform_with_canvas()
		var material_visible := false
		if not seen.has("moving"):
			seen.moving = tick
		for key in cues:
			var sprite: Sprite2D = cues[key]
			var rect := sprite.get_global_transform_with_canvas() * sprite.get_rect()
			if sprite.is_visible_in_tree() and view.encloses(rect) and rect.position.y > 100:
				if not seen.has(key):
					seen[key] = tick
					approach[key] = roundi(speed)
				if key in ["floe", "shard", "blue"]:
					material_visible = true
		if not seen.has("lip") and view.has_point(canvas * Land.foot(bank, edge)):
			seen.lip = tick
		if view.encloses(canvas * face) and (pane._skin if thin else patch).is_visible_in_tree():
			material_visible = true
			if not seen.has("face"):
				seen.face = tick
		if seen.has("floe" if thin else "blue") and not material_visible:
			blind_frames += 1
		if thin and pane._skin.glint > 0 and not seen.has("ruts"):
			seen.ruts = tick
	Input.action_release(action)
	Input.action_release("jump")
	var label := "%s dir=%d cap=%d early=%s" % [id, way, rider.max_ski_speed, early]
	var hz := float(Engine.physics_ticks_per_second)
	var leads := {}
	for key in seen:
		leads[key] = snappedf((tick - seen[key]) / hz, 0.001)
	print("SIGHT ", label, " peak/jump/in=", Vector3(peak, jumped_at, before), " touch_speed=", speed,
			" jump=", jump, " edge=", passed, " touch=", tick, " seconds_to_touch=", leads,
			" cue_speeds=", approach, " zoom=", camera.zoom.x, " veil=", veil != null, " gaps=", blind_frames)
	_expect(tick < 800 and jump >= 0 and passed > 0 and peak >= rider.max_ski_speed - 1, "missed run " + label)
	_expect(seen.has("prints") and seen.has("face") and seen.has("lip"), "missing ice or prints " + label)
	if thin:
		_expect(seen.has("post") and seen.has("mooring") and seen.has("floe") and blind_frames == 0,
				"broken sample gap " + label)
		_expect(passed - seen.get("shard", tick) >= 0.65 * hz, "late upper sample " + label)
	else:
		# Footprints announce a safe bank, not the material of the high span.
		_expect(tick - seen.get("prints", tick) >= 0.65 * hz, "late footprints " + label)
		_expect(passed - seen.get("blue", tick) >= 0.65 * hz and blind_frames == 0,
				"late or interrupted blue ice preview " + label)

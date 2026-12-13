extends RefCounted

# A rider, not a teleporter. Only the ski, brake, jump, sword and use keys
# control movement. All waypoints are visible stations on the authored piste.
var trip
var map
var start := 0
var complete := false
var failed := false
var p: CharacterBody2D
var _strike := -100
var _hop := -100
var _last := 0


func attach(host, all_stops: bool) -> void:
	trip = host
	p = host.rider
	map = p.get_parent()
	complete = all_stops
	start = Engine.get_physics_frames()
	_last = start


func _fail(why: String) -> void:
	if failed:
		return
	failed = true
	var coords: String = str(p.position) if is_instance_valid(p) else "gone"
	print("RIDGE_FAIL ", why, " at ", coords, " in ", GameManager.current_room_id, " hp ", GameManager.player_hp)
	trip._hold([])
	trip.failures.append(why)


func _aim(x: float, keys: Array) -> void:
	var frame := Engine.get_physics_frames()
	for check in map.active.activities:
		var dx: float = check.pos.x - p.global_position.x
		var direction := signf(x - p.position.x)
		var approach := dx * direction
		if approach < 0 or approach > 290 or direction * p.velocity.x < 18:
			continue
		if check.kind == "log" and not check.down:
			if approach < 88 + absf(p.velocity.x) * 0.073 and frame - _strike > 24:
				_strike = frame
			elif (
				approach > 130
				and approach < 155
				and int(check.pos.x) % 3 == 1
				and frame - _hop > 84
				and p.is_on_floor()
			):
				_hop = frame
		elif check.kind == "bell" and not check.down and approach < 100 and frame - _strike > 24:
			_strike = frame
	if frame - _hop < 18:
		keys.append(KEY_SPACE)
	if frame - _strike < 3:
		keys.append(KEY_J)


func coast(x: float, radius := 12.0) -> void:
	if failed:
		return
	var bound := ceili(absf(x - p.position.x) / 2.7) + 425
	var stall := 0
	var prev := p.position
	for k in bound:
		if not is_instance_valid(p) or p._is_dead:
			_fail("lost before %.0f" % x)
			return
		var dx := x - p.position.x
		var v := p.velocity.x
		if absf(dx) < radius and absf(v) < 44 and p.is_on_floor():
			break
		var keys := [KEY_D if dx > 0 else KEY_A]
		if p.is_on_floor() and dx * v > 0 and absf(v) > 44 and v * v / 1730 > absf(dx) - 7:
			keys = [KEY_S]
		_aim(x, keys)
		trip._hold(keys)
		await trip._frames(1)
		stall = stall + 1 if is_instance_valid(p) and prev.distance_to(p.position) < 0.15 else 0
		if not is_instance_valid(p) or stall > 75:
			break
		prev = p.position
	trip._hold([KEY_S])
	await trip._frames(10)
	if not is_instance_valid(p) or absf(p.position.x - x) > maxf(28, radius):
		_fail("skis blocked before %.0f" % x)


func _land(x: float, lift: bool = false) -> void:
	if failed:
		return
	var dx := x - p.position.x
	var dir := KEY_D if dx > 0 else KEY_A
	if not lift:
		await trip._hop(dir, 18)
	for tick in 135:
		dx = x - p.position.x
		if tick > 3 and p.is_on_floor() and not lift:
			break
		if absf(dx) < 26:
			break
		var steering := KEY_D if dx > 0 else KEY_A
		if p.velocity.x * dx > 0 and absf(dx) < 60:
			steering = KEY_A if dx > 0 else KEY_D
		trip._hold([steering])
		await trip._frames(1)
	await coast(x)


func _approach(place: Vector2) -> void:
	if failed:
		return
	var field: Dictionary = map.active.route
	for section in field.sections:
		if not section.has("landing") or section.landing.distance_to(place) > 46:
			continue
		if section.has("steps"):
			var count := 0
			for target: Vector2 in section.steps:
				if count == 0:
					await coast(target.x)
					if failed:
						return
					if p.position.y - field.origin.y > target.y + 2:
						await trip._hop(KEY_S, 27)
						await coast(target.x)
				else:
					var previous: Vector2 = section.steps[count - 1]
					await coast(previous.x + signf(target.x - previous.x) * 72)
					await _land(target.x)
				count += 1
				if p.position.y - field.origin.y > target.y:
					_fail("step at %s" % target)
					return
		elif section.has("lower"):
			await coast(section.lower.x)
			if failed:
				return
			if section.act != map.book.WINCH:
				trip._hold([KEY_SPACE])
				await trip._frames(13)
			for step in 330:
				var lip := 22.0 if section.act == map.book.WINCH else 30.0
				if p.position.y <= field.origin.y + section.upper.y - lip:
					break
				await trip._frames(1)
			await _land(place.x, true)
		else:
			var end: Vector2 = section.bridge[0] if p.position.x < place.x else section.bridge[-1]
			await coast(end.x + 54 * signf(place.x - end.x))
			if failed:
				return
			await trip._hop(KEY_D if p.position.x < place.x else KEY_A, 24)
		break
	await coast(place.x)
	if not failed and absf(p.position.y - field.origin.y - place.y + 24) > 55:
		_fail("wrong level: wanted %s at %.0f" % [place, field.origin.y])


func use(flag: String, expect := true) -> void:
	if failed:
		return
	var info := {}
	for item in map.active.route.stops:
		if item.flag == flag:
			info = item
	if info.is_empty():
		_fail("missing stop " + flag)
		return
	await _approach(info.place)
	if failed:
		return
	await trip._tap(KEY_F)
	await trip._frames(16)
	var claimed := StoryLogManager.is_read(flag) if info.kind == "plate" else GameManager.has_story_flag(flag)
	if claimed != expect:
		_fail("use " + flag + " focused " + str(InteractionFocus.focused))


func door(target: String, expect := true) -> void:
	if failed:
		return
	if not map.active.gates.has(target):
		_fail("no link " + target)
		return
	var gate = map.active.gates[target]
	var previous: String = map.active.route.id
	await _approach(gate.connection.place)
	if failed:
		return
	if InteractionFocus.focused != gate:
		_fail("cannot reach " + target + ", instead " + str(InteractionFocus.focused))
		return
	await trip._tap(KEY_F)
	if target in ["east", "west"] and expect:
		return
	for tick in 114:
		if not p.is_traversing_depth() and p.is_on_floor():
			break
		await trip._frames(1)
	if map.active.route.id != target if expect else map.active.route.id != previous:
		_fail("cannot travel to " + target)
		return
	if expect:
		var now := Engine.get_physics_frames()
		print(
			"RIDGE ", previous, " > ", target, " hp ", GameManager.player_hp, " ", now - _last, " ", now - start
		)
		_last = now
	else:
		await trip._frames(17)


func guard(flag: String, side := 1) -> void:
	if failed or GameManager.has_story_flag(flag):
		return
	var enemy = map.active.actors[flag]
	await coast(enemy.position.x - 204 * side)
	if failed:
		return
	if not await trip._skirmish(str(map.active.name) + "/" + flag):
		_fail("lost to " + flag)


func pine() -> void:
	await door("post_yard")
	if complete:
		await use("post_sled_away", false)
		await door("post_incline", false)
	await door("timber_cut")
	if complete:
		await door("pine_cellar")
		await use("ash_sleeping")
		await door("timber_cut")
	await door("turn_basin")
	if complete:
		await sawmill()
	await door("sled_shop")
	await guard("post_courier_relief")
	await use("post_sled_runner")
	await door("post_yard")
	await use("post_sled_away")
	await door("post_incline")
	if complete:
		await use("post_winch_live")
		await door("saw_apron")
		await door("wind_fir")
		await door("forage")
		await use("undelivered_mail")
	else:
		await door("forage")
	await door("wind_fir")
	await door("white_mail")
	await coast(map.active.route.width - 265)


func sawmill() -> void:
	await door("saw_cradle")
	await use("wood_index")
	await door("lantern_crane")
	await door("kerf")
	await door("saw_bridge")
	await use("post_winch_gear")
	await door("resin_stacks")
	await door("lantern_room")
	await use("coal_names")
	await door("resin_stacks")
	await door("saw_cradle")
	await door("turn_basin")


func rime() -> void:
	if GameManager.player_hp * 3 <= GameManager.player_max_hp:
		await use("flume_spare")
	await door("horsehead")
	if complete:
		await use("rime_raised", false)
	await door("shingle")
	if complete:
		await use("level_nick")
	await door("flood_lamp")
	if complete:
		await door("lamp_well")
		await use("lamp_glove")
		await door("flood_lamp")
	await door("standpipe")
	await guard("rime_pipe_watch")
	await use("rime_gauge")
	await door("head_gate")
	await use("rime_inlet")
	await door("horsehead")
	await use("rime_raised")
	await door("spill_ice")
	await door("rime_flume")
	await door("vent_gorge")
	await door("loop_pool")
	await use("rime_balanced")
	await door("silt_mouth")
	await coast(map.active.route.width - 265)


func abbey() -> void:
	await door("weather_tower")
	if complete:
		await use("abbey_veered", false)
	await door("lee_breach")
	if complete:
		await use("tattered_sleeve")
	await door("slack_hall")
	if complete:
		await door("fold_closet")
		await use("inverted_sails")
		await door("blue_transom")
		await use("abbey_prism")
		await door("fold_closet")
		await door("slack_hall")
	await door("wind_vane_room")
	await guard("vane_sentinel")
	await use("abbey_vane")
	await door("canvas_gully")
	await door("window_return")
	await door("sail_spindle")
	await use("wind_pivot_free")
	await door("weather_tower")
	await use("abbey_veered")
	await door("storm_walk")
	await door("singing_roof")
	await use("wake_bell_moving")
	await door("wake_arch")
	await coast(map.active.route.width - 265)


func fault() -> void:
	await door("empty_cage")
	if complete:
		await use("fault_reversed", false)
	await door("east_bearings")
	var lens := GameManager.has_story_flag("abbey_prism")
	await use("prism_throws", lens)
	if lens:
		await door("lost_headroom")
		await door("tooth_cut")
		if complete:
			await door("hearth_bend")
			await use("handed_notes")
			await door("tooth_cut")
	else:
		await door("hearth_bend")
		if complete:
			await use("handed_notes")
		await door("tooth_cut")
	await door("ladle_yard")
	await guard("ladle_master")
	await use("chime_tongue")
	await door("gear_fall")
	await door("clockwell")
	await use("foundry_test_note")
	await door("empty_cage")
	await use("fault_reversed")
	await door("undertone")
	await door("strike_walk")
	await door("upstroke")
	await door("drawbar")
	if complete:
		await door("hammer_crypt")
		await use("forge_witness")
		await door("drawbar")
	await coast(map.active.route.width - 265)


func lune() -> void:
	await door("ring_seat")
	if complete:
		await use("lunar_drive", false)
	await door("blue_ladder")
	await door("meridian")
	if complete:
		await use("two_poles")
	await door("pale_caldera")
	await door("last_orbit")
	await guard("orbit_watcher")
	await use("moon_vernier")
	await door("dawn_scope")
	if complete:
		await door("shadow_box")
		await door("moon_eye")
		await use("plate_lune")
		await door("shadow_box")
		await door("dawn_scope")
	await door("shadow_cup")
	await door("brass_ridge")
	await door("east_eye")
	await use("focus_halo")
	await door("ring_seat")
	await use("lunar_drive")
	await door("axle_ledge")
	await door("crossbeam")
	if complete:
		await use("star_station")
	await door("wane_dock")
	await use("moon_descender")
	await coast(map.active.route.width - 265)

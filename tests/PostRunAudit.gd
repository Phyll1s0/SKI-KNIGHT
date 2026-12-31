extends "res://tests/FirstAscentAudit.gd"

const Pack := preload("res://scripts/systems/TrailPack.gd")
const Mail := preload("res://scripts/patrol/MailRelay.gd")
const Case := preload("res://scripts/systems/PatrolChest.gd")

# Approach at speed with no brake input or waypoint steering. The player
# stops on the painted timber, never because the test let go of the key.
var post
var trip := preload("res://tests/PatrolRider.gd").new()
var stops := 0
var resume := OS.get_cmdline_user_args().has("resume")
var returns := 0


func _run() -> void:
	if not await _start_journey(): return
	if not await _cross_pass("TestMap"): return
	if not await _cross_pass("GlacierMaze", [3200, 4410, 6630]): return
	_expect(GameManager.has_story_flag("forest_post_passed"), "the first lock is ahead")
	_expect(stops == 13, "all staffed landings")
	_expect(GameManager.player_hp == 100, "a deliberate clean line stays safe")
	if not await _valley(): return
	_expect(stops == 22 and GameManager.has_story_flag("rime_works_passed"), "all waterway landings")
	if not await _ride_haul(): return
	if not await _beat_lock(): return
	_expect(returns == (10 if resume else 0), "run continuously or reload all ten handoffs")
	await _frames(42)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("POST_RUN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _valley() -> bool:
	var camp: Node2D = rider.get_parent().get_node("DefaultSpawn")
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	var berth := Vector2(slot.get("respawn_x", 0), slot.get("respawn_y", 0))
	_expect(slot.get("respawn_scene") == rider.get_parent().scene_file_path and berth.distance_to(camp.position) < 2,
			"continue in the new valley before touching the first fire")
	await _rest(250)
	_expect(absf(GameManager.respawn_position.x - 250) < 2, "the first fire takes over from the entrance")
	# Skip the catch pan. Keep moving until the actual shutter, then
	# recover via the bivouac and the balloon without a spare pin.
	_hold([KEY_D])
	for tick in 3100:
		await _frames(1)
		if rider._is_dead:
			_fail("valley route")
			return false
		if rider.position.x > 8140 and absf(rider.velocity.x) < 1.0: break
	await _frames(30)
	_hold([])
	var pass_door = rider.get_parent().get_node("EastCirque/PassSnowDoor")
	_expect(absf(rider.position.x - pass_door.position.x) < 70 and InteractionFocus.focused == pass_door and InteractionFocus.caption.visible,
		"the skier at the shutter can see the return route")
	_expect(not pass_door.mouth.barrier.visible, "only the locked side is boarded")
	_expect(not GameManager.has_story_flag("glacier_weighbridge_lowered"), "the low trail is independent")
	print("POST_VALLEY ", rider.position, " HP: ", GameManager.player_hp)
	await _rest(5390)
	await _stop_at(5195)
	await _tap(KEY_F)
	_expect(not GameManager.has_story_flag("cirque_matches"), "clasp still missing")
	var chest = rider.get_parent().get_node("EastCirque/PatrolChest")
	_expect(chest.region_rect == Case.CLOSED and chest.clasp.region_rect.size.x == Case.Relics.STAR.size.x * 0.5,
		"the sealed matchbox shows just half a star")
	await _reach_balloon()
	_expect(InteractionFocus.focused == rider.get_parent().get_node("EastCirque/SoundingBalloon"), "launch above the valley")
	await _tap(KEY_F)
	_expect(not GameManager.has_story_flag("cirque_burner_lit"), "no spark")
	await _stop_at(7908)
	await _tap(KEY_F)
	await _frames(48)
	_expect(GameManager.current_room_id == "cirque_pass", "no haul pin yet")
	if not await _reverse_gallery(): return false
	await _stop_at(5195)
	_expect(chest.region_rect == Case.CLOSED and chest.clasp.region_rect == Case.Relics.STAR,
		"the guard completes the star but the lid waits for the rider")
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("cirque_matches"), "the patrol clasp opens the tin")
	_expect(chest.region_rect == Case.OPEN, "the empty matchbox stays open")
	await _rest(5390)
	await _ride_balloon()
	return await _take_hatch()


func _reverse_gallery() -> bool:
	await _carry(KEY_D, 8180)
	await _frames(32)
	_hold([])
	await _tap(KEY_F)
	await _frames(56)
	_expect(GameManager.has_story_flag("cirque_passage_open") and rider.position.x < 3550,
		"return via the workshop without braking short of the shutter")
	await _ride_glacier_lift()
	await _stop_at(2920)
	await _tap(KEY_F)
	await _stop_at(2800)
	await _hop(KEY_A, 28)
	await _stop_at(2552)
	await _carry(KEY_A, 2500)
	await _hop(KEY_A, 23)
	await _stop_at(2379)
	if rider.position.y > 300:
		_fail("missed the return landing")
		return false
	if not await _skirmish("GlacierGuard"): return false
	_expect(GameManager.has_story_flag("old_gallery_guard_broken"), "clasp from the gallery")
	await _stop_at(2315)
	var hp := GameManager.player_hp
	await _carry(KEY_D, 2428)
	await _stop_at(2448)
	_expect(GameManager.player_hp == hp and GameManager.current_room_id == "weigh_east_flume",
		"a clean drop into the flume, not onto the ice teeth")
	await _carry(KEY_D, 2510)
	await _hop(KEY_D, 30)
	await _stop_at(2820)
	_expect(GameManager.player_hp == hp, "room to jump the visible ice teeth")
	await _stop_at(3628)
	return true


func _ride_patrol(scene: String, entry_x := 0) -> bool:
	if entry_x > 0:
		await _stop_at(entry_x)
		await _tap(KEY_F)
	if not await _arrive(scene): return false
	post = rider.get_parent()
	trip.attach(self, false)
	if scene == "RimeWorks": return await _watercourse()
	await _weigh_cut()
	if not await _glide("post_yard"): return false
	if not await _glide("timber_cut", KEY_D, false): return false
	var mill := rider.position.x
	var sled = post.active.marks.post_sled_away
	_expect(sled.get_global_transform_with_canvas().origin.x > 0.0, "the stalled sled is still in view")
	await trip.use("post_sled_away", false)
	await _carry(KEY_D, int(mill) - 194)
	await _hop(KEY_D, 28)
	if not await _glide("post_incline", KEY_D, false): return false
	var locked = InteractionFocus.focused
	await _tap(KEY_F)
	await _frames(20)
	_expect(InteractionFocus.focused == locked and not rider.is_traversing_depth(), "no jumping the lock")
	await trip.door("timber_cut")
	if trip.failed: return false

	if not await _glide("turn_basin"): return false
	if not await _glide("timber_cut", KEY_A): return false
	if not await _glide("turn_basin"): return false
	if not await _glide("sled_shop"): return false
	await trip.guard("post_courier_relief", -1)
	await trip.use("post_sled_runner")
	if trip.failed: return false
	if not await _resume_post("sled_shop", "post_sled_runner"): return false
	_expect(GameManager.has_story_flag("post_sled_runner") and not GameManager.has_story_flag("post_sled_away"),
		"keep the runner without mending the sled")
	if not await _glide("post_yard", KEY_A): return false
	var silk: Sprite2D = post.active.dispatch_flag
	_expect(silk != null and silk.get_parent() == post.active.marks.post_sled_away.main
		and silk.is_visible_in_tree(), "the runner points back to the empty sled")
	if resume:
		var sill := rider.position
		await _frames(180)
		_expect(rider.position.distance_to(sill) < 3.0, "no downhill drift at the shop return")
	await trip.use("post_sled_away")
	if trip.failed: return false
	_expect(silk != null and silk.get_parent() == post.active.dispatch, "the departing sled kept its flag")
	if not await _resume_post("post_yard", "post_sled_away"): return false
	silk = post.active.dispatch_flag
	_expect(silk != null and silk.is_visible_in_tree() and silk.get_parent() == post.active.dispatch
		and not post.active.gates.timber_cut.has_node("RidgeStandard")
		and not post.active.gates.post_incline.has_node("RidgeStandard"), "one marked exit after dispatch")
	if not await _relay(): return false
	if not await _glide("east"): return false
	return await _arrive("GlacierMaze")


func _resume_post(room: String, landmark := "") -> bool:
	if not resume: return true
	_hold([])
	var scene: String = post.name
	var station: Node2D = post.active.get_node("MailRelay") if landmark.is_empty() else post.active.marks[landmark]
	var here := station.global_position
	if not SaveSystem.load_save():
		_fail("missing save in " + room)
		return false
	await SceneManager.scene_transition_finished
	if not await _arrive(scene): return false
	await _frames(30)
	post = rider.get_parent()
	var first := rider.position
	await _frames(180)
	_expect(rider.position.distance_to(first) < 3, "slid away from " + room + ": " + str(rider.position - first))
	if post.active.route.id != room or not rider.is_on_floor() or rider.position.distance_to(here) > 90:
		_fail("not back at " + room + ": " + str(rider.position) + " vs " + str(here))
		return false
	trip.attach(self, false)
	returns += 1
	print("POST_CONTINUE ", room, " ", rider.position)
	return true


func _relay() -> bool:
	if not await _glide("post_incline"): return false
	await trip.door("saw_apron", false)
	if trip.failed: return false
	if not await _resume_post("post_incline"): return false
	_check_bags(1)
	if not await _glide("forage"): return false
	if resume:
		await trip._approach(post.active.route.sections[2].landing)
	else:
		await trip.use("undelivered_mail")
	if trip.failed: return false
	_check_bags(2)
	if not await _resume_post("forage"): return false
	_check_bags(2)
	_expect(not post.active.get_node("MailRelay").is_physics_processing(), "empty rack on returning")
	if not await _glide("wind_fir"): return false
	if not await _glide("white_mail"): return false
	_check_bags(2) # The lower trail passes beneath, not through, the third bag.
	await trip.coast(post.active.route.outgoing.x + 120)
	_check_bags(0)
	if not await _resume_post("white_mail"): return false
	var east: Sprite2D = post.active.gates.east.get_node_or_null("RidgeStandard")
	_expect(east != null and east.is_visible_in_tree() and east.transform.x.x > 0
		and not east.material.get_shader_parameter("homeward"), "the eastern exit has its own forward flag")
	_check_bags(0)
	_expect(GameManager.has_story_flag("mail_sent_post_incline") and GameManager.has_story_flag("mail_sent_forage"),
		"delivered bags stay on the sled")
	_expect(not _has_receipt(), "last bag missing")
	await trip.door("wind_fir")
	if trip.failed: return false
	await trip.take_thermal()
	if trip.failed: return false
	if not await _resume_post("wind_fir"): return false
	_check_bags(1)
	await trip.door("white_mail")
	if trip.failed: return false
	await trip.coast(post.active.route.outgoing.x + 120)
	_check_bags(0)
	if resume:
		_expect(not StoryLogManager.is_read("undelivered_mail"), "no free journal entry for delivering mail")
		await trip.door("wind_fir")
		await trip.door("forage")
		await trip.use("undelivered_mail")
		await trip.door("wind_fir")
		await trip.door("white_mail")
		if trip.failed: return false
		await trip.coast(post.active.route.outgoing.x + 120)
	_expect(_has_receipt(), "three signatures on the prescription")
	await trip.coast(post.active.route.outgoing.x - 108)
	_expect(_has_receipt(), "no duplicate postscript on backtrack")
	return not trip.failed


func _has_receipt() -> bool:
	return String(StoryLogManager.get_entry("undelivered_mail").get("body", "")).count(Mail.RECEIPT) == 1


func _check_bags(count: int) -> void:
	var items := Pack.contents()
	print("POST_POUCH ", post.active.route.id, " ", Mail.carried(), " at ", rider.position)
	_expect(items.has("post_relay") == (count > 0), "hide empty stack")
	_expect(items.get("post_relay", {}).get("amount", 0) == count, "pending post: %d" % count)


func _watercourse() -> bool:
	if not await _glide("horsehead"): return false
	await trip.use("rime_raised", false)
	for target in ["shingle", "flood_lamp", "standpipe"]:
		if not await _glide(target): return false
	await trip.guard("rime_pipe_watch", -1)
	await trip.use("rime_gauge")
	if trip.failed or not await _resume_post("standpipe", "rime_gauge"): return false
	if not await _glide("head_gate", KEY_A): return false
	if not await _weir(true): return false
	if not await _resume_post("head_gate", "rime_inlet"): return false
	_expect(post.active.marks.rime_inlet.main.dial.visible, "barometer remains seated")
	await trip.door("wheel_loft")
	if trip.failed: return false
	var wheel = post.active.marks.rime_raised.main
	_expect(wheel.flow.get_shader_parameter("primed") and not wheel.running, "inlet primes the wheel")
	await trip.use("rime_raised")
	_expect(wheel.running, "wheel turns when engaged")
	if not await _resume_post("wheel_loft", "rime_raised"): return false
	_expect(post.active.marks.rime_raised.main.running, "the wheel still turns after continuing")
	await trip.door("horsehead")
	if trip.failed: return false
	_expect(post.active.marks.rime_raised.main.running, "the valley receives the same flow")
	await trip.door("wheel_loft")
	await trip.door("spill_ice")
	if trip.failed: return false
	if not await _glide("rime_flume", KEY_A): return false
	for target in ["vent_gorge", "loop_pool"]:
		if not await _glide(target): return false
	if not await _weir(false): return false
	if not await _resume_post("loop_pool", "rime_balanced"): return false
	var valve = post.active.marks.rime_balanced.main
	_expect(valve.material.get_shader_parameter("pressure") > 0.999, "the outlets keep flowing")
	await trip.door("silt_mouth")
	if trip.failed or not await _glide("east"): return false
	return await _arrive("GlacierMaze")


func _weir(jump: bool) -> bool:
	var route = post.active.route
	var flag: String = route.weir.flag
	var top: Vector2 = route.loft
	var bottom: Vector2 = route.weir.seat
	var steer := KEY_A if jump else KEY_D
	if not await _run_out(bottom.x, steer): return false
	var parked := rider.position
	_hold([steer])
	await _frames(144)
	if absf(parked.x - bottom.x) > 72 or rider.position.distance_to(parked) > 3.0:
		_fail("lost the waiting berth: " + flag + " at " + str(rider.position))
		return false
	if jump:
		_hold([KEY_SPACE])
		await _frames(32)
	_hold([])
	for tick in 250:
		if rider.position.y - route.origin.y < top.y - (0 if jump else 23) and (not jump or rider.is_on_floor()): break
		await _frames(1)
	await trip.coast(top.x)
	var station = post.active.marks[flag]
	if trip.failed or InteractionFocus.focused != station:
		_fail("missed valve " + flag)
		return false
	var valve = station.main
	_expect(is_zero_approx(valve.material.get_shader_parameter("pressure")), "still dry before release")
	var was := 0.0
	if jump:
		_expect(not valve.dial.visible, "gauge travels with the skier")
	else:
		was = valve.wheel.rotation
	await _tap(KEY_F)
	_expect(rider._current_anim_name == ("fit" if jump else "turn"), "the hand matches the mechanism: "+flag)
	await _frames(34)
	var filling: float = valve.material.get_shader_parameter("pressure")
	_expect(filling > 0.0 and filling < 1.0, "rising pressure follows the moving part")
	await _frames(36)
	_expect(GameManager.has_story_flag(flag), "release " + flag)
	if jump:
		_expect(valve.dial.visible and is_zero_approx(valve.dial.rotation), "gauge seated")
	else:
		_expect(valve.wheel.rotation - was > PI, "junction wheel opened")
	print("POST_VALVE ", flag, " wait offset ", parked.x - bottom.x)
	return true


func _weigh_cut() -> void:
	var bell = post.active.activities.filter(func(item): return item.kind == "rise")[0].obj
	var hook := roundi(bell.position.x)
	var crest := roundi(hook + bell.reach)
	await _carry(KEY_D, hook - 114)
	var start := Engine.get_physics_frames()
	await _carry(KEY_D, crest)
	var uncut := Engine.get_physics_frames() - start
	_expect(not bell.is_physics_processing() and is_zero_approx(bell.swing), "passing is not a strike")
	for stop in [true, false]:
		await _stop_at(hook - 666)
		await _carry(KEY_D, hook - 114)
		start = Engine.get_physics_frames()
		_hold([KEY_D, KEY_J])
		await _frames(3)
		await _carry(KEY_D, hook + 50)
		_expect(bell.is_physics_processing() and bell.swing != 0, "bronze rings on blade contact")
		if stop:
			_hold([KEY_D, KEY_S])
			await _frames(6)
			_expect(not bell.is_physics_processing(), "braking breaks the carry")
			continue
		await _carry(KEY_D, crest)
		var cut := Engine.get_physics_frames() - start
		print("POST_CREST ", uncut, " / ", cut, " ticks")
		_expect(cut < uncut * 0.8, "ring out of the dip faster")
		await _frames(3)
		_expect(not bell.is_physics_processing(), "no stored boost after the crest")


func _run_out(x: float, toward := KEY_D) -> bool:
	var hill = post.active
	var last := rider.position.x
	var still := 0
	var anchor := last
	for tick in 5900:
		var keys := [toward]
		# Every main approach now has a patrol. Jump or cut without braking.
		trip._aim(x, keys)
		_expect(KEY_S not in keys and keys[0] == toward, "no assisted braking at the sill")
		_hold(keys)
		await _frames(1)
		if rider._is_dead or not is_instance_valid(hill):
			_fail("lost in %s before %.0f at %.0f, HP %d" % [GameManager.current_room_id, x, last, GameManager.player_hp])
			return false
		# The one-way timber resolves up to a fraction of a pixel back
		# and forth. Require a stationary foot over the entire window,
		# not 25 individually small steps that could add up to a slide.
		if not rider.is_on_floor() or absf(anchor - rider.position.x) >= 1.0:
			anchor = rider.position.x
			still = 0
		else:
			still += 1
		last = rider.position.x
		if still >= 25: return true
	_fail("no stop before " + str(x))
	return false


func _glide(target: String, toward := KEY_D, enter := true) -> bool:
	var gate = post.active.gates[target]
	if gate.connection.has("turn"):
		var trace: Dictionary = post.active.route.switchback
		if not await _run_out(trace.heel.x, toward): return false
		var feet: Vector2 = rider.position - post.active.route.origin + Vector2.DOWN * 24
		if trace.mail:
			# Forward can now board the hoist before the 25 still-X ticks
			# expire. Check the live plank, not the snow it just left.
			var car = post.active.get_node("Funicular")
			if not car.postal_hoist or not car._on_deck(rider) or absf(feet.x - trace.heel.x) > 70:
				_fail("missed the postal hoist at " + str(feet))
				return false
			await trip.mail_hoist(trace)
		else:
			if feet.distance_to(trace.heel) > 70:
				_fail("wrong lower berth in " + post.active.route.id)
				return false
			await trip.climb_turn(trace)
		if trip.failed: return false
		toward = KEY_A if trace.side > 0 else KEY_D
	if not await _run_out(gate.position.x, toward): return false
	_hold([])
	if InteractionFocus.focused != gate or not InteractionFocus.caption.visible:
		_fail("missed " + target + ": " + str(rider.position))
		return false
	_expect(absf(rider.position.x - gate.position.x) < 70, "stop by the sill " + target)
	stops += 1
	if not enter: return true
	await _tap(KEY_F)
	if target == "east": return true
	await _frames(72)
	if post.active.route.id != target or rider.is_traversing_depth():
		_fail("wrong side of the door to " + target)
		return false
	return true

extends "res://tests/PassExtensionAudit.gd"

# The long line is played from a clean slot. Don't teleport to a fixture, set
# story flags or grant equipment: every tool must come from its own route.
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Kit := preload("res://scripts/systems/TrailHardware.gd")
const CACHE := preload("res://scripts/systems/HiddenCache.gd")
const LETTER := preload("res://scripts/systems/PaperNote.gd")
const TABLET := preload("res://scripts/systems/StoryStele.gd")
const PHOTO := preload("res://scripts/systems/GlassPlate.gd")
const WORKS := preload("res://scripts/systems/SummitWorkshop.gd")

var _carried := {}
var _seen := {}
var _targets := {}
var _reading := {}


func _collect_patrol() -> bool:
	return true

func _arrive(id: String) -> bool:
	if not await super._arrive(id):
		return false
	# The ledger and the last negative only appear on the return trip.
	if id == "IntroCabin" and rider.get_parent().has_node("Supper/Shutter"):
		_reading["home_negatives"] = id
	if id == "EndingVillage" and not GameManager.has_story_flag("descent_homecoming_complete"):
		return true
	if _seen.has(id):
		return true
	_seen[id] = true
	var world := rider.get_parent()
	if world.has_method("survey_routes"):
		# Distant ravines aren't all loaded at the same time. Check the
		# catalogue, not only the objects beneath the entry camera.
		for course in world.book.routes.values():
			for item in course.stops:
				if world.book.collectables.has(item.flag):
					if item.kind in ["plate","record"] or item.has("story"):
						_reading[item.flag] = course.id
					if item.kind != "plate":
						_targets[item.flag] = course.id
	for object in rider.get_parent().find_children("*", "Node2D", true, false):
		if object is CACHE:
			_targets[object._resolved_cache_id] = id
		elif object is LETTER or object is TABLET:
			_reading[object._resolved_entry_id] = id
		elif object is PHOTO:
			_reading[object.entry] = id
		elif object is WorldInteraction:
			_targets[object._resolved_id] = id
		elif object is WORKS:
			_targets[object.flag] = id
	return true


# A finished mechanism alone cannot prove that the rider ever carried
# its part. Check the pack at pickup and again after the whole journey.
func _track_part(key: String, taken: bool) -> void:
	if taken and key in Pack.INSTALLED and key in Pack.contents():
		_carried[key] = true


func _check_collection() -> void:
	const Story := preload("res://scripts/systems/BellChronicle.gd")
	_expect(Story.complete(), "every numbered leaf is recoverable in one journey")
	for id: String in Story.EARLY_TITLES:
		_expect(StoryLogManager.get_entry(id).get("title", "") == Story.EARLY_TITLES[id][1],
			"freshly collected pages already carry the current title: " + id)
	_expect(arrival_ticks.size() == 3, "return to the village after the summit")
	_expect(
		_seen.size() >= 14 and _targets.size() >= 54 and _reading.size() >= 40,
		"survey every chapter, both saddles and the village"
	)
	var data = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	const Finds := preload("res://scripts/systems/TrailFinds.gd")
	for key in Finds.ITEMS:
		_expect(data.story_flags.get(key, false), "keepsake was earned on the road: " + key)
	print("KEEPSAKES ", Finds.collected().size(), "/", Finds.ITEMS.size())
	var pack := Pack.contents()
	for part: String in Pack.INSTALLED:
		var receiver: String = Pack.INSTALLED[part]
		_expect(_carried.has(part), "never carried " + part)
		_expect(data.story_flags.get(receiver, false) and not pack.has(part), "undelivered part at " + receiver)
	var rooms := 0
	for zone in data.discovered_rooms.values():
		rooms += zone.size()
	_expect(rooms >= 371, "visit both saddle levels and the three upper drives: " + str(rooms))
	var survey := Achievements.survey
	_expect(survey.room_count == rooms and survey.targets.size() == _targets.size(),
		"archive mismatch: rooms %d/%d, objects %d/%d" % [rooms, survey.room_count, _targets.size(), survey.targets.size()])
	for key in survey.targets:
		_expect(_targets.has(key) and survey.targets.count(key) == 1, "one placed target: " + key)
	for key in _reading:
		_expect(survey.pages.has(key), "the page tally includes the inscription: " + key)
	var stored := survey.measure(data)
	for key in survey.CHECKLIST:
		_expect(stored[key].x == stored[key].y, "archive the entire category: " + key + " " + str(stored[key]))
	for medal in Achievements.MEDALS:
		_expect(Achievements.earned.has(medal[0]), "earn the medal on the road: " + medal[0])
	print("SUMMIT_MEDALS ", Achievements.earned.keys())
	var voice := preload("res://scripts/systems/RimSong.gd").new()
	voice.restore(data.story_log.get("moon_song"))
	_expect(voice.intervals.size() == 4 and voice.intervals == StoryLogManager.moon_song.intervals,
		"the village remembers this run's landing times")
	print("DISCOVERED_ROOMS ", rooms)
	var placed := 0
	for volume in Story.VOLUMES:
		for page in volume.slots:
			_expect(data.story_log.entries.has(page), "bind and save " + page)
			var origin: Array = data.story_log.entries.get(page, {}).get("origin", [])
			if origin.size() == 2 and GameManager.can_mark(origin[0], origin[1]):
				placed += 1
	_expect(placed >= 67, "preserve the places of all on-mountain notes: " + str(placed))
	for clue in preload("res://scripts/systems/EarlyTracks.gd").MEMORY:
		_expect(data.story_flags.get(clue, false), "see a glimpse on the collecting route: " + clue)
	for id in ["undelivered_mail","ash_sleeping","wood_index","coal_names","level_nick","lamp_glove",
			"tattered_sleeve","inverted_sails","spare_lining","handed_notes","forge_witness","two_poles","star_station","petal"]:
		var content := String(data.story_log.entries.get(id, {}).get("body", ""))
		_expect(content.length() >= 90 and content.get_slice("\n",0).length() <= 24,
				"a short audible image and a complete letter: " + id)
	for id in _targets:
		_expect(
			GameManager.has_story_flag(id) and data.story_flags.get(id, false),
			"retrieve and save " + id + " at " + _targets[id]
		)
	for id in _reading:
		_expect(
			StoryLogManager.is_read(id) and data.story_flags.get(StoryLogManager.get_read_flag(id), false),
			"read and save " + id + " at " + _reading[id]
		)
	for id in [
		"post_seals_joined",
		"post_sling_unlatched",
		"cast_hammers_caught",
		"cast_conductor_silenced",
		"glacier_speed_route_complete",
		"blizzard_tailwind_trial_complete",
		"armored_bear_hidden_challenge_complete",
		"rescue_flag_run_prize",
		"rescue_crown_run_prize",
		"hidden_cache_trail_complete",
		"home_bell_answered",
		"moon_song_returned",
		"west_saddle_bell",
		"north_saddle_bell",
		"boss1_defeated",
		"boss2_defeated",
		"boss3_defeated",
		"final_boss_defeated",
		Kit.MOON_BEARING,
		Kit.SUN_BEARING
	]:
		_expect(GameManager.has_story_flag(id) and data.story_flags.get(id, false), "complete and save " + id)
	for flag in EquipmentManager.SIDE_KEEPERS:
		_expect(data.story_flags.get(flag, false), "defeat and save the side keeper: " + flag)
	for slot: EquipmentManager.Slot in EquipmentManager.KIT_ORDER:
		_expect(EquipmentManager.refit_rank(slot) == EquipmentManager.refit_limit(slot), "all refits " + str(slot))
		_expect(EquipmentManager.parts_available(slot) == 0, "all materials used " + str(slot))
	for id in SnowOathManager.OATH_ORDER:
		_expect(SnowOathManager.is_unlocked(id), "unlock " + id)
	print(
		"GRAND TOUR: ",
		_seen.size(),
		" regions, ",
		_targets.size(),
		" objects, ",
		_reading.size(),
		" inscriptions and plates, ",
		StoryLogManager.get_read_count(),
		" entries."
	)


# Use the real letters, including any extra lines earned in this run.
func _check_bound_pages() -> void:
	const Ink := preload("res://scripts/ui/SummitUI.gd")
	var book := get_tree().get_first_node_in_group("story_log_ui") as StoryLog
	_expect(book != null, "village journal available")
	if book == null:
		return
	book.open_log()
	for id in book.get_visible_entry_ids():
		book._by_id(id)
		var title := book._detail_title
		var face := title.get_theme_font("font")
		var pixels := title.get_theme_font_size("font_size")
		_expect(face == Ink.BRUSH_FACE and pixels >= 36, "hand-lettered journal title for " + id)
		_expect(book._detail_meta.get_theme_font("font") == Ink.PRINT_FACE
				and book._number.get_theme_font("font") == Ink.PRINT_FACE, "journal captions in print for " + id)
		_expect(face.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x <= title.size.x,
			"uncut title for " + id)
		var body := book._detail_body
		_expect(body.pages.size() == 1, "one numbered leaf, including its signature: " + id)
		if book._print.visible:
			_expect(book._print.position.y + book._print.size.y * book._print.scale.y < body.position.y,
				"illustration clears the letter: " + id)
		for i in body.pages.size():
			body.display(i)
			_expect(not body.pages[i].is_empty() and body.get_content_height() <= body.size.y,
				"complete lines on sheet %d of %s" % [i, id])
	book.close_log()


# The loose paper is wider than a bound page. Recheck its actual margins
# with the fully answered village letter, without changing any read flags.
func _check_loose_pages() -> void:
	var checked := 0
	for entry: Dictionary in StoryLogManager.read_entries.values():
		if entry.type != "纸条":
			continue
		var parts := String(entry.body).rsplit("\n\n", true, 1)
		_expect(parts.size() == 2, "signed letter: " + entry.id)
		if parts.size() < 2:
			continue
		var note := preload("res://scenes/systems/PaperNote.tscn").instantiate() as LETTER
		note.entry_id = entry.id
		note.entry_title = entry.title
		note.note_text = parts[0]
		note.signature_text = parts[1]
		add_child(note)
		note.note_panel.show()
		note.dim.show()
		for step in 5:
			await get_tree().process_frame
		var body := note.body_label
		# The painted bookmark on the right dips below the first baseline.
		var ribbon_left := note.note_panel.get_global_rect().end.x - 110.0
		_expect(body.get_global_rect().end.x < ribbon_left and note.title_label.get_global_rect().end.x < ribbon_left,
			"the title and first line clear the bookmark: " + entry.id)
		_expect(body.get_line_count() <= body.get_visible_line_count() and
				body.text.replace("\n", "") == note.note_text.replace("\n", ""), "full text: " + entry.id)
		_expect(note.note_panel.get_global_rect().end.y < note.fold.get_global_rect().position.y,
				"paper clears the closing action: " + entry.id)
		if entry.id == "rescue_knot_sketch":
			_expect(body.text.get_slice("\n", 2).length() > 4, "keep the final scarf clause together")
		note.free()
		checked += 1
	_expect(checked >= 18, "all field letters, including the village reply")


func _run() -> void:
	pad = OS.get_cmdline_user_args().has("controller")
	if not await _start_journey():
		return
	GameManager.story_flag_changed.connect(_track_part)
	if not await _cabin_and_viaduct():
		return
	if not await _weighhouse():
		return
	if not await _cirque():
		return
	if not await _first_lock():
		return
	if not await _wind_workshop():
		return
	if not await _reservoir():
		return
	if not await _return_with_double_jump():
		return
	if not await _last_post():
		return
	if not await _inspection():
		return
	if not await _chain_memory():
		return
	if not await _lost_wax():
		return
	if not await _both_hammers():
		return
	if not await _seal_and_return():
		return
	if not await _crown_workshop():
		return
	if not await _saddles_and_refits():
		return
	if not await _last_lock():
		return
	if not await _bell_reply():
		return
	_hold([])
	await _frames(24)
	_check_device()
	_check_collection()
	_check_bound_pages()
	await _check_loose_pages()
	if failures.is_empty():
		print("GRAND_TOUR_AUDIT_OK")
	else:
		push_error("; ".join(failures))
	get_tree().quit(0 if failures.is_empty() else 1)


func _to_courier() -> bool:
	await _take_letter()
	await _stop_at(172)
	await _hop(KEY_D, 27)
	await _stop_at(390)
	await _hop(KEY_D, 25)
	await _stop_at(550)
	await _hop(KEY_D, 26)
	await _use(784, "KnotSketch")
	if not await _cross_pass("TestMap"):
		return false
	await _roof_run()
	await _stop_at(1680)
	await _hop(KEY_D, 31)
	await _stop_at(1700)
	await _hop(KEY_A, 30)
	await _use(1660, "HiddenCacheTrainingPeak")
	await _use(1050)
	await _use(912)
	await _stop_at(1190)
	await _rest(3720)
	await _use(3940)
	await _slide(4150)
	await _hop(KEY_D, 22)
	await _stop_at(4320)
	if not await _skirmish("BellCourier"):
		return false
	await _use(4590)
	return true


func _carry_mailbag() -> void:
	await _use(6834, "Mailbag")
	_expect(GameManager.has_story_flag("viaduct_last_mailbag"), "bag from the platform")
	await _stop_at(6646)
	_hold([KEY_S])
	for i in 320:
		await _frames(1)
		if rider.is_on_floor() and rider.position.y > 813:
			break
	await _rest(6348)
	_expect(GameManager.has_story_flag("viaduct_mail_delivered"), "deliver at the post house")


func _cabin_and_viaduct() -> bool:
	if not await _to_courier():
		return false
	# Return below the courier. Countersteer at the draft so the rider
	# settles by the glacier tablet instead of crossing the roof above it.
	await _stop_at(3960)
	await _slide(4750)
	_hold([KEY_A])
	for i in 80:
		await _frames(1)
		if rider.is_on_floor() and rider.position.y > 742 and rider.position.x > 4820:
			break
	await _use(4930, "StorySteleGlacierPass")
	_expect(StoryLogManager.is_read("first_lock_pass_stone"), "read the tablet from the lower run")
	await _use(5050, "RepairFirstLockRouteMarker")
	_expect(GameManager.has_story_flag("entry_route_marker_repaired"), "restore the sign at the fork")
	await _stop_at(5064)
	await _return_fire()
	await _stop_at(5735)
	var lift = rider.get_parent().get_node("MailLift")
	_hold([KEY_S])
	for i in 810:
		await _frames(1)
		if rider.is_on_floor() and rider.position.y < 330 and lift.position.y < 350:
			break
	await _stop_at(6080)
	if not await _leave("TraverseTestMap", "PackTraverse"):
		return false
	await _stop_at(875)
	await _hop(KEY_D, 32)
	await _stop_at(2140)
	if not await _take_plate(Kit.SUN_BEARING, false):
		return false
	await _stop_at(230)
	if not await _leave("TraverseTestMap", "TestMap"):
		return false
	await _carry_mailbag()
	await _use(6010)
	await _use(6055, "DeepMouth")
	await _stop_at(5940)
	await _hop(KEY_D, 23)
	await _use(6366, "WoolRoll")
	await _use(6717)
	await _use(7320)
	await _use(6837)
	await _use(7750)
	if not await _cross_pass("GlacierMaze"):
		return false
	await _rest(250)
	return true


# Wait at the first lock stone. A deflection alone is not enough; the
# returning shot has to reach the turret.
func _return_fire() -> void:
	const Frost := preload("res://scripts/enemies/IceBall.gd")
	for tick in 480:
		if Achievements.earned.has("return_ice"):
			break
		var keys := [KEY_S, KEY_D]
		for shot in rider.get_parent().get_children():
			if shot is Frost and not shot.returned and shot.direction.x < 0 \
					and shot.global_position.distance_to(rider.global_position) < 97:
				keys.append(KEY_J)
				break
		_hold(keys)
		await _frames(1)
	_hold([KEY_S])
	await _frames(5)
	_expect(Achievements.earned.has("return_ice"), "play a return at the first lock stone")


func _weighhouse() -> bool:
	await _use(360, "StorySteleEntrance")
	await _stop_at(466)
	await _tap(KEY_F)
	await _tap(KEY_ENTER)
	await _tap(KEY_F)
	await _use(824)
	await _use(1420)
	await _stop_at(350)
	await _hop(KEY_D, 24)
	await _stop_at(620)
	await _use(1455, "ReleaseBeam")
	await _frames(58)
	await _hop(KEY_A, 26)
	await _stop_at(1290)
	await _stop_at(1720)
	await _hop(KEY_D, 13)
	await _stop_at(1730)
	await _hop(KEY_A, 28)
	await _use(1522)
	await _hop(KEY_D, 24)
	await _use(1752)
	await _slide(1655, KEY_A)
	await _hop(KEY_A, 17)
	await _use(1240)
	await _slide(1444)
	await _hop(KEY_D, 17)
	await _stop_at(1770)
	await _stop_at(2080)
	if not await _skirmish("GlacierGuard"):
		return false
	await _use(2020)
	await _stop_at(2315)
	await _hop(KEY_D, 26)
	await _slide(2562)
	await _hop(KEY_D, 26)
	await _stop_at(2802)
	await _hop(KEY_D, 26)
	await _use(3005)
	return true


func _cirque() -> bool:
	await _use(2920)
	await _stop_at(2670)
	await _stop_at(1550)
	await _stop_at(1380)
	# Before the first lock there is no edge hold on blue ice. Brake
	# through the glaze, then turn on the snow below the west flume.
	await _slide(980, KEY_A)
	_expect(rider._on_ice_surface and rider.velocity.x < 0, "cross the west blue ice")
	_hold([KEY_S])
	for tick in 180:
		await _frames(1)
		if rider.is_on_floor() and is_zero_approx(rider.velocity.x):
			break
	_expect(rider.is_on_floor() and is_zero_approx(rider.velocity.x) and not rider._on_ice_surface
			and rider.position.x > 325 and rider.position.x < 660 and rider.position.y < 780,
			"regain the edge below the ice before leaving the flume: " + str(rider.position))
	await _stop_at(3300)
	await _stop_at(2910)
	await _slide(391, KEY_A, 800)
	await _stop_at(466)
	await _tap(KEY_F)
	await _tap(KEY_ENTER)
	_expect(not get_tree().paused, "leave is default when out of stock")
	await _rest(250)
	await _use(680)
	await _use(970)
	await _stop_at(816)
	_hold([KEY_S])
	for i in 850:
		await _frames(1)
		if rider.is_on_floor() and rider.position.y < -2900:
			break
	await _use(1450)
	await _use(1688,"CopperSpool")
	await _use(2220)
	await _use(1683)
	await _use(2760)
	await _stop_at(2910)
	await _ride_glacier_lift()
	await _use(6700, "PilotLog")
	await _slide(7340)
	await _hop(KEY_D, 30)
	await _use(8140)
	await _stop_at(4320)
	await _hop(KEY_D, 32)
	await _use(4585)
	# Return to the west shoulder and ski the middle shelf in its own right.
	await _stop_at(3560)
	await _stop_at(3672)
	await _hop(KEY_D, 32)
	await _stop_at(4090)
	_expect(GameManager.current_room_id == "cirque_moraine", "land on the moraine above the sample")
	await _stop_at(4948)
	_expect(GameManager.current_room_id == "cirque_moraine", "cross to the far side of the ice bridge")
	await _stop_at(5580)
	await _use(5195)
	await _rest(5390)
	await _stop_at(int(preload("res://scripts/systems/TraverseLinks.gd").STOPS.GlacierMaze[2].x))
	if not await _leave("TraverseGlacierMaze", "PackTraverse"):
		return false
	await _stop_at(2800)
	if not await _leave("TraverseGlacierMaze", "GlacierMaze"):
		return false
	await _stop_at(6440)
	_hold([KEY_SPACE])
	for frame in 160:
		await _frames(1)
		if rider.position.y < 353:
			break
	await _use(7020, "SoundingBalloon")
	await _tap(KEY_F)
	await _frames(461)
	await _use(10454,"HaulPin")
	await _use(11050)
	await _use(11234,"WeatherCloth")
	await _stop_at(10040)
	await _tap(KEY_F)
	await _frames(472)
	await _slide(7340)
	await _hop(KEY_D, 30)
	await _stop_at(7750)
	return true


func _first_lock() -> bool:
	if not await _take_hatch():
		return false
	await _slide(439)
	await _hop(KEY_D, 30)
	await _stop_at(960)
	await _stop_at(1670)
	await _slide(1755)
	await _hop(KEY_D, 32)
	await _use(2268, "StorySteleDeepLock")
	await _use(3778, "LiftBrake")
	await _stop_at(4000)
	for i in 540:
		if rider.is_on_floor() and rider.position.y < -17120:
			break
		await _frames(1)
	await _hop(KEY_D, 26)
	await _slide(4190)
	await _hop(KEY_D, 32)
	await _use(4478)
	await _stop_at(3880)
	await _stop_at(2730)
	await _slide(2630, KEY_A)
	await _hop(KEY_A, 28)
	await _stop_at(1630)
	await _slide(1570, KEY_A)
	await _hop(KEY_A, 28)
	await _stop_at(840)
	if not await _court(696, "star_vault", "IceLynxBoss", "boss1_defeated"):
		return false
	await _leave_haul()
	# The eastern snow door puts the tailor within a short return trip.
	await _use(8140, "PassSnowDoor")
	await _stop_at(3628)
	if InteractionFocus.focused != rider.get_parent().get_node("ShopMerchantRight"):
		_fail("the glacier tailor is out of reach at " + str(rider.position))
		return false
	await _tap(KEY_F)
	await _tap(KEY_ENTER)
	if not EquipmentManager.is_cold_proof():
		_fail("the three swatches must make a coat before the wind")
		return false
	await _tap(KEY_F)
	await _use(3456, "WestSnowDoor")
	if not await _cross_pass("BlizzardHighlands"):
		return false
	await _rest(300)
	return true


func _wind_workshop() -> bool:
	await _use(946)
	await _use(1080)
	await _use(1768)
	await _use(2870)
	await _frames(32)
	await _tap(KEY_F)
	await _frames(25)
	await _stop_at(809)
	await _tap(KEY_SPACE)
	await _frames(106)
	await _use(719)
	await _stop_at(877)
	var high = rider.get_parent()
	_hold([KEY_S])
	for i in 380:
		if high._wind_timer >= 4.85 and high._wind_timer < 5.1:
			break
		await _frames(1)
	await _hop(KEY_D, 26)
	await _slide(1910)
	await _stop_at(2290)
	await _hop(KEY_D, 29)
	await _stop_at(2790)
	await _rest(3000)
	await _stop_at(2640)
	await _stop_at(2140)
	await _stop_at(1860)
	await _stop_at(1470)
	await _stop_at(2870)
	await _tap(KEY_F)
	await _frames(26)
	await _tap(KEY_F)
	await _frames(47)
	await _tap(KEY_F)
	await _frames(42)
	await _stop_at(3038)
	await _tap(KEY_SPACE)
	await _frames(102)
	await _rest(3000)
	await _stop_at(5460)
	await _use(5740)
	await _frames(43)
	await _stop_at(3825)
	await _hop(KEY_A, 31)
	await _stop_at(3550)
	await _stop_at(2420)
	await _hop(KEY_D, 26)
	await _use(3150)
	await _use(2745, "WorkshopGate0")
	await _frames(50)
	await _slide(910)
	await _hop(KEY_D, 24)
	await _stop_at(2170)
	await _workshop()
	return true


func _reservoir() -> bool:
	await _use(3550, "Gate1")
	await _frames(36)
	await _stop_at(3852)
	await _hop(KEY_A, 35)
	await _stop_at(3550)
	await _stop_at(2420)
	await _hop(KEY_D, 26)
	await _use(3500, "Well2")
	await _frames(42)
	await _use(6370, "GaugeBook")
	await _stop_at(6030)
	if not await _leave("TraverseBlizzardHighlands", "PackTraverse"):
		return false
	await _stop_at(4190)
	if not await _leave("TraverseBlizzardHighlands", "BlizzardHighlands"):
		return false
	var mouth = rider.get_parent().get_node("RescuePassage/TrailMouth")
	await _use(roundi(mouth.global_position.x), "TrailMouth")
	for i in 60:
		if not rider.is_traversing_depth():
			break
		await _frames(1)
	if GameManager.current_room_id != "rescue_sail_hall":
		_fail("missed the sail passage from the survey bridge: " + str(rider.position))
		return false
	await _use(4716, "DeepMouth")
	await _frames(43)
	await _stop_at(5850)
	await _hop(KEY_A, 30)
	await _use(4930, "Keepsake")
	await _use(4210, "RearExit")
	await _use(5486, "Witness")
	if not StoryLogManager.is_read("rescue_sail_record"):
		_fail("missing sail record in the loft: " + str(rider.position))
		return false
	await _use(6660, "InsideLatch")
	await _stop_at(5460)
	if GameManager.player_hp < GameManager.player_max_hp:
		await _tap(KEY_F)
	await _frames(9)
	await _stop_at(7790)
	var lake := rider.get_parent().get_node("SurveyLake")
	await _clear(lake.get_node("ShoreReel"), KEY_D)
	await _clear(lake.get_node("ReedReel"), KEY_D)
	await _stop_at(9730)
	await _tap(KEY_SPACE)
	for i in 80:
		if rider.position.y < 456:
			break
		await _frames(1)
	_expect(GameManager.current_room_id == "wind_spur", "reach the east draft before the keeper")
	await _clear(lake.get_node("DriftCaliper"), KEY_A)
	await _stop_at(8745)
	await _hop(KEY_A, 32)
	await _use(8330, "WindTrace")
	await _stop_at(9100)
	await _slide(9480)
	await _stop_at(9484)
	if GameManager.current_room_id != "wind_spur" or InteractionFocus.focused != rider.get_parent().get_node("RunMouth"):
		_fail("skated past the western lip of the updraft: " + str(rider.position))
		return false
	if not await _flag_course(true):
		return false
	if not await _court(7423, "wind_chapel", "FrozenGuardBoss", "boss2_defeated"):
		return false
	return true


func _reach_course() -> bool:
	if not await super._reach_course():
		return false
	# The pad line vaults the fan instead of reflecting it. If the abbey
	# left us hurt, take the west way down and ride the gauge back up.
	if not pad or rider.get_parent().name != &"BlizzardHighlands" or GameManager.player_hp * 2 >= GameManager.player_max_hp:
		return true
	var lake := rider.get_parent().get_node("SurveyLake")
	await _stop_at(8745)
	await _hop(KEY_A, 32)
	await _stop_at(8370)
	await _clear(lake.get_node("DriftCaliper"), KEY_A)
	await _rest(7715)
	await _use(7520, "RaiseLakeGauge")
	await _stop_at(7880)
	_expect(lake.has_node("GaugeDraft"), "the watchtower and water gauge open the return draft")
	await _tap(KEY_SPACE)
	await _frames(108)
	_expect(GameManager.current_room_id == "wind_spur", "gauge draft lands on the western lip")
	await _stop_at(8520)
	await _hop(KEY_D, 31)
	await _stop_at(9484)
	return true


func _return_with_double_jump() -> bool:
	await _use(7423, "CourtMouth")
	await _use(4350, "ChapelSpillway")
	await _stop_at(3108)
	await _tap(KEY_SPACE)
	await _frames(92)
	await _stop_at(2710)
	await _slide(2448, KEY_A)
	await _hop(KEY_A, 23)
	await _stop_at(1760)
	await _slide(1335, KEY_A)
	await _hop(KEY_A, 23)
	await _use(601, "Camera")
	await _stop_at(210)
	await _use(3788, "LakeSpillwayReturn")
	await _stop_at(5460)
	await _stop_at(7428)
	await _tap(KEY_F)
	_hold([KEY_S])
	for i in 650:
		if rider.position.y < 410 and rider.is_on_floor():
			break
		await _frames(1)
	await _stop_at(6030)
	if not await _leave("TraverseBlizzardHighlands", "PackTraverse"):
		return false
	await _stop_at(2375)
	await _stop_at(3182)
	if GameManager.player_hp < GameManager.player_max_hp:
		await _rest(3420)
	await _stop_at(2800)
	if not await _leave("TraverseGlacierMaze", "GlacierMaze"):
		return false
	await _stop_at(6440)
	_hold([KEY_SPACE])
	for i in 150:
		await _frames(1)
		if rider.position.y < 353:
			break
	await _stop_at(7340)
	await _hop(KEY_D, 24)
	await _use(8140)
	await _stop_at(3010)
	await _ride_glacier_lift()
	# Stop outside the archive turret's contact box, cut, then move in.
	await _stop_at(2728)
	for strike in 6:
		var sentry = rider.get_parent().get_node_or_null("Turret4")
		if not is_instance_valid(sentry) or sentry._is_dead:
			break
		_hold([KEY_A, KEY_J])
		await _frames(2)
		_hold([KEY_S])
		await _frames(32)
	await _stop_at(2480)
	_hold([KEY_SPACE])
	await _frames(28)
	_hold([])
	await _frames(4)
	_hold([KEY_SPACE])
	await _frames(32)
	await _use(2500, "PaperNoteGlacierArchive")
	await _use(2325, "HiddenCacheGlacierArchive")
	await _stop_at(2670)
	await _stop_at(1630)
	await _rest(250)
	await _stop_at(466)
	await _tap(KEY_F)
	await _tap(KEY_ENTER)
	if get_tree().paused:
		await _tap(KEY_F)
	_hold([KEY_A])
	if not await _arrive("TestMap"):
		return false
	_hold([])
	await _frames(24)
	await _stop_at(6350)
	await _stop_at(5200)
	await _stop_at(4825)
	await _hop(KEY_A, 30)
	await _stop_at(4550)
	_hold([KEY_SPACE])
	await _frames(28)
	_hold([])
	await _frames(4)
	_hold([KEY_SPACE])
	await _frames(32)
	await _use(4550, "HiddenCacheEntryObservatory")
	await _use(4700, "PaperNoteEntryObservatory")
	return true


func _check_post_bags(count: int) -> void:
	var post = rider.get_parent().get_node("LastPost")
	for i in post.MARKS.size():
		var collected: bool = i < count
		_expect(post.packed[i].get_parent() == post.get_node("DispatchRack"), "a distinct hook for each letter")
		_expect(post.packed[i].visible == collected and post.letters[i].visible != collected,
			"bag %d changes hooks after stamp %d" % [i, count])
	_expect(post.lens.slide.visible == (count == post.MARKS.size()), "only a full rack exposes the plate")


func _last_post() -> bool:
	_check_post_bags(0)
	await _use(4354, "PostArch")
	await _frames(51)
	await _stop_at(790)
	await _slide(899)
	await _hop(KEY_D, 31)
	await _stop_at(1410)
	await _stop_at(1970)
	_check_post_bags(1)
	await _stop_at(5990)
	_check_post_bags(2)
	await _stop_at(6988)
	_hold([KEY_S])
	for i in 520:
		if rider.is_on_floor() and rider.position.y < -16530:
			break
		await _frames(1)
	await _stop_at(5480)
	await _slide(5350, KEY_A)
	await _hop(KEY_A, 34)
	await _stop_at(4680)
	await _stop_at(3740)
	_check_post_bags(3)
	await _slide(3562, KEY_A)
	await _hop(KEY_A, 33)
	await _stop_at(2680)
	await _slide(2130, KEY_A)
	await _hop(KEY_A, 34)
	await _stop_at(470)
	_hold([KEY_S])
	for i in 520:
		if rider.is_on_floor() and rider.position.y < -17310:
			break
		await _frames(1)
	await _stop_at(1300)
	await _slide(1515)
	await _hop(KEY_D, 35)
	await _stop_at(2290)
	await _slide(2500)
	await _hop(KEY_D, 38)
	await _stop_at(3790)
	_check_post_bags(4)
	await _slide(3980)
	await _hop(KEY_D, 36)
	await _stop_at(5320)
	await _slide(5410)
	await _hop(KEY_D, 36)
	await _use(6688, "Camera")
	await _use(6978, "RoofDispatchReturn")
	await _frames(45)
	await _stop_at(6080)
	if not await _leave("TraverseTestMap", "PackTraverse"):
		return false
	await _stop_at(875)
	await _hop(KEY_D, 32)
	await _stop_at(2140)
	await _slide(2240)
	await _hop(KEY_D, 28)
	await _stop_at(4190)
	if not await _leave("TraverseBlizzardHighlands", "BlizzardHighlands"):
		return false
	await _stop_at(5350)
	await _stop_at(3510)
	if not await _cross_pass("IceCave"):
		return false
	await _rest(250)
	return true


func _inspection() -> bool:
	await _use(465, "StorySteleCaveEntry")
	await _use(750, "RelightBlueEntranceLantern")
	await _stop_at(855)
	_hold([KEY_D])
	for step in 100:
		if rider.position.x >= 885 and not rider.is_on_floor():
			break
		await _frames(1)
	await _stop_at(470)
	await _use(1410, "Trail0")
	await _frames(35)
	await _stop_at(765)
	_hold([KEY_S])
	for step in 940:
		if rider.is_on_floor() and rider.position.y < -951:
			break
		await _frames(1)
	await _hop(KEY_D, 21)
	await _stop_at(1170)
	await _stop_at(1760)
	await _hop(KEY_A, 25)
	await _stop_at(1690)
	await _use(1370, "WorkshopGate0")
	await _frames(45)
	await _slide(863)
	await _hop(KEY_D, 26)
	await _stop_at(1260)
	await _slide(1420)
	await _hop(KEY_D, 26)
	await _stop_at(2190)
	await _workshop()
	await _use(3550, "Gate1")
	await _frames(54)
	await _tap(KEY_F)
	await _frames(62)
	await _use(326, "Gate0")
	await _frames(32)
	await _use(935, "RefitCache")
	await _use(580, "Well2")
	await _frames(48)
	await _stop_at(1630)
	await _use(1840, "PaperNoteLastRecord")
	await _use(2070, "HiddenCacheUpperCave")
	await _use(2262, "SupplyPointUpperCave")
	await _stop_at(1466)
	await _draw_pair()
	await _clear_mine()
	await _stop_at(1585)
	await _slide(1674)
	await _hop(KEY_D, 25)
	await _rest(2150)
	await _use(2745, "TrailMouth")
	await _use(3114, "DeepMouth")
	await _frames(40)
	await _stop_at(2850)
	await _hop(KEY_D, 24)
	await _stop_at(3100)
	await _hop(KEY_D, 29)
	await _use(3595, "Keepsake")
	await _use(4395, "RearExit")
	await _use(3924, "Witness")
	await _use(5165, "InsideLatch")
	await _rest(3528)
	await _use(3676, "StorySteleCore")
	if not await _court(3860, "chain_crucible", "AvalancheGiantBoss", "boss3_defeated"):
		return false
	await _rest(3528)
	return true


func _chain_memory() -> bool:
	await _stop_at(3215)
	await _stop_at(2852)
	await _hop(KEY_A, 24)
	await _stop_at(2150)
	await _slide(1935, KEY_A)
	await _hop(KEY_A, 29)
	await _stop_at(1466)
	await _tap(KEY_SPACE)
	_hold([])
	await _frames(150)
	await _stop_at(1870)
	await _stop_at(2335)
	await _use(2780, "PaperNoteChainMemory")
	await _use(3020, "HiddenCacheChainMemory")
	await _stop_at(2048)
	await _stop_at(1466)
	await _stop_at(1800)
	await _stop_at(2050)
	await _stop_at(2136)
	_hold([KEY_S])
	for step in 740:
		if rider.is_on_floor() and rider.position.y < 1170 and rider.position.y > 1025:
			break
		await _frames(1)
	await _use(2650, "InspectionBox")
	await _stop_at(3286)
	var foundry := get_tree().current_scene.get_node("ChainFoundry")
	await _clear(foundry.get_node("IntakeBell"), KEY_D)
	await _clear(foundry.get_node("DieShell"), KEY_D)
	await _stop_at(6525)
	await _tap(KEY_F)
	await _stop_at(8276)
	var car := foundry.get_node("EchoHoist") as Node2D
	await _ride(car, true)
	await _wait_for_press()
	await _use(6880, "ReturnChime")
	await _use(7250, "ToneArch")
	await _frames(46)
	return true


func _lost_wax() -> bool:
	await _stop_at(1085)
	await _strike_note("casting_long_note")
	await _stop_at(3350)
	await _stop_at(5400)
	await _stop_at(7188)
	await _ferry(-16535)
	await _stop_at(6510)
	await _slide(6090, KEY_A)
	await _hop(KEY_A, 32)
	await _stop_at(5213)
	await _strike_note("casting_high_note", true)
	await _slide(4270, KEY_A)
	await _hop(KEY_A, 34)
	await _stop_at(3450)
	await _slide(2431, KEY_A)
	await _hop(KEY_A, 32)
	await _stop_at(840)
	await _ferry(-17356)
	await _stop_at(1700)
	await _slide(2096)
	await _hop(KEY_D, 35)
	await _slide(3270)
	await _hop(KEY_D, 31)
	await _stop_at(4270)
	await _slide(4756)
	await _hop(KEY_D, 34)
	await _slide(5930)
	await _hop(KEY_D, 34)
	await _stop_at(7058)
	return true


func _both_hammers() -> bool:
	await _tap(KEY_F)
	await _frames(52)
	var vault := get_tree().current_scene.get_node("Counterpoise")
	await _clear(vault.get_node("CoolingShell"), KEY_A)
	await _stop_at(1140)
	await _catch_hammer(vault.get_node("Bass"))
	await _stop_at(388)
	await _ferry(-19978)
	await _stop_at(931)
	await _slide(1500)
	await _hop(KEY_D, 32)
	await _slide(2460)
	await _hop(KEY_D, 35)
	await _stop_at(3520)
	await _stop_at(4173)
	await _ferry(-19299)
	await _stop_at(5740)
	await _clear(vault.get_node("SlagBell"), KEY_D)
	await _stop_at(9370)
	await _catch_hammer(vault.get_node("Treble"))
	await _stop_at(9924)
	await _ferry(-20005)
	await _stop_at(9375)
	await _slide(8695, KEY_A)
	await _hop(KEY_A, 32)
	await _slide(7760, KEY_A)
	await _hop(KEY_A, 34)
	await _stop_at(7248)
	await _tap(KEY_SPACE)
	await _frames(132)
	await _visit_supply(6698, vault.get_node("CoolWater"))
	await _stop_at(6260)
	await _stop_at(5945)
	await _ferry(-20070)
	await _stop_at(5048)
	await _tap(KEY_F)
	await _frames(40)
	if not await _maestro():
		return false
	await _use(1418, "Camera")
	await _use(1618, "FounderHomeReturn")
	await _frames(56)
	return true


func _seal_and_return() -> bool:
	var foundry := get_tree().current_scene.get_node("ChainFoundry")
	await _stop_at(4980)
	await _frames(49)
	await _hop(KEY_D, 30)
	await _stop_at(5240)
	await _slide(5410)
	await _hop(KEY_D, 31)
	await _use(6080, "CastMark")
	await _clear(foundry.get_node("Bell"), KEY_A)
	await _stop_at(5510)
	await _stop_at(6280)
	if not await _leave("TraverseIceCave", "NorthTraverse"):
		return false
	await _stop_at(2580)
	if not await _leave("TraverseIceCave", "IceCave"):
		return false
	var west_track := get_tree().current_scene.get_node("ChainFoundry")
	await _stop_at(6486)
	await _clear(west_track.get_node("Bell"), KEY_A)
	await _stop_at(4400)
	await _clear(west_track.get_node("IntakeBell"), KEY_A)
	await _use(3286, "DrumClutch")
	await _stop_at(3344)
	_hold([KEY_S])
	for i in 600:
		if rider.position.y <= 760:
			break
		await _frames(1)
	await _stop_at(3442)
	await _rest(3528)
	if not await _cross_pass("SnowyPeak"):
		return false
	await _rest(300)
	return true


func _crown_workshop() -> bool:
	await _use(460, "StorySteleSummitEntry")
	await _stop_at(902)
	await _tap(KEY_F)
	await _frames(50)
	var base_moon := 3600
	for mark in [[1035, KEY_D, 27], [1530, KEY_A, 26], [1110, 0, 0], [478, KEY_D, 28], [980, KEY_D, 37]]:
		await _stop_at(base_moon + mark[0])
		if mark[1]:
			await _hop(mark[1], mark[2])
	await _use(4930, "RefitCache")
	await _stop_at(4078)
	await _hop(KEY_D, 28)
	await _use(4390, "WorkshopGate0")
	await _frames(54)
	await _slide(736)
	await _hop(KEY_D, 26)
	await _slide(1360)
	await _hop(KEY_D, 26)
	await _stop_at(2140)
	await _workshop(true)
	await _use(3550, "Gate1")
	await _frames(52)
	await _stop_at(4635)
	await _hop(KEY_D, 27)
	await _stop_at(5130)
	await _hop(KEY_A, 26)
	await _visit_supply(4710, rider.get_parent().get_node("MountainWell/GallerySupply"))
	await _stop_at(4078)
	await _hop(KEY_D, 28)
	await _stop_at(4580)
	await _hop(KEY_D, 37)
	await _use(5260, "Well2")
	await _frames(42)
	var polar = rider.get_parent().get_node("ArmoredIceBear1")
	# Arrivals at this door vary with the approach. Watch the bear walk
	# downhill from the far side while the skis are still parked on the sill.
	var ready := false
	for i in 360:
		var gap: float = rider.position.x - polar.position.x
		if polar.velocity.x < 0 and gap >= 250 and gap <= 255:
			ready = true
			break
		await _frames(1)
	_expect(ready and rider.is_on_floor(), "observe the downhill patrol from the sill")
	await _stop_at(1850)
	# Settle after the falcon's pass. Striking the windup interrupts the
	# charge and cannot earn the medal, even with enough snowflow.
	await _frames(26)
	var swing := false
	for i in 82:
		var delta_x: float = rider.position.x - polar.position.x
		var strike: bool = polar.state == polar.State.CHARGING and delta_x < 172 and not swing
		_hold([KEY_A, KEY_J] if strike else [KEY_A])
		swing = swing or strike
		await _frames(1)
		if GameManager.has_story_flag("armored_bear_hidden_challenge_complete"):
			break
	_expect(swing, "strike only after the bear starts rushing")
	_expect(GameManager.has_story_flag("armored_bear_hidden_challenge_complete"), "earn the countercharge medal")
	await _stop_at(950)
	await _rest(300)
	return true


func _saddles_and_refits() -> bool:
	await _stop_at(553)
	if not await _leave("TraverseSnowyPeak", "NorthTraverse"):
		return false
	await _stop_at(4310)
	await _stop_at(3120)
	_expect(InteractionFocus.focused == null, "no bell prompt through the lower road")
	await _stop_at(2675)
	await _hop(KEY_D, 30)
	await _use(3120, "RelayBell")
	_expect(GameManager.has_story_flag("north_saddle_bell"), "call from the miners' ledge")
	await _stop_at(190)
	if not await _leave("TraverseCol", "PackTraverse"):
		return false
	await _stop_at(5340)
	_hold([KEY_A, KEY_J])
	await _frames(6)
	_hold([KEY_S])
	await _frames(87)
	_expect(GameManager.has_story_flag("west_saddle_bell"), "strike western bell")
	await _stop_at(5660)
	if not await _leave("TraverseCol", "NorthTraverse"):
		return false
	await _stop_at(1180)
	var incline = rider.get_parent().get_node("Incline")
	_hold([KEY_S])
	for i in 760:
		if rider.position.y < 489 and incline.position.x > 1540:
			break
		await _frames(1)
	await _stop_at(3200)
	if not await _take_plate(Kit.MOON_BEARING, true):
		return false
	await _stop_at(3032)
	if not await _leave("TraverseDial", "PackTraverse"):
		return false
	await _slide(2240)
	await _hop(KEY_D, 28)
	await _stop_at(4190)
	if not await _leave("TraverseBlizzardHighlands", "BlizzardHighlands"):
		return false
	await _stop_at(5290)
	await _stop_at(3600)
	await _stop_at(3510)
	await _tap(KEY_F)
	for i in 2:
		await _tap(KEY_ENTER)
	# Stay at the outfitter. Each fitted piece gives focus to the next
	# job for which we brought a part; the bell no longer performs refits.
	var shop = rider.get_parent().get_node("WorkshopMerchantBossApproach")
	_expect(shop.has_open_panel() and shop.shop_panel.refit.has_focus(), "reach the craftswoman before the moon crossing")
	await _tap(KEY_ENTER)
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		# The last cake of wax is still behind the moon crossing.
		var passes := 3 if slot == EquipmentManager.Slot.SNOWBOARD else EquipmentManager.refit_limit(slot)
		for rank in passes:
			await _tap(KEY_ENTER)
			await _tap(KEY_ENTER)
			_expect(EquipmentManager.refit_rank(slot) == rank + 1, "finish refit %d/%d" % [slot, rank])
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	await _stop_at(3000)
	await _tap(KEY_F)
	await _tap(KEY_ESCAPE)
	if not await _cross_pass("IceCave"):
		return false
	await _stop_at(1670)
	await _slide(1780)
	await _hop(KEY_D, 24)
	await _stop_at(3286)
	await _stop_at(3344)
	_hold([KEY_S])
	for tick in 600:
		if rider.position.y <= 760:
			break
		await _frames(1)
	await _rest(3528)
	if not await _cross_pass("SnowyPeak"):
		return false
	await _rest(300)
	return true


func _last_lock() -> bool:
	if rider.get_parent().name != &"SnowyPeak":
		_fail("snow peak before the final gate")
		return false
	await _use(1370, "TrailMouth")
	await _use(543, "DeepMouth")
	await _frames(44)
	await _stop_at(413)
	await _hop(KEY_D, 29)
	await _stop_at(790)
	await _slide(829)
	await _hop(KEY_D, 26)
	await _use(1200, "Keepsake")
	await _use(1740, "RearExit")
	await _use(1221, "Witness")
	await _use(922, "HiddenCacheSummitShelf")
	_expect(GameManager.has_story_flag("hidden_cache_trail_complete"), "all five lessons before the last duel")
	await _use(2240, "InsideLatch")
	await _rest(2500)
	await _use(2900, "StorySteleBeforeKing")
	if not await _flag_course(true):
		return false
	await _use(9892, "CrestCableWinch")
	_expect(GameManager.has_story_flag("summit_cable_winch_started"), "the fifth lamp burns before the crown")
	if not await _court(10307, "crown_sanctum", "SnowKingBoss", "final_boss_defeated"):
		return false
	await _ride_bypass()
	await _use(3430, "StorySteleNoCrown")
	_expect(rider.get_parent().get_node("StartDescentCableWinch").is_completed(), "link the lower lever")
	await _stop_at(3460)
	return true


func _after_crown() -> bool:
	const W := preload("res://scripts/enemies/WhiteNightEcho.gd")
	const Fate := preload("res://scripts/systems/SummitFate.gd")
	if not GameManager.has_story_flag(Fate.RIFT):
		_fail("crown still sealed: %s; prior checks: %s" % [Fate.trail_word(), failures])
		return false
	var court := rider.get_parent()
	await _frames(180)
	await _use(3460, "BrokenCrown")
	for tick in 800:
		if court.has_node("WhiteNightEcho"):
			break
		await _frames(1)
	var boss := court.get_node_or_null("WhiteNightEcho") as W
	if not boss:
		_fail("no echo after the mentor's handover")
		return false
	var drill := preload("res://tests/WhiteNightDrill.gd").new()
	var phases := {}
	var low := GameManager.player_hp
	for frame in 30000:
		if not is_instance_valid(boss) or boss.hp <= 0 or not is_instance_valid(rider) or rider._is_dead:
			break
		if not phases.has(boss.phase):
			phases[boss.phase] = [frame, rider.hp]
		low = mini(low,rider.hp)
		_hold(drill.keys_for(boss))
		await _frames(1)
	_hold([])
	print("ECHO DUEL ", phases, " LOW ",low," LEFT ", GameManager.player_hp,
		" MOVES ",drill.moves," HAZARDS ",drill.modes)
	if not GameManager.has_story_flag(Fate.CLEAR):
		_fail("lost white night: %d" % (boss.hp if is_instance_valid(boss) else -1))
		return false
	_expect(phases.keys() == [1,2,3] and drill.moves.size() == W.Move.size(), "three phases and all attacks")
	for mode in [W.Tempest.Mode.AVALANCHE,W.Tempest.Mode.CORNICE,W.Tempest.Mode.REVERSE,W.Tempest.Mode.OPEN]:
		_expect(drill.modes.has(mode), "storm: " + W.Tempest.Mode.keys()[mode])
	_expect(not GameManager.has_story_flag(Fate.RIFT) and not GameManager.has_story_flag(Fate.PRINT),
		"the sky clears without developing the photograph")
	await _frames(317)
	return true


func _bell_reply() -> bool:
	var before_descent: int = rider.hp
	var partner = rider.get_parent().get_node_or_null("MentorOnSkis")
	await _slide(4056)
	_expect(is_instance_valid(partner) and partner.visible and partner.position.x < rider.position.x and
			partner.position.distance_to(rider.position) < 175, "two sets of tracks on the way home")
	await _hop(KEY_D, 22)
	await _stop_at(5080)
	await _slide(5520)
	await _hop(KEY_D, 22)
	_hold([KEY_D])
	for frame in 1000:
		await _frames(1)
		if get_tree().paused or rider._is_dead:
			break
	_hold([])
	await _frames(85)
	if not get_tree().current_scene.get_node("HUD/VictoryOverlay").visible:
		_fail("before village")
		return false
	_expect(rider.hp >= before_descent, "the fast line catches both skis without fall damage")
	_expect(GameManager.has_story_flag("summit_high_snow_line_complete"), "second bearing")
	await _tap(KEY_ENTER)
	if not await _arrive("EndingVillage"):
		return false
	await _frames(112)
	_expect(not rider.get_parent().get_node("ReplyLedger").note_text.contains("灯火"), "no reply before ringing")
	await _ring_home_bell()
	var village := rider.get_parent()
	_expect(village.get_node("ReplyLedger").note_text.contains("灯火"), "the saddle reply reaches home")
	for lantern in village._lamps:
		_expect(lantern.has_node("RedThread"), "all three excursions in the district were completed")
	await _stop_at(890)
	await _use(840, "ChildNpc")
	await _stop_at(610)
	_expect(InteractionFocus.focused == village.get_node("SmithNpc"), "return to the village smith")
	await _tap(KEY_F)
	await _tap(KEY_ENTER)
	await _tap(KEY_ENTER)
	_expect(EquipmentManager.refit_bonus(EquipmentManager.Slot.SNOWBOARD) == 45, "seal the skis with the last cake")
	const BLADE := EquipmentManager.Slot.SWORD
	for rank in range(1, EquipmentManager.refit_limit(BLADE) + 1):
		var purse := GameManager.gold
		var iron := EquipmentManager.parts_available(BLADE)
		var cost := EquipmentManager.refit_fee(BLADE)
		await _tap(KEY_ENTER)
		await _tap(KEY_ENTER)
		_expect(
			EquipmentManager.refit_rank(BLADE) == rank and GameManager.gold == purse - cost
			and EquipmentManager.parts_available(BLADE) == iron - rank,
			"temper the patrol sword at the village smith: %d" % rank
		)
	await _tap(KEY_ESCAPE)
	await _use(370, "GuideNpc")
	_expect(not StoryLogManager.is_read("home_negatives"), "wait for the shutter")
	await _stop_at(roundi(village.get_node("HomeDoor").position.x))
	await _tap(KEY_F)
	if not await _arrive("IntroCabin"): return false
	await _use(700,"RollCall")
	await _use(570,"Shutter")
	await _frames(235)
	_expect(StoryLogManager.is_read("home_negatives") and GameManager.has_story_flag("ending_aurora"),
		"the sixth photograph is a choice, not a village reward")
	await _stop_at(410)
	_expect(InteractionFocus.focused != null and InteractionFocus.focused.name == &"Colophon", "reach the bound journal")
	await _tap(KEY_F)
	var book := get_tree().get_first_node_in_group("story_log_ui") as StoryLog
	_expect(book.visible and book._spread.visible and StoryLogManager.episode == StoryLog.Spread.COLOPHON, "open the colophon directly")
	book.close_log()
	return true


func _leave(stop: String, target: String) -> bool:
	if InteractionFocus.focused != rider.get_parent().get_node(stop):
		_fail("lost " + stop)
		return false
	await _tap(KEY_F)
	if not await _arrive(target):
		return false
	await _frames(14)
	return true


func _take_plate(key: String, complete: bool) -> bool:
	var gate = rider.get_parent().get_node("TraverseDial")
	if InteractionFocus.focused != rider.get_parent().get_node("SurveyRecord"):
		_fail("missed " + key)
		return false
	var purse := GameManager.gold
	await _tap(KEY_F)
	_expect(not gate.can_focus(), "no instant transit")
	await _frames(70)
	var file = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(GameManager.gold == purse + 28 and file.story_flags.get(key, false), "measurement autosave " + key)
	_expect(gate.is_open() == complete, "door matches progress " + key)
	return true


func _take_letter() -> void:
	var note = rider.get_parent().get_node("PaperNote")
	_hold([KEY_D])
	for tick in 80:
		await _frames(1)
		if rider.position.x >= 226.0:
			break
	_expect(not note.can_focus() and not note.has_open_panel(), "the early tap starts outside the reading radius")
	_hold([KEY_D, KEY_F])
	await _frames(1)
	_hold([KEY_D])
	await _frames(9)
	_expect(
		note.has_open_panel() and get_tree().paused and StoryLogManager.is_read(note.entry_id),
		"a single early tap opens the letter at the table, never in the air"
	)
	if note.has_open_panel():
		await _tap(KEY_F)
	_expect(not get_tree().paused and not note.has_open_panel(), "the same press cannot reopen the letter")


func _roof_run() -> void:
	var trail := rider.get_parent()
	var hp := GameManager.player_hp
	var skis := rider.get_node("Sprite2D/TwinSkis")
	var previous: float = skis.bank_angle
	var worst := 0.0
	_hold([KEY_D])
	for tick in 260:
		await _frames(1)
		if rider.position.x >= 780.0:
			worst = maxf(worst, absf(rad_to_deg(skis.bank_angle - previous)))
		previous = skis.bank_angle
		if rider.position.x >= 935:
			break
	_hold([KEY_S])
	for tick in 55:
		await _frames(1)
		worst = maxf(worst, absf(rad_to_deg(skis.bank_angle - previous)))
		previous = skis.bank_angle
		if rider.is_on_floor() and absf(rider.velocity.x) < 40:
			break
	_expect(skis.loaded and worst <= 7.0, "front and tail follow the hollow without snapping: " + str(worst))
	_hold([KEY_S, KEY_D, KEY_SPACE])
	var poses: Array[int] = []
	var takeoff := 0.0
	var premature := false
	var steady := true
	var roof := false
	var skim := false
	var clear := false
	for tick in 380:
		await _frames(1)
		if tick == 2:
			_hold([KEY_D, KEY_SPACE])
		if tick == 24:
			_hold([KEY_D])
		if rider._current_anim_name == "jump_edge":
			if rider.sprite.frame not in poses:
				poses.append(rider.sprite.frame)
			if takeoff == 0.0:
				takeoff = rider.velocity.x
			steady = steady and is_equal_approx(rider.velocity.x, takeoff)
		var x := rider.position.x
		for flag in trail._pennants:
			if x < flag.position.x - 20.0 and flag.trim in [flag.Trim.TAKEN, flag.Trim.MISSED]:
				premature = true
		if x >= 1350 and x < 1450 and rider.is_on_floor() and rider.position.y < 540:
			roof = true
		if x >= 1660 and x < 1693 and not rider.is_on_floor():
			skim = true
			_expect(rider._current_anim_name == "ski", "a lip is not a second full jump")
		if x > 1743 and x < 1800 and rider.is_on_floor() and rider.position.y < 430:
			clear = true
		if x > 1830 and x < 1920 or x > 2180 and x < 2300:
			_hold([KEY_S])
		elif x > 2355 and x < 2400:
			_hold([KEY_D, KEY_J])
		elif x >= 1920:
			_hold([KEY_D])
		if x > 2640:
			break
	_expect(steady, "forward lean carries the takeoff speed")
	_expect(not premature, "a gate cannot score or fail before the boots reach its post")
	_expect(
		poses.size() == 7 and roof and skim and clear,
		"a single seven-pose spring reaches the roof and carries over the shaft"
	)
	_expect(
		not GameManager.is_room_discovered(trail.scene_file_path, "snow_shed"),
		"staying on the roof leaves the interior unexplored"
	)
	_expect(
		GameManager.has_story_flag("training_room_mastered"),
		"checking speed twice earns the run and a charged bell hit"
	)
	for flag in trail._pennants:
		_expect(flag.trim == flag.Trim.TAKEN, "all four pennants acknowledged")
	_expect(
		GameManager.player_hp == hp and not GameManager.developer_mode_enabled,
		"the exercise is clean on a new save"
	)


func _visit_supply(x: int, kit: Node2D) -> void:
	await _stop_at(x)
	_expect(kit.global_position.distance_to(rider.global_position) < 100.0, "reach " + kit.name)
	if GameManager.player_hp < GameManager.player_max_hp:
		_expect(InteractionFocus.focused == kit, "focus when injured: " + kit.name)
		await _tap(KEY_F)
		await _frames(9)
		_expect(GameManager.player_hp == GameManager.player_max_hp, "restored by " + kit.name)
	else:
		_expect(InteractionFocus.focused != kit and not kit.can_focus(), "silent at full health: " + kit.name)


func _use(x: int, expect: String = "", k: Key = KEY_F) -> void:
	await _stop_at(x)
	var thing = InteractionFocus.focused
	if not expect.is_empty():
		_expect(thing != null and thing.name == expect, "use " + expect + " at " + str(x))
	await _tap(k)
	if expect == "Gate1":
		await _frames(14)
		await _watch_upgrade()
	if SceneManager.is_world_input_blocked():
		if SceneManager._is_showing_story_quote:
			await _frames(27)
			await _tap(KEY_F)
		for i in 580:
			if not SceneManager.is_world_input_blocked():
				break
			await _frames(1)
	elif get_tree().paused:
		await _tap(KEY_F)
	await _frames(9)


func _slide(x: int, d: Key = KEY_D, n: int = 430) -> void:
	_hold([d])
	for i in n:
		if rider.position.x >= x if d == KEY_D else rider.position.x <= x:
			break
		await _frames(1)


func _workshop(stars := false) -> void:
	var shop = rider.get_parent().get_node("SummitWorkshop")
	var enemy = shop.get_node("WorkshopWarden")
	var last = -100
	for i in 1900:
		if not is_instance_valid(rider) or rider._is_dead:
			_fail("lost to warden")
			return
		if not is_instance_valid(enemy) or enemy._is_dead:
			break
		var gap: float = enemy.global_position.x - rider.position.x
		var dx := absf(gap)
		var toward := KEY_D if gap > 0 else KEY_A
		var away := KEY_A if gap > 0 else KEY_D
		var keys = [KEY_S]
		if dx < 74:
			keys = [away]
		elif (
			gap * rider._facing < 0
			or (
				dx > 107 and (rider.velocity.x * gap <= 0 or rider.velocity.x * rider.velocity.x / 1700 < dx - 92)
			)
		):
			keys = [toward]
		if stars and enemy.enraged and enemy.state == enemy.Beat.COMMIT and enemy.age >= 0.56:
			keys = [KEY_S, KEY_SPACE]
		elif stars and enemy.state in [enemy.Beat.TELL, enemy.Beat.COMMIT]:
			var fit: float = enemy.aim.x + 61.0 * (1.0 if enemy.global_position.x > enemy.aim.x else -1.0)
			var diff: float = fit - rider.global_position.x
			keys = [KEY_S]
			if (
				absf(diff) > 6.0
				and (
					diff * rider.velocity.x <= 0 or rider.velocity.x * rider.velocity.x / 1700.0 < absf(diff) - 6
				)
			):
				keys = [KEY_D if diff > 0 else KEY_A]
		elif (
			not stars
			and (
				enemy.state == enemy.Beat.TELL and enemy.warning - enemy.age < 0.19
				or enemy.state == enemy.Beat.COMMIT and enemy.age < 0.5
			)
		):
			keys = [KEY_S, KEY_SPACE]
		if dx < 121 and i - last >= 20:
			last = i
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
	_hold([])
	await _frames(45)
	_expect(GameManager.has_story_flag(shop.flag), "workshop fight")


# Give each headlamp a different mark. Two short steps put both
# eruptions in front of the blade, without taking a hit to set it up.
func _draw_pair() -> void:
	var cave = rider.get_parent()
	var west = cave.get_node("DarkMinerLeft")
	var east = cave.get_node("DarkMinerRight")
	var anchor := rider.position.x
	var before := GameManager.player_hp
	for tick in 210:
		var steps := 0
		if west.state != west.Beat.TROT:
			steps = 1
		if east.state != east.Beat.TROT:
			steps = 2
		var dx := anchor - 55.0 * steps - rider.position.x
		var vx := rider.velocity.x
		var keys := [KEY_S, KEY_D]
		if absf(dx) > 4 and (dx * vx <= 0 or vx * vx / 1550.0 < absf(dx) - 3):
			keys = [KEY_A if dx < 0 else KEY_D]
		if east.state == east.Beat.BURST and rider._facing > 0:
			_hold([KEY_S, KEY_J])
			await _frames(2)
			_hold([KEY_S])
			await _frames(17)
			break
		_hold(keys)
		await _frames(1)
	_expect(GameManager.player_hp == before and Achievements.earned.has("double_cut"),
		"both exposed miners in one clean swing")


func _clear_mine() -> void:
	var cave = rider.get_parent()
	var prev := -100
	for tick in 1270:
		if not is_instance_valid(rider) or rider._is_dead:
			_fail("duel in the shaft")
			return
		if GameManager.has_story_flag("ice_cave_dark_ambush_complete"):
			break
		var target
		var front := 999.0
		var vault := false
		for who in ["DarkMinerLeft", "DarkMinerRight"]:
			var miner = cave.get_node_or_null(who)
			if not is_instance_valid(miner) or miner._is_dead:
				continue
			var d: float = miner.position.x - rider.position.x
			if (
				miner.state == miner.Beat.TUNNEL
				and miner.age > 0.29
				and absf(miner.goal.x - rider.position.x) < 97
			):
				vault = true
			if miner.state == miner.Beat.BURST and miner.age < 0.21 and absf(d) < 94:
				vault = true
			if miner.state != miner.Beat.TUNNEL and absf(d) < absf(front):
				target = miner
				front = d
		var keys = [KEY_S]
		if target:
			var toward := KEY_D if front > 0 else KEY_A
			if absf(front) > 95 or front * rider._facing <= 0:
				keys = [toward]
			if absf(front) < 59:
				keys = [KEY_A if front > 0 else KEY_D]
			if absf(front) < 118 and front * rider._facing >= 0 and tick - prev >= 19:
				prev = tick
				keys.append(KEY_J)
		if vault:
			keys = [KEY_SPACE, KEY_A if rider.position.x > 1450 else KEY_D]
		_hold(keys)
		await _frames(1)
	_hold([])
	await _frames(25)
	_expect(GameManager.has_story_flag("ice_cave_dark_ambush_complete"), "unbar cave")


func _ferry(foot: int) -> void:
	_hold([KEY_S])
	for i in 630:
		if rider.is_on_floor() and absf(rider.position.y + 24 - foot) < 4:
			break
		await _frames(1)
	_expect(absf(rider.position.y + 24 - foot) < 4, "at lift " + str(foot))


func _strike_note(key: String, up := false) -> void:
	if up:
		_hold([KEY_SPACE])
		await _frames(17)
	_hold([KEY_J])
	await _frames(13)
	_hold([])
	await _frames(46)
	_expect(GameManager.has_story_flag(key), "clapper " + key)


func _catch_hammer(rig: Node) -> void:
	var last := -50
	for i in 265:
		if GameManager.has_story_flag(rig.latch):
			break
		var d: Vector2 = rig.head() - rider.global_position
		var keys := [KEY_S]
		if i - last > 23 and d.y > -91 and d.y < -18 and d.x * rider._facing > -10 and absf(d.x) < 96:
			last = i
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
	_hold([KEY_S])
	await _frames(20)
	_expect(GameManager.has_story_flag(rig.latch), "counter " + rig.name)


func _maestro() -> bool:
	var boss = rider.get_parent().get_node("Choir/BronzeCantor")
	var beat := -1
	var last := -80

	var counters := 0
	var saw := {}
	for i in 4350:
		if not is_instance_valid(boss) or boss._is_dead:
			break
		if rider._is_dead:
			_fail("lost Maestro " + str(boss.hp))
			return false
		var dx: float = boss.global_position.x - rider.global_position.x
		var close := absf(dx)
		var sign_x := signf(dx)
		var toward := KEY_D if dx > 0 else KEY_A
		var away := KEY_A if dx > 0 else KEY_D
		var keys := [KEY_S]
		var opening: bool = boss.beat == boss.Beat.OPEN
		var desired := 103.0 if opening else 292.0
		if boss.beat != beat:
			beat = boss.beat
			var tag = boss.Beat.keys()[beat]
			if tag == "OPEN":
				counters += 1
			saw[tag] = true
		if close < desired - 21:
			keys = [away]
		elif (
			dx * rider._facing < 0
			or (
				close > desired + 12
				and (dx * rider.velocity.x <= 0 or rider.velocity.x * rider.velocity.x / 1850 < close - desired)
			)
		):
			keys = [toward]
		var strike := close < 135 and opening
		if not opening:
			if beat == boss.Beat.ROLL:
				var offset: float = (boss._disc.global_position.x - rider.global_position.x) * sign_x
				strike = offset < 189 and offset > 38
			elif beat == boss.Beat.SWING and boss.age > 0.173 and boss.age < 0.37:
				strike = true
		if strike and i - last > 21:
			last = i
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
	_hold([KEY_S])
	await _frames(52)
	_expect(counters > 0 and saw.has("SWING") and saw.has("ROLL"), "two attacks and a riposte")
	_expect(GameManager.has_story_flag("cast_conductor_silenced"), "silenced")
	return true

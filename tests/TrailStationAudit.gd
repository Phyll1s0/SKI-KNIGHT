extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	var samples := {"IntroCabin": ["PaperNote", 0], "TestMap": ["SupplyPointTraining", 5],
			"GlacierMaze": ["ShopMerchant", 1], "IceCave": ["SupplyPointEntrance", 6], "SnowyPeak": ["PortalExit", 7]}
	for map_name: String in samples:
		var map = load("res://scenes/maps/%s.tscn" % map_name).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(12)
		var target = map.get_node(samples[map_name][0]) if map_name != "SnowyPeak" else get_tree().get_first_node_in_group("supply_point")
		var prop = target.get_node("TrailProp")
		if map_name == "SnowyPeak":
			var mouth = map.get_node("PortalBack")
			_expect(mouth.destination_hint() == GameManager.AREA_NAMES.IceCave, "the west exit names its destination")
			_expect(mouth.get_node("TrailProp").texture == mouth.get_node("TrailProp").ROCK_MOUTHS
					and mouth.get_node("TrailProp").frame == 1, "summit uses its own rock face")
			_expect(not map.has_node("CarvingGate/Blocker/BlockCollisionVisual"), "invisible gate collider never acquires a snow platform")
			_expect(absf(mouth.position.y - 880) < 5 and mouth.get_node("CollisionShape2D").global_position.y > 815,
					"return mouth and its trigger both meet the summit track")
			var carvings := []
			for stele in ["StorySteleSummitEntry", "StorySteleBeforeKing", "StorySteleNoCrown"]:
				var stone = map.get_node(stele + "/TrailProp")
				_expect(stone.texture.resource_path.ends_with("summit_relics.webp")
						and stone.region_enabled and not carvings.has(stone.region_rect)
						and stone.has_node("SnowContact"), stele + " has distinct, grounded stonework")
				carvings.append(stone.region_rect)
			var town = map.get_node("PortalExit/TrailProp")
			_expect(town.texture.resource_path.ends_with("bellward.webp") and town.rock == null
					and town.has_node("ReflectedLight") and is_instance_valid(town.barrier),
					"the lit village arch is the actual exit, without a second cave")
		_expect(prop.texture != null and prop.frame == samples[map_name][1], "%s uses correct station art" % map_name)
		var p: CharacterBody2D = map.get_node("Player")
		if map_name == "IntroCabin":
			_expect(not InteractionFocus.caption.visible, "no hint over the first cabin view")
			_expect(map.has_node("Joinery") and not prop.has_node("SnowContact")
					and not map.get_node("KnotSketch/TrailProp").has_node("SnowContact"),
					"the letter and sketch rest on dry timber")
			var snow = map.get_node("HUD/SnowParticles")
			_expect(not snow.visible and not snow.emitting, "the cabin keeps weather outside the glass")
			var was_snowing: bool = TrailOptions.values.snow
			for enabled in [false, true]:
				TrailOptions.values.snow = enabled
				await _frames(2)
				_expect(map._flurries.visible == enabled and not snow.emitting, "only the windows follow the snow setting")
			TrailOptions.values.snow = was_snowing
			_expect(map.get_node("LoftStep").externally_skinned and map.get_node("MapLoft").externally_skinned,
					"the dry indoor walkways use timber instead of snow")
			await _frames(185)
			_expect(InteractionFocus.caption.visible and InteractionFocus.caption.text.contains("移动"),
					"idle lesson uses the interaction ribbon")
			_expect(absf(prop.global_position.y - 712.0) < 5.0, "letter rests on cabin tabletop")
			p.travel_rescue_passage(target.global_position + Vector2(-32,-2))
			await _frames(12)
			_expect(not p.is_on_floor() and InteractionFocus.focused != target, "no reading prompt while dropping past the desk")
			await _frames(20)
			_expect(InteractionFocus.caption.text == target.prompt_label.text,
					"the letter takes the place of the lesson")
			_expect(p.is_on_floor() and InteractionFocus.focused == target and InteractionFocus.caption.visible and not target.prompt_label.visible, "letter prompt is only on the HUD")
			var deck: Vector2 = map.get_canvas_transform() * Vector2(318,790)
			_expect(deck.y + 12.0 < InteractionFocus.caption.get_global_rect().get_center().y - 18.0,
					"the action key leaves room for the skis")
			# An interaction may arrive before the next HUD focus update.
			InteractionFocus.focused = null
			_press_interact()
			await _frames(3)
			_expect(target.has_open_panel() and not InteractionFocus.caption.visible, "reading hides the prompt")
			_press_interact()
			await _test_reach(p, target)
			p.travel_rescue_passage(Vector2(730,765))
			await _frames(12)
			_expect(InteractionFocus.focused != target, "leaving the letter dismisses its prompt")
		elif map_name == "GlacierMaze":
			var purse := GameManager.gold
			map._complete_speed_route()
			map._speed_route_repeat_cooldown = 0.0
			map._complete_speed_route()
			_expect(GameManager.gold == purse+map._SPEED_ROUTE_FIRST_GOLD, "repeat laps give no more coins")
			var workshop = map.get_node("ShopMerchantRight")
			_expect(prop.texture == prop.OUTFITTERS and workshop.get_node("TrailProp").frame == 0,
					"sled trader and repair shop are recognizable without a marker")
			var gate = map.get_node("PortalToBlizzard/TrailProp")
			_expect(gate.rock != null and gate.rock.polygons.size() == 24
					and gate.rock.vertex_colors[0].a == 0.0, "rock wings follow the snow and taper into the ridge")
			_expect(gate.texture == gate.ROCK_MOUTHS and gate.frame == 0 and gate.barrier.visible,
					"locked glacier pass has a timber shutter over the ice recess")
			GameManager.set_story_flag("boss1_defeated", true)
			_expect(not gate.barrier.visible, "opening the pass removes the shutter, not the rock face")
			GameManager.set_story_flag("boss1_defeated", false)
			GameManager.add_gold(60 - GameManager.gold)
			p.travel_rescue_passage(Vector2(509, 852))
			await _frames(16)
			_expect(InteractionFocus.focused == target and not target.prompt_label.visible, "rider finds the sled by its cargo")
			_press_interact()
			await _frames(3)
			_expect(target.has_open_panel() and target.shop_panel.rows.size()==3 and get_tree().paused, "helmet, oath and one iron shipment")
			var buy: Button = target.shop_panel.rows[0].buy
			_expect(not buy.disabled and buy.has_focus(), "helmet can be bought at the sled")
			await _test_outfitter(target, workshop)
			buy.grab_focus()
			buy.pressed.emit()
			await _watch_upgrade("巡山雪盔")
			_expect(get_tree().paused and target.has_open_panel(), "the shop keeps its pause after the reveal")
			_expect(not buy.visible and target.shop_panel.leave.has_focus(),"only exit takes focus once the stock is locked")
			buy.pressed.emit()
			_expect(GameManager.gold == 15 and EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET),
					"helmet sale removes its price and equips the rider")
			GameManager.add_gold(304)
			var stock: Dictionary = target.shop_panel.rows[-1]
			_expect(not stock.line.visible, "a skipped first crossing does not advertise iron")
			GameManager.set_story_flag("forest_post_passed")
			target._refresh_ui()
			_expect(stock.buy.disabled and not target._purchase(target.IRON) and GameManager.gold == 319,
				"no partial purchase when short one coin")
			GameManager.add_gold(1)
			_expect(target.shop_panel.leave.has_focus() and stock.buy.visible, "no auto-buy on repeated confirm")
			_pad_button(JOY_BUTTON_DPAD_UP)
			await _frames(2)
			_expect(stock.buy.has_focus(), "iron is reachable from the exit")
			_pad_button(JOY_BUTTON_A)
			await _frames(3)
			_expect(GameManager.gold == 0 and stock.note.text == "售罄" and not target._purchase(target.IRON)
				and SaveSystem._read_slot().story_flags.get("glacier_steel_bought", false), "one shipment, saved immediately")
			_press_interact()
			await _frames(3)
			_expect(not target.has_open_panel() and not get_tree().paused, "rider returns to the track")
		elif map_name == "IceCave":
			for path in ["PortalBack/TrailProp", "PortalToPeak/TrailProp",
					"RescuePassage/TrailMouth/RecessedMouth", "RescuePassage/Shutter/RecessedMouth"]:
				var opening = map.get_node(path)
				_expect(opening.texture == opening.PIT_MOUTHS and opening.frame == int(opening.compact)
						and opening.rock.texture == opening.texture,
						path+" uses a banked mine entrance, not an outdoor snowbank")
			_expect(map.get_node("PortalToPeak/TrailProp").barrier.visible,
					"the snow-peak exit still shows its closed gate before the keeper falls")
			for station in ["SupplyPointUpperCave","SupplyPointDeepCave"]:
				var box: Sprite2D = map.get_node(station+"/TrailProp")
				var foot := box.global_position
				var ray := PhysicsRayQueryParameters2D.create(foot - Vector2(0,8),foot + Vector2(0,4),1)
				var hit := box.get_world_2d().direct_space_state.intersect_ray(ray)
				_expect(not hit.is_empty() and box.has_node("SnowContact")
						and absf(box.position.y) < 22, station+" sits on its own reachable shelf")
			var shell = map.get_node("CrystalShell")
			var paint: Sprite2D = shell.sprite
			var sole := paint.to_global(Vector2(0,paint.get_rect().position.y + shell.SOLES[paint.frame].y))
			var probe := PhysicsRayQueryParameters2D.create(sole - Vector2(0,4),sole + Vector2(0,4),1)
			var snow := paint.get_world_2d().direct_space_state.intersect_ray(probe)
			_expect(not snow.is_empty() and absf(sole.y-snow.position.y)<2.0, "crystal shell follows the steep ice face")
			await _test_ice_landing(map, p)
		elif map_name == "TestMap":
			_expect(InteractionFocus.idle_caption.is_empty(), "no lesson follows the skier outside")
			var purse := GameManager.gold
			var total := 0
			for id in ["HiddenCacheTrainingPeak", "HiddenCacheEntryValleyUpper", "HiddenCacheEntryObservatory", "Mailbag"]:
				total += int(map.get_node(id).gold_reward)
			var first_shop := preload("res://scripts/systems/Shop.gd")
			_expect(total < first_shop.HELMET_COST and total+2*map._TRAINING_FIRST_GOLD >= first_shop.HELMET_COST,
					"exploring and practicing earn a helmet, not the entire shop")
			map._complete_control_challenge()
			map._control_reward_cooldown = 0.0
			map._complete_control_challenge()
			_expect(GameManager.gold == purse+map._TRAINING_FIRST_GOLD, "training cannot be farmed for gold")
			GameManager.player_hp = 1
			target.cooldown_seconds = 2.0
			p.travel_rescue_passage(target.global_position + Vector2(-20,-8))
			await _frames(12)
			_expect(InteractionFocus.focused == target, "injured player focuses the rescue box")
			var pocket = map.get_node("HUD/Minimap")
			var saved := GameManager.sighted_places.duplicate(true)
			var light: Dictionary = pocket.APPROACH.aid(map, p, pocket._survey, {})
			_expect(not light.is_empty() and light.sheet == prop.texture, "the lamp points out the nearby usable box")
			_expect(GameManager.sighted_places == saved, "supplies never add a permanent stamp")
			_press_interact()
			await _frames(2)
			_expect(GameManager.player_hp == GameManager.player_max_hp and prop.self_modulate != Color.WHITE, "refill heals and dims the box")
			GameManager.player_hp -= 2
			_press_interact()
			_expect(GameManager.player_hp != GameManager.player_max_hp, "empty box cannot heal twice")
			_expect(pocket.APPROACH.aid(map, p, pocket._survey, {}).is_empty(), "no lamp during refill")
			await _frames(135)
			_expect(prop.self_modulate == Color.WHITE, "replenished station regains its warm light")
			_expect(not pocket.APPROACH.aid(map, p, pocket._survey, {}).is_empty(), "a replenished box can guide an injured rider")
			GameManager.player_hp = GameManager.player_max_hp
			await _frames(2)
			_expect(pocket.APPROACH.aid(map, p, pocket._survey, {}).is_empty(), "a healthy rider sees no supply prompt on the map")
			_expect(not target.can_focus() and InteractionFocus.focused != target,
				"a full-health rider is not offered an unusable supply")
		get_tree().current_scene = self
		map.queue_free()
		await _frames(180)
	SoundManager._release_all_audio_for_shutdown()
	await _frames(160)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("TRAIL_STATION_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))

func _test_ice_landing(map: Node2D, p: CharacterBody2D) -> void:
	var stable: CollisionShape2D = map.get_node("DeepPlatB/Col")
	var ice = map.get_node("CrackedDeepBridgeA")
	var bounds: Rect2 = ice.collision.shape.get_rect()
	var tip: Vector2 = ice.collision.to_global(Vector2(bounds.end.x, bounds.position.y))
	var ledge := stable.to_global(stable.shape.get_rect().position)
	_expect(tip.is_equal_approx(ledge),
		"the cracked landing ends flush with the permanent shelf")
	var slope: CollisionShape2D = map.get_node("SlopeDeep1R/Col")
	var lip: CollisionShape2D = map.get_node("CrackedDeepBridgeB").collision
	var bank_end := slope.to_global(slope.shape.get_rect().end)
	var ice_start := lip.to_global(lip.shape.get_rect().position)
	_expect(is_equal_approx(bank_end.x, ice_start.x),
		"the narrow ice lip begins at the edge of the rock, not behind it")
	var lift = map.get_node("UnderIceWorks/WestCounterweight")
	var mount := lift.get_node("LiftTrack").find_child("UpperMount", true, false) as Sprite2D
	var axle: Vector2 = lift._end + (lift._hook.global_position - lift.global_position)
	_expect(mount != null and lift._shaft == lift.get_node("LiftTrack") and mount.global_position.is_equal_approx(axle),
		"the west bracket meets the pulley at the top of its travel")
	var start: Vector2 = lift.global_position
	for bridge in [ice, map.get_node("CrackedDeepBridgeB"), map.get_node("CrackedDeepBridgeC")]:
		var width: float = bridge.collision.shape.get_rect().size.x
		var sensor: CollisionShape2D = bridge.get_node("Trigger/CollisionShape2D")
		var edge: PackedVector2Array = bridge.visual.polygon
		_expect(is_equal_approx((edge[1].x - edge[0].x) * bridge.visual.scale.x, width)
			and is_equal_approx(sensor.shape.get_rect().size.x, width + 4),
			bridge.name + " has matching paint, footing and pressure sensor")
	p.travel_rescue_passage(stable.global_position + Vector2.UP * 60)
	await _frames(24)
	_expect(p.is_on_floor() and not ice._breaking, "the solid landing does not crack its neighbour")
	p.travel_rescue_passage(ice.global_position + Vector2.UP * 60)
	await _frames(24)
	_expect(p.is_on_floor() and ice._breaking and ice.crack_a.visible, "landing on thin ice shows the first crack")
	var heel: Vector2 = ice.collision.to_global(bounds.position)
	var first: CollisionShape2D = map.get_node("DeepPlatA/Col")
	var first_edge := first.to_global(Vector2(first.shape.get_rect().end.x, first.shape.get_rect().position.y))
	_expect(heel.is_equal_approx(first_edge), "the west lip of the cracked ice meets the medicine shelf")
	var middle := heel.lerp(tip, 0.5)
	var id: String = map.get_node("HUD/Minimap")._survey.room_at(middle)
	_mapped_floor(map, id, middle, true, "cracking cave shelf")
	p.travel_rescue_passage(map.get_node("DefaultSpawn").global_position)
	await _frames(ceili(ice.break_delay * Engine.physics_ticks_per_second) + 2)
	_expect(ice.collision.disabled and not ice.visual.visible and not stable.disabled, "only thin ice disappears")
	_mapped_floor(map, id, middle, false, "broken cave shelf")
	_mapped_floor(map, id, ledge + Vector2.RIGHT * 24, true, "neighbouring ledge")
	await _frames(ceili(ice.respawn_delay * Engine.physics_ticks_per_second) + 2)
	_mapped_floor(map, id, middle, true, "restored cave shelf")
	_expect(not ice.collision.disabled and ice.trigger.monitoring and ice.visual.visible
		and not ice.crack_a.visible, "the shelf and sensor return together")
	_expect(mount != null and mount.global_position.is_equal_approx(axle)
		and not lift.global_position.is_equal_approx(start),
		"the bracket stays on the cliff as the lift moves")
	await _check_intake(map, p, ice)
	await _check_return_across_ice(map, p, ice, ledge, first_edge)
	var before := GameManager.player_hp
	var boarded := false
	var descended := false
	var returned := false
	Input.action_press("brake")
	for tick in 1120:
		if not boarded and lift.position.y < 1050 and lift._wait > 0.5:
			p.travel_rescue_passage(lift.global_position + Vector2.UP * 38)
			boarded = true
		elif boarded and p.is_on_floor():
			if p.position.y > 1540:
				descended = true
			if descended and p.position.y < 1020:
				returned = true
				break
		await _frames(1)
	_expect(returned, "west cage passes through the hinged leaf in both directions")
	for delay in [35, 107, 73, 99, 137, 51, 88, 62]:
		await _frames(delay)
		p.travel_rescue_passage(Vector2(2136,1005))
		await _frames(2)
		for tick in 90:
			if p.is_on_floor(): break
			await _frames(1)
		_expect(p.is_on_floor() and p.position.y < 1310, "missed lift caught at the inspection deck")
	Input.action_release("brake")
	_expect(GameManager.player_hp == before, "safe even when the west cage has just left")

func _test_outfitter(shop, workshop) -> void:
	const Book := preload("res://scripts/systems/BellChronicle.gd")
	const Ink := preload("res://scripts/ui/SummitUI.gd")
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	var leaf = shop.shop_panel
	var gold := GameManager.gold
	var editions := [
		{"id":"winter_pattern","body":"炭窑烘袋廊　融水量台　云上测风所\n工坊压缝　·　80 G"},
		{"id":"winter_pattern","body":"针样背面，有三道旧折痕。"},
		{"id":"cirque_pilot_log","body":"云上测风所失联第七天。气球还能起飞，封蜡火柴留在了谷底那顶红帐篷里。"},
		{"id":"cirque_pilot_log","body":"测风所失联第七天。封蜡火柴留在谷底的红帐篷。"},
	]
	for original in editions:
		var raw: String = original.body
		var corrected := Book.letter_text(original)
		var revised: String = Relics.PATTERN_TEXT if original.id == "winter_pattern" else Relics.PILOT_LOG
		_expect(corrected == revised and original.body == raw, "legacy reading does not change the save")
	for id in Book.EARLY_LINES:
		var pair: Array = Book.EARLY_LINES[id]
		var legacy := {"id": id, "body": "前文" + pair[0] + "\n\n落款"}
		var expected: String = "前文" + pair[1] + "\n\n落款"
		_expect(Book.letter_text(legacy) == expected and pair[0] in legacy.body, "keep the margins in old editions: " + id)
	var voices: Array[String] = []
	for seller in [leaf, workshop.shop_panel]:
		seller.update_pattern()
		var words_before: String = seller.greeting.text
		_expect(seller.greeting.visible and seller.greeting.get_line_count() <= 2, "a brief personal greeting")
		for flag in ["boss1_defeated", "glacier_melt_beacon_lit"]:
			var old := GameManager.has_story_flag(flag)
			GameManager.set_story_flag(flag, not old)
			seller.update_pattern()
			_expect(seller.greeting.text != words_before, "each counter knows about " + flag)
			GameManager.set_story_flag(flag, old)
		seller.update_pattern()
		for i in Relics.FABRIC.size():
			seller.swatches[i].pressed.emit()
			_expect(not seller.greeting.visible, "a cloth reply replaces the greeting")
			var words: String = seller.reply.text
			_expect(words not in voices and seller.reply.get_line_count() <= 2, "distinct and brief answers at both counters")
			_expect("炭窑烘袋廊" not in words and "融水量台" not in words and "云上测风所" not in words, "no itinerary")
			voices.append(words)
			seller.fold_pattern()
			_expect(seller.greeting.visible and seller.greeting.text == words_before, "fold the cloth to return to conversation")
		var titles := 0
		for label in seller.page.find_children("*", "Label", true, false):
			if seller.pattern.is_ancestor_of(label):
				_expect(not label.visible or label.text.is_empty(), "no instructions beside the fabric samples")
			if label.get_theme_font_size("font_size") == 42:
				titles += 1
				_expect(label.get_theme_font("font") == Ink.BRUSH_FACE, "handwritten stock and merchant names")
			for place in ["炭窑烘袋廊", "融水量台", "云上测风所"]:
				_expect(not label.text.contains(place), "no address beneath the materials")
		_expect(titles == 2, "two matching page titles")
	_expect(StoryLogManager.get_entry("winter_pattern").body == Relics.PATTERN_TEXT, "optional tailor notation")
	_expect(not leaf.reply.visible, "no conversation before asking")
	_pad_button(JOY_BUTTON_DPAD_LEFT)
	await _frames(2)
	_expect(leaf.swatches[-1].has_focus() and not leaf.reply.visible, "focus alone gives no directions")
	_pad_button(JOY_BUTTON_A)
	await _frames(2)
	_expect(leaf.reply.visible and leaf.reply.text == Relics.FABRIC_TALES[2], "ask by controller")
	_pad_button(JOY_BUTTON_B)
	await _frames(2)
	_expect(not leaf.reply.visible and shop.has_open_panel(), "pad back folds the reply, not the shop")
	_pad_button(JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	_expect(leaf.rows[0].buy.has_focus() and GameManager.gold == gold, "return to stock without buying")
	# A rebound interaction must not swallow a click on a swatch.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = leaf.swatches[1].get_global_rect().get_center()
	InputMap.action_add_event("interact", click)
	for down in [true, false]:
		var event := click.duplicate() as InputEventMouseButton
		event.pressed = down
		get_viewport().push_input(event, true)
	InputMap.action_erase_event("interact", click)
	await _frames(2)
	_expect(leaf.reply.visible and leaf.reply.text == Relics.FABRIC_TALES[1], "merchant speaks about the chosen fabric")
	_press_interact()
	_expect(not leaf.reply.visible and shop.has_open_panel() and get_tree().paused, "back folds the reply first")
	leaf.swatches[0].grab_focus()
	leaf.swatches[0].pressed.emit()
	leaf.swatches[2].grab_focus()
	_expect(not leaf.reply.visible, "moving to a different sample does not answer for it")
	_expect(GameManager.gold == gold and not EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET),
			"talking cannot purchase equipment")


func _pad_button(key: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = key
		event.pressed = down
		get_viewport().push_input(event)


func _test_reach(p: CharacterBody2D, note) -> void:
	# The tabletop is the sole exception. A shelf at the same height blocks.
	var desk: StaticBody2D = note.countertop
	note.countertop = null
	await _frames(3)
	_press_interact()
	await _frames(8)
	_expect(not note.has_open_panel() and not note.can_focus(), "a nearby note cannot be read through a different storey")
	if note.has_open_panel(): _press_interact()
	note.countertop = desk
	for interrupted in [true, false]:
		p.travel_rescue_passage(Vector2(284, 737))
		p.velocity.y = 330
		await _frames(2)
		_expect(not p.is_on_floor() and not note.has_open_panel(), "the reach starts on the way down")
		_press_interact()
		_expect(not note.has_open_panel(), "a tap waits for the boards to touch down")
		if interrupted:
			get_tree().paused = true
			await _frames(2)
			get_tree().paused = false
		await _frames(10)
		_expect(p.is_on_floor() and note.has_open_panel() == (not interrupted), "pause cancels early reach; uninterrupted landing reads")
		if note.has_open_panel():
			_expect(note.fold.is_visible_in_tree() and note.fold.get_global_rect().position.y >= note.note_panel.get_global_rect().end.y,
				"fold stays on the dark margin below the illustrated letter")
			note.fold.pressed.emit()
			_expect(not get_tree().paused and not InteractionFocus.has_open_panel(), "folding a note returns control to the skier")
	p.travel_rescue_passage(Vector2(286, 640))
	p.velocity.y = -130
	await _frames(2)
	_press_interact()
	await _frames(42)
	_expect(not note.has_open_panel(), "an upward pass cannot queue an action for the return trip")
	if note.has_open_panel(): _press_interact()


func _check_intake(map: Node, rider: CharacterBody2D, ice: Node) -> void:
	# Stay on the lower line. Braking after the lip should land the skier
	# within reach of medicine, with the first pane still untouched.
	var old_hp := GameManager.player_hp
	GameManager.player_hp = 1
	Input.action_press("brake")
	rider.travel_rescue_passage(map.get_node("DefaultSpawn").global_position)
	await _frames(20)
	Input.action_release("brake")
	Input.action_press("move_right")
	for tick in 220:
		await _frames(1)
		if rider.global_position.x >= 925:
			break
	Input.action_release("move_right")
	Input.action_press("brake")
	await _frames(70)
	_expect(rider.is_on_floor() and InteractionFocus.focused == map.get_node("SupplyPointEntrance")
			and not ice._breaking and not ice._broken, "the intake leaves time to take medicine on solid ground")
	Input.action_release("brake")
	GameManager.player_hp = old_hp


func _check_return_across_ice(map: Node, rider: CharacterBody2D, ice: Node, east: Vector2, west: Vector2) -> void:
	# From the lower bridge a jump can rise through the medicine shelf.
	# Leave a little time to turn before putting down the right edge.
	var pocket = map.get_node("HUD/Minimap")
	var old_hp := GameManager.player_hp
	GameManager.player_hp = 1
	Input.action_press("brake")
	rider.travel_rescue_passage(Vector2(922, 995))
	await _frames(40)
	_expect(rider.is_on_floor() and rider.global_position.y > west.y + 64, "start below the kit")
	_expect(not map.get_node("SupplyPointEntrance").signals_to(rider)
			and pocket.APPROACH.aid(map, rider, pocket._survey, {}).is_empty(), "no lamp through the shelf")
	Input.action_release("brake")
	Input.action_press("jump")
	await _frames(12)
	Input.action_press("move_right")
	for tick in 65:
		await _frames(1)
		if rider.global_position.x >= 976:
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_press("brake")
	await _frames(36)
	_expect(rider.is_on_floor() and absf(rider.global_position.y + 24 - west.y) < 1.0
			and map.get_node("SupplyPointEntrance").global_position.distance_to(rider.global_position) < 90,
			"the return jump reaches the medicine shelf")
	_expect(not pocket.APPROACH.aid(map, rider, pocket._survey, {}).is_empty(), "the kit appears on its own bank")
	GameManager.player_hp = old_hp
	rider.travel_rescue_passage(east + Vector2(55, -26))
	await _frames(20)
	Input.action_release("brake")
	Input.action_press("move_left")
	for tick in 60:
		await _frames(1)
		if rider.global_position.x < east.x - 17:
			break
	_expect(ice._breaking and ice.crack_a.visible, "the uphill crossing takes weight")
	Input.action_release("move_left")
	Input.action_press("brake")
	await _frames(12)
	Input.action_release("brake")
	Input.action_press("move_left")
	for tick in 80:
		await _frames(1)
		if rider.global_position.x < west.x - 15:
			break
	Input.action_release("move_left")
	Input.action_press("brake")
	await _frames(24)
	_expect(rider.is_on_floor() and absf(rider.global_position.y + 24 - west.y) < 1.0
			and rider.global_position.x < west.x, "a short check on the bridge leaves time to reach shelter")
	Input.action_release("brake")

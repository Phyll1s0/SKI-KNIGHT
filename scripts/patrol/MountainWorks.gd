extends "res://scripts/systems/InteractionTarget.gd"

const Objects := preload("res://scripts/patrol/SideGoods.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Tuning := preload("res://scripts/effects/TuningBench.gd")
const Console := preload("res://scripts/patrol/WindChest.gd")
const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
const Valve := preload("res://scripts/patrol/RimeValve.gd")
const Instrument := preload("res://scripts/patrol/TrailInstrument.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Record := preload("res://scripts/effects/FieldRecord.gd")
const Stock := preload("res://scripts/systems/WorkshopStock.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Forge := preload("res://scripts/effects/ForgeBench.gd")
const Sight := preload("res://scripts/effects/PairedScopes.gd")
const Standard := preload("res://scripts/effects/RidgeStandard.gd")
const EngineRig := preload("res://scripts/effects/SkyEngine.gd")

var rider: CharacterBody2D
var data: Dictionary
var place: String
var main: Sprite2D
var tray: Tray
var forge: Forge
var mechanism: EngineRig
var standard: Standard
var fitting: Sprite2D
var socket: Vector2
var glass: Sprite2D
var lens_case: Sprite2D
var _lens_hand := Vector2.ZERO
var reading: Sight
var flame: Gear
var reflection: PointLight2D
var sack: Sprite2D
var extra_bundle: Sprite2D
var sack_stops := {}
var haul: Line2D
var lowering: Tween
var taken := false


# Read the silhouette from the same artwork used at the bench. The room
# chooses its lens before it instantiates these pieces, even on a return.
const Road := preload("res://scripts/patrol/LampRoad.gd")


static func framing_height(site: Dictionary) -> float:
	if site.flag in Tuning.HEIGHTS:
		return Tuning.HEIGHTS[site.flag]
	if site.flag in Tuning.MOUNTS:
		return Tuning.MOUNTS[site.flag]
	if site.flag == "old_summit":
		return Standard.RISE
	if site.flag in Drive.STATIONS:
		return Drive.HEIGHT[Drive.STATIONS.find(site.flag)]
	if site.has("glass"):
		return 246.0
	if EngineRig.HEIGHTS.has(site.flag):
		return EngineRig.HEIGHTS[site.flag]
	if Forge.HEIGHTS.has(site.flag):
		return Forge.HEIGHTS[site.flag]
	if Record.MARKS.has(site.flag):
		return Record.MARKS[site.flag][1]
	if Tray.PIECES.has(site.flag):
		var parts: Array = Tray.PIECES[site.flag]
		return parts[1] + parts[2]
	match site.kind:
		"medicine": return 114.0
		"plate": return 118.0
		"relic": return 60.0
		"relay":
			if site.object == Objects.ORGAN:
				return 192.0
			if Instrument.accepts(site.flag):
				# Allow for a sweep of the rotors and the pier below a clock.
				return 270.0 if site.flag in ["summit_post_wind", "summit_ore_clock"] else 208.0
			return Objects.SIZES[site.object]
		_: return Gear.SIZES[site.get("prop", Gear.Part.MAIL)].y


func _init() -> void:
	var text := Label.new()
	text.name = "PromptLabel"
	add_child(text)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	var kind: String = data.kind
	match kind:
		"chime", "dial" when data.flag in Tuning.HEIGHTS:
			main = Tuning.new()
			add_child(main)
			main.mount(self)
		"relay" when data.flag == "old_summit":
			standard = Standard.new()
			main = standard.mount(self)
		"relay", "dial" when EngineRig.HEIGHTS.has(data.flag):
			mechanism = EngineRig.new()
			main = mechanism.mount(self)
		"relay":
			if Tray.PIECES.has(data.flag):
				tray = Tray.new()
				main = tray.mount(self)
			elif Forge.HEIGHTS.has(data.flag):
				forge = Forge.new()
				main = forge.mount(self)
			elif data.object == Objects.ORGAN:
				main = Console.new()
				add_child(main)
			elif data.flag in Objects.BRAZIERS:
				main = _mount(Gear.Part.BRAZIER)
				flame = Gear.new()
				flame.mount_flame(main)
			elif Instrument.accepts(data.flag):
				main = Instrument.new()
				add_child(main)
			else:
				main = Objects.at(self,data.object,Vector2.DOWN*Objects.bury(data.object))
			if data.object == Objects.LAMP and not data.has("parcel"):
				reflection = Lantern.spill(self, Vector2.UP * 26, Vector2(222, 152), Lantern.AMBER, 0.50)
			if data.has("glass"):
				main.flip_h = data.get("turn", false)
				if data.needs in ["gather_brass", "moon_dust"]:
					lens_case = Tray.part(self, data.needs, 39, Vector2(-24, -19))
					lens_case.name = "LensCase"
					lens_case.offset = Vector2.ZERO
				glass = Objects.at(self, data.glass, Vector2.ZERO, 24)
				glass.name = "Filter"
				glass.offset = Vector2.ZERO
				reading = Sight.new()
				reading.mount(self, main.flip_h)
		"medicine":
			main = Timber.plant(self, Timber.MEDICINE, Vector2.DOWN * 4, 114, 0)
			if data.has("delivery"):
				Timber.plant(self, Timber.RACK, Vector2(27, 2), 129, -1)
				extra_bundle = Timber.plant(self, Timber.MEDICINE, Vector2(-49, 2), 65, 1)
		"brake":
			main = Timber.plant(self, Timber.BRAKE, Vector2.DOWN * 3, 97, 0)
		"record" when Record.MARKS.has(data.flag):
			main = Record.new()
			add_child(main)
		"record", "cache":
			main = _mount(data.get("prop", Gear.Part.MAIL))
		"rack":
			main = Timber.plant(self, Timber.RACK, Vector2.DOWN * 3, 140, 0)
		"sled":
			main = Timber.mail_sled(self, Vector2.DOWN * 3, true)
		_:
			if data.flag in Drive.STATIONS:
				main = Drive.new()
				add_child(main)
			elif data.flag in ["rime_inlet", "rime_balanced"]:
				main = Valve.new()
				add_child(main)
			else:
				main = _mount(data.prop)
	if data.flag == "rescue_kite":
		var flying := Objects.at(self,Objects.FLIER,Vector2(86,-126),98,-1)
		flying.name = "SignalKite"
		var line := Line2D.new()
		line.name = "KiteString"
		line.default_color = Color("#c7a571")
		line.width = 1.8
		line.antialiased = true
		line.z_index = -2
		add_child(line)
	if data.has("part") and not (main is Drive or main is Tuning):
		var size: Vector2 = Gear.SIZES[data.get("prop", Gear.Part.SHUTTLE)]
		socket = data.get("seat", Vector2(0, -size.y * 0.57))
		var height: float = data.get("height", minf(37.0, size.y * 0.57))
		fitting = Relics.mount(self, data.part, socket, height)
		if data.kind == "sled":
			fitting.rotation = 0.64
	taken = GameManager.has_story_flag(data.flag)
	if data.has("pulley"):
		haul = Line2D.new()
		haul.width = 3.0
		haul.default_color = Color("#994e32")
		haul.antialiased = true
		haul.z_index = -1
		add_child(haul)
		_lower_wheel(1.0 if _fits() else 0.0)
	_apply()
	GameManager.story_flag_changed.connect(_changed)
	_caption()


# The early and lunar filters travel in different cases. Bring the
# glass to the actual glove, then seat it in the fixed brass ring.
func _focus_glass(stage: float) -> void:
	var side := -1.0 if main.flip_h else 1.0
	var ring := Vector2(side * 43.4, -89.0)
	var tray := Vector2(1.5 * side, -32.0)
	var lift := smoothstep(0.04, 0.29, stage)
	if lens_case:
		lens_case.visible = glass.visible and stage < 0.83
		lens_case.modulate.a = 1.0 - smoothstep(0.42, 0.83, stage)
		tray = lens_case.position + Vector2.DOWN * 8
	var palm := tray
	if stage > 0 and stage < 1:
		if stage < 0.40 and is_instance_valid(rider):
			var grip: Vector2 = rider.work_grip("fit")
			if grip.is_finite() and grip.distance_to(global_position) <= 123:
				_lens_hand = to_local(grip)
		palm = _lens_hand
	var reach := smoothstep(0.36, 0.97, stage)
	var seat := smoothstep(0.71, 1.0, stage)
	var held := tray.lerp(palm, lift) + Vector2.UP * 7 * sin(PI * lift)
	glass.position = held.lerp(ring, reach) + Vector2(side * 19, -14) * sin(PI * reach)
	glass.rotation = side * lerpf(0.04, -0.33, seat)
	var loose := 14.0 if lens_case else 29.0
	var height := lerpf(lerpf(loose, 29.0, lift), 24.0, seat) / glass.region_rect.size.y
	glass.scale = Vector2(height * lerpf(1.0, 0.45, seat), height)
	glass.modulate = Color("#e2ddce").lerp(Color(1.68, 1.51, 1.25), seat)
	reading.settle(ring, smoothstep(0.91, 1.0, stage))


func _launch(stage: float) -> void:
	var kite := $SignalKite as Sprite2D
	var line := $KiteString as Line2D
	kite.visible = stage > 0
	line.visible = kite.visible
	var height := 97.0 * stage
	kite.position = Vector2(126 * stage, -34 - height - 42 * sin(stage*PI))
	kite.rotation = lerpf(-0.38,0.22,stage)
	var knot := kite.position + Vector2(-12,-54).rotated(kite.rotation)
	line.points = PackedVector2Array([Vector2(15,-27),knot*0.48+Vector2(2,-3),knot])

func _mount(prop: int) -> Sprite2D:
	var mechanism := Gear.new()
	mechanism.part = prop
	mechanism.position.y = 4
	add_child(mechanism)
	return mechanism


func _lower_wheel(progress: float) -> void:
	var point: Vector2 = data.pulley
	main.position = point.lerp(Vector2.DOWN * Objects.bury(data.object), progress)
	var drum: Vector2 = data.drum
	var shaft := point + Vector2.UP * 105
	haul.points = PackedVector2Array([drum, drum.lerp(shaft, 0.5) + Vector2.DOWN * (8 - progress * 6),
			shaft, main.position + Vector2.UP * 35])


# Use the same ordered stamps as the receipt. A skier can cross
# any two flags, collect the pennant later, then reload on the ridge.
func place_sack() -> void:
	sack.hide()
	if taken and not GameManager.has_story_flag(data.parcel.service):
		for key: String in sack_stops:
			if not GameManager.has_story_flag(key):
				sack.position = sack_stops[key]
				sack.show()
				break


func _changed(flag: String, active: bool) -> void:
	if flag == data.flag:
		taken = active
	if haul and flag == data.needs:
		if lowering: lowering.kill()
		if active:
			lowering = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			lowering.tween_method(_lower_wheel, 0.0, 1.0, 1.1)
		else:
			_lower_wheel(0.0)
	if is_instance_valid(sack) and (flag in sack_stops or flag in [data.flag, data.parcel.service]):
		place_sack()
		if taken and flag == data.parcel.service and active:
			var hud := get_tree().current_scene.get_node_or_null("HUD")
			if hud:
				hud.show_echo(data.parcel.sent, Gifts.receipt(data.parcel.gift))
	if extra_bundle and flag == data.delivery:
		_apply()
	if flag == data.flag or flag == data.get("needs", "") or flag in data.get("requires",[]) or (flag == "spare_lining" and data.get("lining",false)):
		_apply()
		_caption()


func _apply() -> void:
	if main is Record:
		main.mark(taken)
		return
	if data.kind == "medicine":
		main.visible = not taken and _fits()
		if extra_bundle:
			extra_bundle.visible = main.visible and GameManager.has_story_flag(data.delivery)
		return
	if tray:
		tray.refresh(taken)
		return
	if standard:
		standard.refresh(taken)
		return
	if mechanism:
		mechanism.refresh(_fits(), taken)
		return
	if forge:
		forge.refresh(_fits(), taken)
		return
	if main is Drive or main is Valve or main is Tuning:
		main.refresh(_fits(), taken)
		return
	if data.kind == "relay":
		if main is Console or main is Instrument:
			main.refresh()
			return
		if glass:
			glass.visible = taken or _fits()
			_focus_glass(1.0 if taken else 0.0)
		if data.flag == "rescue_kite": _launch(1 if taken else 0)
		main.modulate = Color.WHITE if _fits() else Color("#8698ab")
		if taken:
			main.modulate = Color("#ffe6b9")
			if data.object == Objects.SAIL: Objects.turn(main, data.flag == "east_wheel")
			if data.has("dispatch") or data.get("take",false): main.hide()
		if reflection:
			reflection.enabled = taken
			if flame:
				flame.visible = taken
			else:
				Gear.glass(main, taken)
		if data.has("parcel"):
			# The empty lantern on the rack is never the working light.
			if data.object == Objects.LAMP:
				Gear.glass(main, false)
			main.visible = not taken
			if haul: haul.visible = not taken
	if fitting:
		if data.kind == "sled":
			# The loose runner leans on the blocks until the sled departs.
			fitting.visible = _fits() and not taken
		else:
			# A part in the pack is not yet on the machine.
			fitting.visible = taken
			fitting.position = socket
			fitting.rotation = -0.16 if data.kind == "dial" else 0.0
			fitting.modulate = Color("#ffebbf")
			main.modulate = Color("#fff6dc") if taken else Color.WHITE
	if taken:
		if data.kind in ["record", "cache"]:
			main.modulate = Color("#6f899b")
		elif data.kind == "brake":
			main.flip_h = true
		elif data.kind == "sled":
			main.hide()
	if main.has_method("set_lit"):
		main.set_lit(taken)


# Only a live interaction plays the gesture. Restoring the flag seats
# the part immediately, even if the last room closed during the reach.
func _insert_part(t: float) -> void:
	if not taken:
		return
	var grip: Vector2 = rider.work_grip("fit") if is_instance_valid(rider) else Vector2.INF
	if not grip.is_finite():
		t = 1.0
		grip = to_global(socket)
	fitting.show()
	fitting.position = to_local(grip).lerp(socket, t)
	fitting.rotation = (-0.16 if data.kind == "dial" else 0.0) - 0.48 * (1.0 - t)


func _fits() -> bool:
	if data.get("lining",false) and not EquipmentManager.has_unlocked(EquipmentManager.Slot.SUIT) and not GameManager.has_story_flag("spare_lining"):
		return false
	for key: String in data.get("requires",[]):
		if not GameManager.has_story_flag(key): return false
	return not data.has("needs") or GameManager.has_story_flag(data.needs)


func _caption() -> void:
	if Road.FIXTURES.has(data.flag):
		var clue: Array = Road.FIXTURES[data.flag]
		approach_name = "" if taken else clue[0]
		prompt_label.text = clue[1] if _fits() else "查看" + clue[0]
		return
	var verb: String = data.get("verb", "察看")
	if taken and main is Console:
		verb = "重听"
	elif not _fits():
		verb = "试音" if main is Console else "察看"
	elif Stock.PARTS.has(data.flag):
		verb = Stock.PARTS[data.flag][2]
	elif data.kind == "medicine":
		verb = "补给"
	elif main is Record:
		verb = Record.MARKS[data.flag][2]
	elif data.kind in ["record", "plate", "cache", "relic"]:
		verb = "拾取"
	prompt_label.text = verb


# An equipped filter can be readied just before landing on its mount.
# It is still fitted on the ground. Releasing the brake, taking a hit
# or rising through the shelf discards the press. Keep dispatches,
# valves and inspections strictly on the spot.
func approach_radius() -> float:
	if taken:
		return 0.0
	if glass:
		if not is_instance_valid(rider) or not rider._brake_held or not rider.can_take_trail_action() \
				or not _fits() or absf(rider.velocity.x) > 118:
			return 0.0
		var gap := to_local(rider.global_position + Vector2.DOWN * 24)
		if absf(gap.x) > 85 or absf(gap.y) > 37 or (not rider.is_on_floor() and rider.velocity.y <= 0):
			return 0.0
		return 98.0
	if Road.FIXTURES.has(data.flag):
		return 125.0
	if not (data.kind in ["record", "medicine", "cache"] or data.get("take", false)):
		return 0.0
	if data.kind == "medicine" and GameManager.player_hp >= GameManager.player_max_hp:
		return 0.0
	return 98.0 if _fits() else 0.0


func can_focus() -> bool:
	if lowering and lowering.is_running():
		return false
	if data.kind == "medicine" and (not _fits() or GameManager.player_hp >= GameManager.player_max_hp):
		return false
	if taken and data.flag != "organ_stop":
		return false
	if not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var reach := approach_radius()
	if reach > 0.0:
		return within_reach(rider, reach)
	return (
		absf(rider.global_position.y - global_position.y + 25.0) < 56
		and absf(rider.global_position.x - global_position.x) < 92
		and Lane.share_lane(rider, self, Vector2.UP * 18, countertop)
	)


func _open_relief(fitted: bool) -> bool:
	if not data.has("opens") or GameManager.has_story_flag(data.opens):
		return false
	if data.has("recall"):
		if fitted or GameManager.has_story_flag(data.recall.missing):
			return false
		if not GameManager.chart_has_room(get_parent().world.scene_file_path, data.recall.room):
			return false
	GameManager.set_story_flag(data.opens)
	if not fitted:
		SaveSystem.save()
	return true


func use_focused() -> void:
	if not can_focus():
		return
	if taken:
		main.listen()
		return
	var fitted := _fits()
	var opened := _open_relief(fitted)
	if not fitted:
		if Road.FIXTURES.has(data.flag) and not opened:
			Road.check_fitting(self)
			return
		var missing := standard.missing() if standard else Stock.missing(data, get_parent())
		if not missing.is_empty():
			InteractionFocus.observe(self, missing)
		if opened and data.has("recall"):
			rider.reach_for_keepsake(global_position)
			if main is Instrument:
				main.strike()
			return
		if main is Console:
			main.listen()
			return
		if main is Instrument:
			main.strike()
			var cue := (main as Instrument).waiting_for()
			if not cue.is_empty():
				InteractionFocus.observe(self, cue)
				return
			if data.get("finish", false):
				return
		if main is Drive:
			main.touch()
		if missing.is_empty() and data.has("hint"):
			InteractionFocus.observe(self, data.hint)
		return
	if data.kind == "medicine":
		if GameManager.player_hp >= GameManager.player_max_hp:
			return
		var delivered := data.has("delivery") and GameManager.has_story_flag(data.delivery)
		var supply := preload("res://scripts/effects/InHand.gd").new()
		add_child(supply)
		var bundle := extra_bundle if delivered else main
		supply.medicine(rider, bundle.to_global(bundle.get_rect().get_center()), delivered)
		GameManager.heal(66 if delivered else 44)
	var gesture := "gather"
	var install: bool = is_instance_valid(fitting) and data.kind != "sled"
	if mechanism:
		gesture = "haul" if data.flag == "sun_knocker" else "turn"
	elif data.flag == "rime_inlet" or data.kind in ["dial", "rack"] or install or forge or glass \
			or (main is Drive and main.carries_tool()):
		gesture = "fit"
	elif standard or data.kind in ["sled", "brake"]:
		gesture = "haul"
	elif data.kind == "valve" or main is Drive:
		gesture = "turn"
	rider.reach_for_keepsake(global_position, gesture)
	if tray:
		tray.lift()
	if data.has("story"):
		if StoryLogManager.record_entry(data.flag, data.label, data.story, place, data.get("paper", "遗物"), false):
			var scene := get_tree().current_scene
			var hud := scene.get_node_or_null("HUD") if scene else null
			if hud:
				hud.show_echo(data.story.get_slice("\n", 0), data.label)
		if data.flag == "undelivered_mail":
			preload("res://scripts/patrol/MailRelay.gd").add_receipt()
	if data.kind == "sled":
		get_parent().release_sled(position)
	GameManager.set_story_flag(data.flag)
	if main is Tuning:
		main.test()
	elif install:
		# The lock and inventory commit now. Only the light waits for contact.
		main.set_lit(false)
		fitting.hide()
		var placement := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		placement.tween_interval(0.15)
		placement.tween_method(_insert_part, 0.0, 1.0, 0.23).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		placement.tween_callback(_apply)
	if standard:
		standard.start()
	elif mechanism:
		mechanism.start()
	elif data.kind == "relay":
		if data.flag == "rescue_kite":
			_launch(0)
			create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_method(_launch,0.0,1.0,1.6)
		if forge:
			forge.fit()
		elif main is Console:
			main.listen()
		elif main is Instrument:
			main.strike()
		elif data.has("dispatch"):
			get_parent().attach_load(data)
		elif glass:
			_lens_hand = to_local(rider.global_position) + Vector2.UP * 11
			_focus_glass(0.0)
			var focus := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			focus.tween_method(_focus_glass, 0.0, 1.0, 0.64)
		elif main.visible and data.object != Objects.SAIL:
			var rise := create_tween().set_trans(Tween.TRANS_SINE)
			rise.tween_property(main,"rotation",0.11,0.1)
			rise.tween_property(main,"rotation",-0.09,0.14)
			rise.tween_property(main,"rotation",0.0,0.21)
	if data.get("camp", false):
		get_parent().world.make_camp(global_position + Vector2.UP * 30)
	if data.has("story"):
		NotificationManager.record_entry(data.label, data.story)
	elif data.flag == Gifts.WARP:
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud:
			hud.show_echo(Gifts.tack_hint(), "雪服 · 回帆")
	elif data.has("parcel"):
		var post: Dictionary = data.parcel
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud:
			if Gifts.earned(post.gift):
				hud.show_echo(post.sent, Gifts.receipt(post.gift))
			else:
				hud.show_echo(post.waiting)
	elif not data.label.is_empty() and data.kind in ["relic", "cache"]:
		NotificationManager.show_item_acquired(data.label, "")
	if main is Drive:
		main.touch()
	elif not mechanism and not forge and not main is Console and not main is Instrument and not main is Tuning and data.kind != "sled":
		SoundManager.play_narrative_chime()
	SaveSystem.save()

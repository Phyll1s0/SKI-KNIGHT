extends "res://tests/SkiTraversalAudit.gd"

# Inventory the live tree after the map has installed annexes and materialised
# its ambush. Names, colour variations and duplicate instances are not species.
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const STAGES := {
	"TestMap": ["BellCourier", "SnowmanSoldier", "IceTurret", "ConeRoller"],
	"GlacierMaze": ["GlacierGuard", "IceCat", "IceTurret", "SkyWatch", "SwitchbackScout"],
	"BlizzardHighlands": ["RedSailCaptain", "KiteHerald", "RimeIbex", "SkyWatch", "ReelRunner", "IceCaliper"],
	"IceCave": ["MillOverseer", "CinderMole", "EchoShell", "ShaftPress", "ListeningBell", "BoringBell"],
	"SnowyPeak": ["AstralPriestess", "MirrorSkater", "ArmoredIceBear", "CrownOracle", "GaleFalcon"],
}
const KEEPERS := ["IceLynx","FrozenGuard","AvalancheGiant","SnowKing"]
const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
var chapters := {}
var prior := Vector4.ZERO
var paintings := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	for stage: String in STAGES:
		await _inspect(stage)
	for stage: String in preload("res://scripts/systems/MountainJourney.gd").BOOKS:
		await _side_roads(stage)
	for species in chapters:
		var acts: Array = chapters[species]
		_expect(acts.size() <= 2 and acts[-1]-acts[0] <= 1,species+" appears outside adjacent acts: "+str(acts))
	for message in failures: push_error(message)
	if failures.is_empty(): print("REGIONAL_ROSTER_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _side_roads(stage: String) -> void:
	var map = load("res://scenes/maps/"+stage+".tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(6)
	var book = map.book
	var camps := 0
	var guards := 0
	var coffers := 0
	var rooms := 0
	var marks := {}
	for room in book.routes.values():
		if room.category != book.SIDE and not (room.category == book.HIDDEN and room.width > 7500):
			continue
		rooms += 1
		var here := 0
		var faces := []
		var purses := 0
		var sentries := 0
		for task in room.stops:
			if task.kind == "cache" and task.has("gold"):
				if task.tune.is_empty(): purses += 1
				await _check_coffer(map, room, task)
				coffers += 1
			if task.kind == "shelter":
				camps += 1
				map.get_node("Player").travel_rescue_passage(room.origin + task.place + Vector2(book.STOP_SHIFT, -38))
				await _frames(36)
				var saved := SaveSystem.read_slot(SaveSystem.active_slot)
				_expect(map.active.route.id == room.id and map.active.marks.has(task.flag), room.id + " visible fire")
				_expect(saved.get("respawn_scene", "") == map.scene_file_path and
					absf(saved.get("respawn_y", 0.0) - room.origin.y - task.place.y) < 80, room.id + " saved at the right elevation")
			if task.kind not in ["patrol", "guard"]:
				continue
			here += 1
			if task.has("watching"): sentries += 1
			if task.kind == "guard":
				guards += 1
				_expect(task.flag == EquipmentManager.SIDE_KEEPERS[book.chapter - 1], "optional keeper grants iron: " + stage)
			_expect(not marks.has(task.flag), room.id + " independent patrol clear flag")
			marks[task.flag] = true
			_expect(task.actor in STAGES[book.parent_map], room.id + " native species")
			_expect(task.actor not in faces, room.id + " repeats " + task.actor)
			faces.append(task.actor)
			for other in room.ports + room.stops:
				if other == task: continue
				if task.has("watching") and other.get("flag") == task.watching:
					var reach := absf(other.place.x + book.STOP_SHIFT - task.place.x)
					_expect(other.kind == "cache" and other.tune.is_empty() and reach >= 280 and
						reach <= 550 and absf(other.place.y - task.place.y) < 130, room.id + " nearby sentry")
					continue
				var gap := absf(other.place.x - task.place.x)
				_expect(gap >= 950 or absf(other.place.y - task.place.y) > 250, room.id + " room to brake before " + other.get("flag", "gate"))
		_expect(sentries == purses and purses <= 1, room.id + " one sentry per purse")
		_expect(here - sentries > 0 and here - sentries <= 3, room.id + " independent side patrols")
	_expect(camps == (2 if book.chapter == 5 else 1) and guards == 1, stage + " side fires and one optional sentinel")
	_expect(book.completed == EquipmentManager.CROSSINGS[book.chapter - 1], stage + " first crossing grants iron")
	_expect(coffers == 8 + mini(book.chapter, 4), stage + " eight purses and hidden lockboxes")
	print("SIDE_ROSTER ", stage, " rooms=", rooms, " foes=", marks.size(), " fires=", camps)
	get_tree().current_scene = self
	map.free()
	await _frames(3)

func _check_coffer(map, room: Dictionary, task: Dictionary) -> void:
	var player = map.get_node("Player")
	var point: Vector2 = room.origin + task.place + Vector2(map.book.STOP_SHIFT, -34)
	player.travel_rescue_passage(point)
	var arrival_hp := GameManager.player_hp
	await _frames(36)
	var box = map.active.marks[task.flag]
	_expect(box.can_focus() and not box._opened and not box._unlatched(), task.flag + " advertises a usable lock")
	_expect(box.prompt_label.text == ("按住开箱" if task.tune.is_empty() else "读信"),
			task.flag + " names the way to open it")
	var gold := GameManager.gold
	var wax := EquipmentManager.parts_available(EquipmentManager.Slot.SNOWBOARD)
	var clasps := SnowOathManager.earned_clasps().size()
	if task.tune.is_empty():
		var sentry := "sentry_" + str(room.id)
		var actor = map.active.actors.get(sentry)
		_expect(is_instance_valid(actor) and room.stops.any(
			func(stop): return stop.flag == sentry and stop.get("watching") == task.flag),
			task.flag + " under watch")
		box.use_focused()
		_expect(not box._opened and not box._unlatched() and GameManager.gold == gold, "a closed purse pays nothing")
		if is_instance_valid(actor):
			_expect(actor.is_on_floor() or actor.is_in_group("air_patrol"), sentry + " stable footing")
			_expect(actor.exp_reward == 0 and actor.gold_max == 0, sentry + " no second payout")
			if task.gold % 2 == 0:
				actor.take_damage(999, player.global_position)
				_expect(GameManager.has_story_flag(sentry) and GameManager.gold - gold in range(2, 6), sentry + " single clear payout")
				gold = GameManager.gold
			else:
				player.back_cut.emit(player)
				_expect(not box._unlatched(), "another target cannot free " + task.flag)
				player.back_cut.emit(actor)
				_expect(not GameManager.has_story_flag(sentry) and gold == GameManager.gold, "a back cut need not kill")
			_expect(box.can_focus() and box._unlatched(), task.flag + " releases its seal")
			var unlocked := SaveSystem.read_slot(SaveSystem.active_slot)
			var latch: String = sentry if task.gold % 2 == 0 else task.flag + "_freed"
			_expect(unlocked.story_flags.get(latch, false) and not unlocked.story_flags.has(task.flag)
				and unlocked.gold == gold, task.flag + " preserves the released seal and purse before opening")
		_expect(GameManager.player_hp == arrival_hp, task.flag + " time to interact before first hit")
		_expect(task.gold >= 10 and task.gold <= 20, task.flag + " a modest single payout")
	if not task.tune.is_empty():
		_expect(room.hidden, task.flag + " behind a secret entrance")
		EquipmentManager.equip(Gifts.LAMP.slot)
		GameManager.set_story_flag(Gifts.LAMP.part)
		GameManager.set_story_flag(Gifts.LAMP.service, false)
		Input.action_press("brake")
		await _frames(4)
		_check_light(box, 0)
		GameManager.set_story_flag(Gifts.LAMP.service)
		await _frames(3)
		_check_light(box, -1 if task.tune[0] == "大" else 1)
		Input.action_release("brake")
		await _frames(2)
		_check_light(box, 0)
		Input.action_press("brake")
		await _frames(2)
		box.use_focused()
		box._ring(1 if task.tune[0] == "大" else -1)
		_expect(not box._unlatched() and box._heard.is_empty(), task.flag + " rejects wrong opening")
		for note in task.tune:
			var side := -1 if note == "大" else 1
			_check_light(box, side)
			box._ring(side)
		_check_light(box, 0)
		Input.action_release("brake")
		var saved := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(saved.story_flags.get(task.flag + "_tuned", false) and not saved.story_flags.has(task.flag),
			task.flag + " unlock and award are separate saves")
		box = _reload_coffer(map, box, saved)
		_expect(box._unlatched() and not box._opened and box.can_focus(),
			task.flag + " return to a solved but unclaimed box")
		_expect(wax == EquipmentManager.parts_available(EquipmentManager.Slot.SNOWBOARD) and
			clasps == SnowOathManager.earned_clasps().size(), task.flag + " nothing paid before opening")
	box.use_focused()
	box.use_focused()
	var archive := SaveSystem.read_slot(SaveSystem.active_slot)
	if task.tune.is_empty():
		_expect(archive.story_flags.has("sentry_" + room.id) == (task.gold % 2 == 0), task.flag + " claiming is not a kill")
	box = _reload_coffer(map, box, archive)
	box.use_focused()
	_expect(box._opened and not box.can_focus() and archive.story_flags.get(task.flag, false),
		task.flag + " stays open")
	_expect(GameManager.gold == gold + task.gold and archive.gold == GameManager.gold, task.flag + " paid once and saved")
	var has_wax := not EquipmentManager.part_for_cache(task.flag).is_empty()
	_expect(EquipmentManager.parts_available(EquipmentManager.Slot.SNOWBOARD) == wax + int(has_wax),
		task.flag + " wax paid once")
	_expect(SnowOathManager.earned_clasps().size() == clasps + int(task.flag in SnowOathManager.SOCKETS),
		task.flag + " clasp paid once")

func _check_light(box, expected: int) -> void:
	for side in [-1, 1]:
		_expect(box._bells[side].lit_by_lens == (expected == side),
			box.data.flag + " light after " + box._heard + " expected " + str(expected))

func _reload_coffer(map, box, archive: Dictionary):
	var task: Dictionary = box.data
	box.free()
	GameManager.story_flags.clear()
	SaveSystem.apply_progress(archive, true)
	map.active._place(task)
	return map.active.marks[task.flag]

func _damage(actor) -> int:
	if "slash_damage" in actor: return maxi(actor.slash_damage,actor.pounce_damage)
	if "charge_damage" in actor: return maxi(actor.swipe_damage,actor.charge_damage)
	return actor.attack_damage

# Ignore transparent padding and compression noise. Compare the elite's
# neutral silhouette with the tallest ordinary pose, including spread wings.
func _edge(image: Image, origin: Vector2i, cell: Vector2i, down: bool) -> int:
	for dy in cell.y:
		var y := dy if down else cell.y - 1 - dy
		for x in range(0,cell.x,2):
			if image.get_pixel(origin.x+x,origin.y+y).a > 0.4: return y
	return -1

func _silhouettes(sheet: Texture2D, grid: Vector2i) -> Array[int]:
	var key := sheet.resource_path
	if paintings.has(key): return paintings[key]
	var image := sheet.get_image()
	if image.is_compressed(): image.decompress()
	var cell := Vector2i(image.get_size()) / grid
	var heights: Array[int] = []
	for row in grid.y:
		for col in grid.x:
			var p := Vector2i(col,row) * cell
			# A translucent wash in the outer corners flashes as a rectangle
			# against the dark side of a ridge, even when the silhouette is OK.
			if cell.y == 512 and cell.x in [384,512]:
				var alpha := 0.0
				for x in [4,cell.x-5]:
					for y in [4,cell.y-5]:
						alpha += image.get_pixelv(p+Vector2i(x,y)).a
				_expect(alpha/4 < 0.04,"%s has a matte at %s" % [key,p])
			var top := _edge(image,p,cell,true)
			if top < 0: continue
			heights.append(_edge(image,p,cell,false) - top + 1)
	paintings[key] = heights
	return heights

func _height(actor) -> float:
	var paint := actor.get_node_or_null("Sprite2D") as Sprite2D
	if not paint or not paint.texture: return 0.0
	var grid: Vector2i = actor.get_meta("test_main_grid",Vector2i(paint.hframes,paint.vframes))
	var sheets := []
	if "pose_pages" in actor:
		sheets = actor.pose_pages
	elif "PAGES" in actor:
		sheets = actor.PAGES
	else:
		sheets = [actor.get_meta("test_main_page",paint.texture)]
	var heights: Array[int] = []
	var seen := {}
	for sheet in sheets:
		if sheet == null or seen.has(sheet):
			_expect(false,str(actor.name)+" missing or repeated pose page")
			continue
		seen[sheet] = true
		heights.append_array(_silhouettes(sheet,grid))
	var special: bool = actor.is_in_group("pass_elite")
	_expect(heights.size() >= (24 if special else 18),str(actor.name)+" too few poses: "+str(heights.size()))
	if heights.is_empty(): return 0.0
	var base: float = actor.get_meta("test_standing_scale",paint.scale.y)
	if special: return heights[0] * base
	var largest: float = heights.max() * base
	if "STEP_SHEET" in actor:
		var steps := _silhouettes(actor.STEP_SHEET,Vector2i(4,2))
		_expect(steps.size()==8,str(actor.name)+" needs a complete step cycle")
		if not steps.is_empty(): largest = maxf(largest,steps.max()*actor.STEP_SIZE)
	if "SWIPE_SHEET" in actor:
		var strikes := _silhouettes(actor.SWIPE_SHEET,Vector2i(4,2))
		_expect(strikes.size()==8,str(actor.name)+" needs a complete swipe")
		if not strikes.is_empty(): largest = maxf(largest,strikes.max()*actor.SWIPE_SIZE)
	return largest

func _inspect(stage: String) -> void:
	var map = load("res://scenes/maps/"+stage+".tscn").instantiate()
	map.area_title = ""
	map.cold_zone = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	# Before the first physics step, actors have not compressed for a stride.
	for actor in get_tree().get_nodes_in_group("enemy"):
		if map.is_ancestor_of(actor) and actor.has_node("Sprite2D"):
			var sprite: Sprite2D = actor.get_node("Sprite2D")
			actor.set_meta("test_main_page",sprite.texture)
			actor.set_meta("test_main_grid",Vector2i(sprite.hframes,sprite.vframes))
			actor.set_meta("test_standing_scale",sprite.scale.y)
	await _frames(16)
	var act: int = map.encounter_chapter
	if act == 4:
		_expect(map.start_dark_ambush(false,false),"ice cavern ambush installed")
		await _frames(12)
	var rooms_by_species := {}
	var elite
	var normal := {}
	var tallest := 0.0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not map.is_ancestor_of(enemy) or not enemy.is_visible_in_tree() or not enemy.is_physics_processing(): continue
		if enemy.is_queued_for_deletion() or not enemy.can_process(): continue
		var species: String = enemy.scene_file_path.get_file().get_basename()
		if species in KEEPERS: continue
		_expect(not species.is_empty() and species in STAGES[stage],stage+" unexpected "+species+" / "+enemy.name)
		if not chapters.has(species): chapters[species] = []
		if act not in chapters[species]: chapters[species].append(act)
		var position: Vector2 = enemy.global_position
		var room := RULES.get_spawn_room_id(enemy)
		if not rooms_by_species.has(species): rooms_by_species[species] = {}
		rooms_by_species[species][room] = true
		_expect(not room.is_empty(), stage+" unassigned patrol "+enemy.name)
		var height := _height(enemy)
		print("ROSTER ",act," ",species," ",enemy.name," ",position," ",room,
			" hp=",enemy.max_hp," hit=",_damage(enemy)," height=",snappedf(height,0.1))
		if enemy.is_in_group("pass_elite"):
			_expect(species==STAGES[stage][0] and elite==null,stage+" dedicated elite")
			elite = enemy
		else:
			tallest = maxf(tallest,height)
			if not normal.has(species):
				normal[species] = Vector2(enemy.max_hp,_damage(enemy))
	for species: String in STAGES[stage]:
		_expect(rooms_by_species.has(species),stage+" missing live "+species)
	_expect(normal.size() == [3,4,5,5,4][act-1] and elite!=null,stage+" wrong number of ordinary enemies or missing elite")
	for species: String in normal:
		if act in [2,3,4]:
			_expect(rooms_by_species[species].size() >= 2,stage+" needs "+species+" in separate rooms")
	if elite and not normal.is_empty():
		var average := Vector2.ZERO
		for stats: Vector2 in normal.values(): average += stats
		average /= normal.size()
		var curve := Vector4(average.x,average.y,elite.max_hp,_damage(elite))
		var scale_ratio := _height(elite)/maxf(1,tallest)
		print("BALANCE ",stage," ",curve," elite/normal=",snappedf(scale_ratio,0.01))
		_expect(scale_ratio>=1.5,stage+" elite must be visibly larger")
		for i in 4:
			_expect(curve[i] > prior[i],stage+" difficulty must increase "+str(curve)+" vs "+str(prior))
		prior = curve
	get_tree().current_scene = self
	map.free()
	await _frames(3)

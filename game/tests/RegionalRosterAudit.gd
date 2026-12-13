extends "res://tests/SkiTraversalAudit.gd"

# Inventory the live tree after the map has installed annexes and materialised
# its ambush. Names, colour variations and duplicate instances are not species.
const STAGES := {
	"TestMap": ["BellCourier", "SnowmanSoldier", "IceTurret", "ConeRoller"],
	"GlacierMaze": ["GlacierGuard", "IceCat", "IceTurret", "SkyWatch"],
	"BlizzardHighlands": ["RedSailCaptain", "KiteHerald", "SwitchbackScout", "RimeIbex", "SkyWatch"],
	"IceCave": ["MillOverseer", "CinderMole", "EchoShell", "ShaftPress", "ListeningBell",
		"ReelRunner", "IceCaliper", "BoringBell"],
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
	for species in chapters:
		var acts: Array = chapters[species]
		_expect(acts.size() <= 2 and acts[-1]-acts[0] <= 1,species+" appears outside adjacent acts: "+str(acts))
	for message in failures: push_error(message)
	if failures.is_empty(): print("REGIONAL_ROSTER_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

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

func _silhouettes(sheet: Texture2D, paint: Sprite2D) -> Array[int]:
	var key := sheet.resource_path
	if paintings.has(key): return paintings[key]
	var image := sheet.get_image()
	if image.is_compressed(): image.decompress()
	var cell := Vector2i(image.get_width()/paint.hframes,image.get_height()/paint.vframes)
	var heights: Array[int] = []
	for row in paint.vframes:
		for col in paint.hframes:
			var p := Vector2i(col,row) * cell
			var top := _edge(image,p,cell,true)
			if top < 0: continue
			heights.append(_edge(image,p,cell,false) - top + 1)
	paintings[key] = heights
	return heights

func _height(actor) -> float:
	var paint := actor.get_node_or_null("Sprite2D") as Sprite2D
	if not paint or not paint.texture: return 0.0
	var sheets := []
	if "resting_sheet" in actor:
		sheets = [actor.resting_sheet,actor.motion_sheet]
		if actor.action_sheet: sheets.append(actor.action_sheet)
	elif "PAGES" in actor:
		sheets = actor.PAGES
	else:
		sheets = [paint.texture]
	var heights: Array[int] = []
	var seen := {}
	for sheet in sheets:
		if sheet == null or seen.has(sheet):
			_expect(false,str(actor.name)+" missing or repeated pose page")
			continue
		seen[sheet] = true
		heights.append_array(_silhouettes(sheet,paint))
	var special: bool = actor.is_in_group("pass_elite")
	_expect(heights.size() >= (18 if special else 12),str(actor.name)+" too few poses: "+str(heights.size()))
	if heights.is_empty(): return 0.0
	var base: float = actor.get_meta("test_standing_scale",paint.scale.y)
	return (heights[0] if special else heights.max()) * base

func _inspect(stage: String) -> void:
	var map = load("res://scenes/maps/"+stage+".tscn").instantiate()
	map.area_title = ""
	map.cold_zone = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	# Before the first physics step, actors have not compressed for a stride.
	for actor in get_tree().get_nodes_in_group("enemy"):
		if map.is_ancestor_of(actor) and actor.has_node("Sprite2D"):
			actor.set_meta("test_standing_scale",actor.get_node("Sprite2D").scale.y)
	await _frames(16)
	var act: int = map.encounter_chapter
	if act == 4:
		_expect(map.start_dark_ambush(false,false),"ice cavern ambush installed")
		await _frames(12)
	var found := {}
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
		found[species] = true
		var position: Vector2 = enemy.global_position
		var room := RULES.get_spawn_room_id(enemy)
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
		_expect(found.has(species),stage+" missing live "+species)
	_expect(normal.size() >= 3 and elite!=null,stage+" needs three species and an elite")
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

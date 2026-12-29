extends "res://tests/LatePatrolAudit.gd"

# Reuse the isolated slope fixture, not a flat mock arena. Wait for the AI
# to choose a move on its own and inspect the pages that were actually shown.
const COURTS := {
	"BellCourier": ["TestMap",Vector2(4380,516),"TELL","COMMIT","RECOVER"],
	"PostRoadPatrol": ["TestMap",Vector2(6738,788),"CURL","ROLL","UNFURL"],
	"GlacierGuard": ["GlacierMaze",Vector2(2120,224),"TELL","COMMIT","RECOVER"],
	"RidgeIbex": ["BlizzardHighlands",Vector2(2480,235),"KNEEL","BOUND","SKID"],
	"VaneKite": ["BlizzardHighlands",Vector2(1374,532),"REEF","GUST","SLACK"],
	"GalleryMiner": ["IceCave",Vector2(1853,428),"DIG","BURST","SPENT"],
	"InspectionPress": ["IceCave",Vector2(2830,1270),"CRANK","DROP","JAM"],
	"PassDancer": ["SnowyPeak",Vector2(993,773),"FOLD","CROSS","BRAKE"],
}

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.developer_mode_enabled = false
	GameManager.story_flags.clear()
	for id: String in COURTS:
		var site: Array = COURTS[id]
		await _open(id,site)
		await _sequence(id,site)
		var permanent: bool = foe.is_in_group("pass_elite")
		if permanent: await _finish_guard()
		if id == "GalleryMiner": await _returning_patrol(id)
		await _close()
		if permanent:
			var revisit = load("res://scenes/maps/"+site[0]+".tscn").instantiate()
			revisit.area_title = ""
			get_tree().root.add_child(revisit)
			await _frames(3)
			_expect(not revisit.has_node(id),label+"elite stays cleared")
			revisit.free()
			await _frames(2)
	for attempt in BlinkCase.values():
		await _veil(attempt)
	for message in failures: push_error(message)
	if failures.is_empty(): print("ALPINE_DUEL_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _sequence(id: String, site: Array) -> void:
	var sheets := {}
	var poses := {}
	var hp := GameManager.player_hp
	var tell := -1
	var action := -1
	var rest := -1
	if site[0] == "IceCave":
		_expect(is_zero_approx(foe.light_strength()), label + "no light through the dark before the tell")
	for i in 320:
		var beat := _beat()
		var sprite: Sprite2D = foe.sprite
		sheets[sprite.texture] = true
		poses[[sprite.texture,sprite.frame]] = true
		if id == "InspectionPress":
			_check_cable(sprite, beat)
		if beat == site[2] and tell < 0: tell = i
		if beat == site[2] and i-tell == 14 and site[0] == "IceCave":
			world._update_cave_darkness_overlay()
			var light: Vector4 = world._darkness_material.get_shader_parameter("chime")
			var target: Vector2 = world.get_canvas_transform()*foe.light_origin()
			_expect(light.w > 0.75 and Vector2(light.x,light.y).distance_to(target)<2,label+"lit before release")
		if beat == site[3] and action < 0:
			action = i
			_expect(GameManager.player_hp == hp,label+"safe until release")
		if beat == site[4] and rest < 0: rest = i
		if rest >= 0 and i >= rest+26: break
		await _frames(1)
	print("DUEL ",id," ",[tell,action,rest]," hit=",hp-GameManager.player_hp,
		" poses=",poses.size()," ",rider.global_position," / ",foe.global_position)
	_expect(tell >= 0 and action-tell >= 26 and rest > action,label+"visible tell, action and rest")
	_expect(sheets.has(foe.motion_sheet) and poses.size() >= 9,label+"animated follow-through")
	_expect(sheets.has(foe.action_sheet),label+"shows the action page")
	if id == "VaneKite":
		_expect(foe.caught and GameManager.player_hp == hp,label+"braking catches the gust")
	else:
		_expect(hp-GameManager.player_hp == foe.attack_damage,label+"one hit, never stacked")
	_expect(not world._is_enemy_overlapping_terrain(foe,foe.body),label+"clear after attack")
	if id == "GalleryMiner":
		_expect(is_zero_approx(foe.light_strength()), label + "the lamp dims after surfacing")
	if id == "InspectionPress":
		for tick in 130:
			_check_cable(foe.sprite, _beat())
			if _beat() == "IDLE": break
			await _frames(1)
		_expect(_beat() == "IDLE" and hp - GameManager.player_hp == foe.attack_damage,
			label + "the winch retracts after a single hit")
		_expect(is_zero_approx(foe.light_strength()), label + "no idle glow once retracted")

func _check_cable(paint: Sprite2D, beat: String) -> void:
	var page := [foe.resting_sheet, foe.motion_sheet, foe.action_sheet].find(paint.texture)
	var index := page * 6 + paint.frame
	var local_ring: Vector2 = paint.get_rect().position + foe.RINGS[index]
	_expect(foe.ring.distance_to(paint.transform * local_ring) < 0.5, label + "hoist stays at the ring")
	_expect(foe.anchored and foe.pulley.is_finite() and foe.to_global(foe.ring).y > foe.pulley.y + 12.0,
		label + "the ring hangs clear of the ice even at full compression")
	if beat in ["IMPACT", "JAM"]:
		var foot := paint.to_global(paint.get_rect().position + foe.SHOES[index])
		var height: float = (foot - foe.deck).dot(Vector2.UP.rotated(foe.bank))
		_expect(absf(height) < 1.0, label + "rebound does not lift the shoe")

func _finish_guard() -> void:
	var flag: String = foe.victory_flag
	var purse := GameManager.gold
	var reward: int = foe.gold_max*2
	var checkpoint: Vector2 = GameManager.respawn_position
	foe.take_damage(foe.hp-1,rider.global_position)
	rider.travel_rescue_passage(foe.global_position+Vector2(-52,5))
	Input.action_release("brake")
	Input.action_press("move_right")
	await _frames(2)
	Input.action_release("move_right")
	await _slash()
	await _frames(40)
	_expect(not is_instance_valid(foe) and world._respawn_queue.is_empty(),label+"not on respawn timer")
	_expect(GameManager.has_story_flag(flag),label+"elite defeated by melee")
	_expect(SaveSystem.has_save(),label+"autosave upon victory")
	if not SaveSystem.has_save(): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(data.story_flags.get(flag,false) and GameManager.respawn_position==checkpoint,label+"save keeps camp")
	_expect(GameManager.gold == purse+reward and int(data.gold)==GameManager.gold,label+"gold paid once before saving")

func _returning_patrol(id: String) -> void:
	var patrol: Array = [foe.territory,foe.max_hp,foe.attack_damage,foe.motion_sheet,foe.action_sheet]
	world.respawn_delay = 0.50
	foe.take_damage(foe.hp,rider.global_position)
	await _frames(62)
	var fresh = world.get_node_or_null(id)
	_expect(is_instance_valid(fresh) and not is_instance_valid(foe),label+"new patrol returns")
	if fresh:
		_expect([fresh.territory,fresh.max_hp,fresh.attack_damage,fresh.motion_sheet,fresh.action_sheet]==patrol,
			label+"local tuning survives, scaling only applied once")
		_expect(not world._is_enemy_overlapping_terrain(fresh,fresh.body),label+"returns clear of the slope")

enum BlinkCase { CLEAR, INTERRUPT, RIDER, PATROL }

func _veil(attempt: BlinkCase) -> void:
	await _open("StepOracle",["SnowyPeak",Vector2(1910,673)])
	await _wait("VEIL",275)
	if _beat() == "VEIL":
		var start: Vector2 = foe.global_position
		var mark: Vector2 = foe.gate
		var hp := GameManager.player_hp
		_expect(mark.is_finite() and absf(mark.x-rider.global_position.x)>=102,label+"safe blink destination")
		await _frames(10)
		_expect(start.distance_to(foe.global_position)<2 and foe.gate==mark,label+"fixed preview before moving")
		_expect(foe.sprite.texture == foe.action_sheet, label + "mantle gathers before the blink")
		if attempt == BlinkCase.INTERRUPT:
			foe.take_damage(1,rider.global_position)
			await _frames(32)
			_expect(_beat()=="EXHAUSTED" and not foe.gate.is_finite(),label+"hit cancels veil")
			_expect(start.distance_to(foe.global_position)<2,label+"no delayed blink")
		else:
			if attempt == BlinkCase.RIDER:
				rider.travel_rescue_passage(mark)
				rider._invincible_timer = 0
			elif attempt == BlinkCase.PATROL:
				var block := StaticBody2D.new()
				var col := CollisionShape2D.new()
				col.shape = RectangleShape2D.new()
				block.collision_layer = 4
				block.add_child(col)
				world.add_child(block)
				block.global_position = mark
			await _wait("APPEAR")
			var expected := mark if attempt == BlinkCase.CLEAR else start
			_expect(expected.distance_to(foe.global_position)<2,label+"honor the mark or stay put")
			_expect(not world._is_enemy_overlapping_terrain(foe,foe.body),label+"no blink into walls")
			await _frames(20)
		_expect(hp == GameManager.player_hp,label+"no contact during teleport")
		_expect(foe.sprite.modulate.a >= 0.98 and not foe.gate.is_finite(), label + "fully visible after resolving")
	await _close()

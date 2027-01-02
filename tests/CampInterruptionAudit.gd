extends "res://tests/SkiTraversalAudit.gd"

const CEDARS := "res://scenes/maps/ForestPost.tscn"
const ROPE := "camp_return_rope"
const WARMTH := "nightwatch_warmth"
enum Duel { DEFEAT, VICTORY, EXIT }

var _closing := false


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or SaveSystem.has_save() or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	_expect(SaveSystem.begin_journey(1, CEDARS, false), "protect a neighboring journey")
	var first := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
	await _rope()
	await _late_pickup()
	for result: Duel in [Duel.DEFEAT, Duel.VICTORY, Duel.EXIT]:
		await _late_shot(4, false, result)
		await _late_shot(5, true, result)
	_expect(first == FileAccess.get_sha256(SaveSystem.slot_path(1)), "no writes in another slot")
	for failure in failures:
		push_error(failure)
	if not failures.is_empty():
		get_tree().quit(1)
		return

	# The desktop close handler keeps the mixer alive for a short tail.
	# Closing late in a fade must not use that time to load another map.
	var tree := get_tree()
	var leaving := Node.new()
	tree.root.add_child(leaving)
	tree.current_scene = leaving
	tree.scene_changed.connect(_changed_while_closing)
	SceneManager.go_to(CEDARS)
	await tree.create_timer(SceneManager.FADE_DURATION * 0.8).timeout
	_closing = true
	tree.root.close_requested.emit()


func _changed_while_closing() -> void:
	push_error("The next map started during desktop shutdown")
	get_tree().quit(1)


func _exit_tree() -> void:
	if _closing and SoundManager._score_shutdown and failures.is_empty():
		print("CAMP_INTERRUPTION_AUDIT_OK")


func _rope() -> void:
	_expect(SaveSystem.begin_journey(2, CEDARS, false), "start on the postal road")
	var hill = load(CEDARS).instantiate()
	get_tree().root.add_child(hill)
	get_tree().current_scene = hill
	await _frames(28)
	var player: CharacterBody2D = hill.get_node("Player")
	var room := GameManager.current_room_id
	var key := CEDARS + "::" + room
	SnowOathManager.unlock_oath(ROPE, false)
	SnowOathManager.set_loadout([ROPE])
	GameManager.gold = 43
	hill.make_camp(player.global_position)
	_expect(SaveSystem.save(), "write the rope camp")
	var before := SaveSystem.read_slot(2)
	GameManager.add_gold(111)
	GameManager.set_story_flag("later_work")
	player.travel_rescue_passage(Vector2(1710, hill.pit_death_y + 8))
	await _frames(4)
	_expect(SnowOathManager.room_rescue_used.get(key, false) and GameManager.player_hp == 35,
			"catch the first fall")
	var after := SaveSystem.read_slot(2)
	_expect(after.snow_oaths.room_rescue_used.get(key, false), "the rescue survives a quit before landing")
	_expect(after.gold == before.gold and after.player_hp == before.player_hp
			and after.respawn_x == before.respawn_x and not after.story_flags.has("later_work"),
			"a rescue is not a full save")
	get_tree().current_scene = self
	hill.free()
	SaveSystem.apply_progress(after, true)
	hill = load(CEDARS).instantiate()
	get_tree().root.add_child(hill)
	get_tree().current_scene = hill
	await _frames(28)
	player = hill.get_node("Player")
	_expect(GameManager.current_room_id == room and SnowOathManager.room_entry_positions.has(key),
			"the game registered a fresh entry at the same camp")
	_expect(not SnowOathManager.try_consume_fall_rescue(CEDARS, room).success, "no free second rope on Continue")
	var fire := preload("res://scenes/systems/SavePoint.tscn").instantiate()
	fire.position = hill.to_local(player.global_position)
	hill.add_child(fire)
	await _frames(8)
	_expect(fire.rest_and_save() and SaveSystem.read_slot(2).snow_oaths.room_rescue_used.is_empty(),
			"rest at a fire to replenish the rope")
	# The next fall can occur while a previous checkpoint is still queued.
	var pending := SaveSystem.SAVE_PATH + ".pending"
	_expect(DirAccess.make_dir_absolute(pending) == OK, "interrupt writes")
	GameManager.gold = 68
	_expect(not SaveSystem.save(), "queue a newer camp")
	GameManager.add_gold(90)
	GameManager.set_story_flag("loose_cargo")
	var lantern := preload("res://scripts/patrol/LanternFlight.gd").LAKE
	GameManager.set_story_flag(lantern)
	SaveSystem.save_trail_mark(lantern)
	var print := StoryLogManager.ridge_album
	print.portrait = print.pose(player, false)
	GameManager.set_story_flag(print.CHIMES[0])
	SaveSystem.save_ridge_album()
	_expect(SaveSystem.read_slot(2).gold == after.gold, "failed switches leave the last fire on disk")
	player.travel_rescue_passage(Vector2(1710, hill.pit_death_y + 8))
	await _frames(4)
	_expect(SnowOathManager.room_rescue_used.get(key, false), "the renewed rope caught another fall")
	_expect(DirAccess.remove_absolute(pending) == OK, "allow the retry")
	await _frames(208)
	var retried := SaveSystem.read_slot(2)
	_expect(retried.snow_oaths.room_rescue_used.get(key, false) and retried.gold == 68,
			"commit the charge with the newest queued camp, not the loose gold")
	_expect(retried.story_flags.get(lantern, false) and retried.story_flags.get(print.CHIMES[0], false)
			and not retried.story_flags.has("loose_cargo"), "only the two pending trail marks travelled with the rope")
	_expect(retried.story_log.get("ridge_portrait", {}).get("frame", -1) == print.portrait.frame,
			"the latest picture in the pending snapshot survives the rescue")
	get_tree().current_scene = self
	hill.free()
	await _frames(3)


func _late_shot(slot: int, reflected: bool, result: Duel) -> void:
	const CAVE := SaveSystem.ICE_CAVE_SCENE
	_expect(SaveSystem.begin_journey(slot, CAVE, FileAccess.file_exists(SaveSystem.slot_path(slot))), "start a fresh duel")
	for key in ["boss1_defeated", "boss2_defeated", "boss3_intro_seen"]:
		GameManager.set_story_flag(key)
	SkillManager.unlock(SkillManager.Skill.ICE_BLADE)
	var hill = load(CAVE).instantiate()
	get_tree().root.add_child(hill)
	get_tree().current_scene = hill
	await _frames(12)
	var rider: CharacterBody2D = hill.get_node("Player")
	var boss = hill.get_node("AvalancheGiantBoss")
	rider.travel_rescue_passage(boss.global_position + Vector2(-192, 0))
	Input.action_press("brake")
	await _frames(23)
	rider.face_passage_exit(false)
	boss.hp = 1
	_expect(SaveSystem.save(), "camp before the last hit")
	var before := GameManager.gold
	if reflected:
		var ball = preload("res://scenes/enemies/IceBall.tscn").instantiate()
		hill.add_child(ball)
		ball.global_position = rider.global_position
		ball.init(Vector2.LEFT)
		ball.send_back(10)
	else:
		rider._fire_ice_blade()
	await _frames(9 if result == Duel.EXIT else 3)
	_expect(boss.hp == 1, "projectile in flight")
	if result == Duel.EXIT:
		Input.action_release("brake")
		await _leave_duel(slot)
		return
	var fatal := result == Duel.DEFEAT
	if fatal:
		rider.take_damage(9999, Vector2.UP, "duel")
	await _frames(32)
	Input.action_release("brake")
	var gate := "boss3_defeated"
	var shot := "return" if reflected else "ice blade"
	_expect(GameManager.death_retry_pending == fatal and (GameManager.player_hp == 0) == fatal,
			shot + " cannot revive a fallen rider")
	_expect(GameManager.has_story_flag(gate) == (not fatal) and
			SaveSystem.read_slot(slot).story_flags.get(gate, false) == (not fatal),
			shot + " must leave the gate and the checkpoint in agreement")
	_expect(GameManager.gold == before if fatal else GameManager.gold > before,
			shot + " only rewards a living rider")
	get_tree().current_scene = self
	hill.free()
	GameManager.clear_death_retry_state()
	await _frames(5)


func _leave_duel(slot: int) -> void:
	var pause := get_tree().get_first_node_in_group("pause_menu")
	pause.open_menu()
	await _frames(3)
	_expect(get_tree().paused, "pause while the shot is airborne")
	pause.get_node("VBox/MenuBtn").pressed.emit()
	var locked := SaveSystem.read_slot(slot)
	_expect(not locked.story_flags.get("boss3_defeated", false) and get_tree().paused,
			"keep the duel paused until the scene has faded out")
	await SceneManager.scene_transition_finished
	await _frames(8)
	var menu := get_tree().current_scene
	_expect(menu.scene_file_path == "res://scenes/ui/MainMenu.tscn" and not get_tree().paused,
			"the menu accepts input after leaving the duel")
	_expect(locked == SaveSystem.read_slot(slot), "a shot cannot overwrite a confirmed exit")
	get_tree().current_scene = self
	menu.free()
	await _frames(5)


# The skill area and a fatal contact can report in the same physics step.
# Move to the real box, take the hit before the overlap callback, and let
# the physics server report the collectible during the death animation.
func _late_pickup() -> void:
	const PASS := SaveSystem.BLIZZARD_HIGHLANDS_SCENE
	_expect(SaveSystem.begin_journey(3, PASS, false), "start the wind trial")
	GameManager.set_story_flag("boss1_defeated")
	var hill = load(PASS).instantiate()
	get_tree().root.add_child(hill)
	get_tree().current_scene = hill
	await _frames(35)
	var player: CharacterBody2D = hill.get_node("Player")
	var token := hill.get_node("IceBladeSkillBox") as Area2D
	var hits := []
	token.body_entered.connect(func(actor): hits.append(actor))
	SnowOathManager.unlock_oath(WARMTH, false)
	SnowOathManager.set_loadout([WARMTH])
	GameManager.gold = 51
	_expect(SaveSystem.save(), "write a living checkpoint")
	var camp := SaveSystem.read_slot(3)
	GameManager.add_gold(201)
	player.travel_rescue_passage(token.global_position)
	player.take_damage(9999, Vector2.UP, "late contact")
	await _frames(6)
	_expect(GameManager.death_retry_pending and hits.has(player), "a fatal hit inside the pickup")
	_expect(not GameManager.has_ice_blade, "a fallen skier cannot pocket the skill")
	var saved := SaveSystem.read_slot(3)
	_expect(saved.player_hp == camp.player_hp and saved.gold == camp.gold and saved.skills == camp.skills,
			"the overlap leaves the checkpoint intact")
	_expect(not SnowOathManager.claim_room_clear_heal(PASS, "wind_trial") and GameManager.player_hp == 0,
			"a delayed clear cannot heal or consume the reward during death")
	_expect(not SaveSystem.save() and SaveSystem.read_slot(3) == saved, "a late callback cannot bank a death")
	# Let the real retry replace the map. On a second fall a little above
	# the box, reviving the old body during the fade would land it inside.
	await SceneManager.scene_transition_finished
	await _frames(8)
	hill = get_tree().current_scene
	player = hill.get_node("Player")
	token = hill.get_node("IceBladeSkillBox")
	var pickup := token.global_position
	var above := pickup + Vector2.UP * 94
	player.travel_rescue_passage(above)
	player.take_damage(9999, Vector2.UP, "fall above pickup")
	_expect(GameManager.death_retry_pending, "second fall starts a retry")
	await SceneManager.scene_transition_started
	await _frames(5)
	_expect(player._is_dead and GameManager.death_retry_pending and player.global_position.is_equal_approx(above),
			"only the arriving rider can move or save")
	await SceneManager.scene_transition_finished
	await _frames(8)
	hill = get_tree().current_scene
	player = hill.get_node("Player")
	saved = SaveSystem.read_slot(3)
	_expect(not GameManager.death_retry_pending and not player._is_dead and player.hp == player.max_hp,
			"the new rider is alive at the fire")
	_expect(hill.has_node("IceBladeSkillBox") and not GameManager.has_ice_blade
			and saved.skills == camp.skills and saved.gold == camp.gold,
			"no pickup or checkpoint write during the outgoing fade")
	player.travel_rescue_passage(pickup)
	await _frames(8)
	_expect(GameManager.has_ice_blade and SaveSystem.read_slot(3).skills != camp.skills,
			"a living skier can still recover the skill on retry")
	get_tree().current_scene = self
	hill.free()
	await _frames(5)

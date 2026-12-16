extends "res://tests/SkiTraversalAudit.gd"

const Fate := preload("res://scripts/systems/SummitFate.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Mentor := preload("res://scripts/systems/HomewardMentor.gd")
const Echo := preload("res://scripts/enemies/WhiteNightEcho.gd")
const Peak := preload("res://scenes/maps/SnowyPeak.tscn")
const WEST := Fate.Relay.WEST
const NORTH := Fate.Relay.NORTH
const KING := "final_boss_defeated"
const PORTRAIT := "snow_king_last_gate_identity"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	GameManager.story_flags = {}
	StoryLogManager.reset()
	_gates()
	await _rematch()
	await _return_after_loss()
	if failures.is_empty():
		print("WHITE_NIGHT_AUDIT_OK")
	else:
		for failure in failures:
			push_error("WHITE_NIGHT: " + failure)
	get_tree().quit(int(not failures.is_empty()))


func _gates() -> void:
	for id in ["boss1_defeated","boss2_defeated","boss3_defeated",KING]:
		GameManager.set_story_flag(id)
	_expect(Fate.qualified() == Fate.Tier.DAWN, "four locks suffice for the public ending")
	Fate.crown_broken()
	_expect(Fate.ending() == Fate.Tier.NONE,"a duel is not a descent")
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.DAWN, "pre-upgrade saves still come home")
	for i in 5:
		for id in Fate.Book.VOLUMES[i].stitch:
			StoryLogManager.record_entry(id,id,id,"", "记录", false)
	for id in Fate.Stations.FLAGS:
		GameManager.set_story_flag(id)
	GameManager.set_story_flag(WEST)
	_expect(Fate.qualified() == Fate.Tier.DAWN, "a single saddle is silent")
	GameManager.set_story_flag(NORTH)
	_expect(Fate.qualified() == Fate.Tier.LAMPS and not Fate.Book.ready(5),
		"only the first five volumes are required before coming home")
	for flag in Fate.Stations.FLAGS:
		GameManager.set_story_flag(flag,false)
		_expect(Fate.qualified() == Fate.Tier.DAWN,"missing lamp " + flag)
		GameManager.set_story_flag(flag)
	GameManager.set_story_flag(KING,false)
	_expect(Fate.qualified() == Fate.Tier.DAWN, "seeing the crown is not breaking it")
	GameManager.set_story_flag(KING)
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.DAWN, "collecting and revisiting the exit never earns a duel")
	for id in ["plate_post","plate_ice","plate_wind","plate_forge","plate_lune"]:
		_expect(Fate.qualified() == Fate.Tier.LAMPS,"missing plate "+id)
		StoryLogManager.record_entry(id,id,id,"", "记录", false)
	for flag in Fate.RECORDS:
		GameManager.set_story_flag(flag)
	for flag in Fate.RECORDS:
		GameManager.set_story_flag(flag,false)
		_expect(Fate.qualified() == Fate.Tier.LAMPS,"missing keepsake " + flag)
		GameManager.set_story_flag(flag)
	_expect(Fate.qualified() == Fate.Tier.AURORA, "all three memorial lines and five prints")
	GameManager.set_story_flag(Fate.HOME,false)
	Fate.crown_broken()
	Fate.arrive()
	_expect(Fate.needs_duel() and Fate.ending() == Fate.Tier.NONE, "no first-run shortcut out of the rift")
	GameManager.set_story_flag(Fate.RIFT,false)
	GameManager.set_story_flag(Fate.HOME)
	GameManager.set_story_flag(Fate.RECORDS[-1],false)


func _rematch() -> void:
	var peak = Peak.instantiate()
	peak.area_title = ""
	get_tree().root.add_child(peak)
	get_tree().current_scene = peak
	var p = peak._player
	var door = peak.get_node("CourtReturn")
	var signpost = peak.get_node("BrokenCrown")
	p.travel_rescue_passage(signpost.position + Vector2.UP*13)
	await _frames(85)
	var purse := GameManager.gold
	var experience := GameManager.player_exp
	var leaf := StoryLogManager.get_entry(PORTRAIT)
	_expect(InteractionFocus.focused == signpost and not peak.can_retry_court(), "returning to the crown is optional")
	for high in [false,true]:
		if high:
			GameManager.set_story_flag(Fate.RECORDS[-1])
		_press_interact()
		await _frames(85)
		var king = peak.get_node_or_null("SnowKingBoss")
		_expect(king != null and not signpost.visible and door.rider == null and peak.can_retry_court(),
				"the rematch seals only the chamber")
		if not king: return
		_expect(GameManager.has_story_flag(KING) and SoundManager._score_key == "King","permanent lock and temporary cue")
		king.take_damage(9999)
		await _frames(113)
		var actor = peak.get_node_or_null("HomewardMentor")
		_expect(actor != null and actor.position.y == Hall.THRESHOLD.y and actor.pose == (
				Mentor.Pose.BRACE if high else Mentor.Pose.GOGGLES), "the mentor stands or braces on the actual floor")
		_expect(not peak.has_node("MentorOnSkis"),"no companion before the echo falls")
		await _frames(77)
		_expect(GameManager.gold == purse and experience == GameManager.player_exp, "no repeated loot or experience")
		_expect(StoryLogManager.get_entry(PORTRAIT) == leaf,"the first encounter is not rewritten")
		if not high:
			_expect(door.rider == p and signpost.visible and not peak.can_retry_court(),"the pass reopens")
			_expect(Fate.ending() == Fate.Tier.DAWN, "winning a rematch does not skip the ride")
			Fate.arrive()
			_expect(Fate.ending() == Fate.Tier.LAMPS, "the lantern run banks its own ending")
		else:
			_expect(GameManager.has_story_flag(Fate.RIFT) and not Fate.needs_duel() and door.rider == null,
					"a veteran keeps the pass but cannot leave a live duel")
	await _frames(335)
	var boss = peak.get_node_or_null("WhiteNightEcho")
	_expect(boss != null and boss.phase == 1 and p.hp == p.max_hp and p.edge_speed == p.max_ski_speed,
			"the mentor protects one full opening")
	if not boss: return
	var guide = peak.get_node_or_null("HomewardMentor")
	_expect(guide != null and guide.facing < 0 and guide.position.distance_to(door.position) < 90.0,
			"the mentor braces against the return door, not the far wall")
	_expect(boss._weather.global_position.is_equal_approx(Vector2(Hall.BOUNDS.position.x,Hall.THRESHOLD.y)),
			"wind and ice share the chamber floor")
	for phase in [2,3]:
		boss.take_damage(99999)
		var fence: int = boss.hp
		boss.take_damage(99999)
		_expect(boss.phase == phase and boss.hp == fence and boss.hp > 0 and not boss.has_solid_body(),
				"an overkill blow cannot skip phase %d" % phase)
		await _frames(170 if phase == 2 else 118)
		_expect(boss.has_solid_body(), "the next set can be answered")
	boss._coil(Echo.Move.LAST_EDGE)
	for n in 3:
		_expect(boss.register_player_melee_hit(0.0) == (n == 2), "a three-cut answer")
	_expect(boss.counter_open and boss.duration >= 2.0,"the strongest move leaves the longest counter")
	boss._coil(Echo.Move.LAST_EDGE)
	_expect(boss.register_player_melee_hit(1.0), "a full charged edge interrupts immediately")
	boss._coil(Echo.Move.LAST_EDGE)
	_expect(boss.take_posture_damage(10, p.position), "a posture nail interrupts the finisher")
	boss._coil(Echo.Move.LAST_EDGE)
	boss.returned_frost()
	_expect(boss.state == Echo.State.BREAK, "a returned blade breaks the cast")
	boss.take_damage(99999)
	await _frames(15)
	_expect(door.rider == p and not peak.can_retry_court() and GameManager.has_story_flag(Fate.CLEAR)
			and not GameManager.has_story_flag(Fate.RIFT), "the shadow leaves no lock")
	_expect(Fate.ending() == Fate.Tier.LAMPS and not StoryLogManager.is_read("home_negatives"), "no automatic photograph")
	await _frames(196)
	_expect(is_instance_valid(guide) and guide.pose == Mentor.Pose.PENCIL and absf(guide.position.x-p.position.x) < 82,
			"the pencil changes hands before the mentor leaves")
	_expect(peak.has_node("MentorOnSkis") and not peak.get_node("MentorOnSkis").visible,
			"no duplicate skier inside the court")
	await _frames(170)
	_expect(not is_instance_valid(guide),"the handover finishes without confirmation")
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.AURORA and GameManager.has_story_flag(Fate.LIGHTS) and not GameManager.has_story_flag(Fate.PRINT),
			"three endings; the shutter is separate")
	GameManager.set_story_flag(NORTH,false)
	Fate.crown_broken()
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.AURORA, "never demote an earned ending")
	get_tree().current_scene = self
	peak.queue_free()
	await _frames(3)


func _return_after_loss() -> void:
	# Persist only the king. Re-enter through the same doorway as a returning player.
	GameManager.set_story_flag(Fate.HOME,false)
	GameManager.set_story_flag(Fate.NIGHT,false)
	GameManager.set_story_flag(Fate.CLEAR,false)
	GameManager.set_story_flag(Fate.RIFT)
	GameManager.respawn_position = Vector2(311,707)
	GameManager.respawn_scene = "res://scenes/maps/TestMap.tscn"
	GameManager.heal(GameManager.player_max_hp)
	SaveSystem.save()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot),true)
	var peak = Peak.instantiate()
	peak.area_title = ""
	get_tree().root.add_child(peak)
	get_tree().current_scene = peak
	var purse := GameManager.gold
	peak._player.travel_rescue_passage(peak.get_node("CourtMouth").position+Vector2.UP*29)
	await _frames(55)
	for visit in 2:
		_expect(InteractionFocus.focused == peak.get_node("CourtMouth"),"retry within reach of the real entrance")
		_press_interact()
		await _frames(134)
		var echo = peak.get_node_or_null("WhiteNightEcho")
		_expect(echo != null and not peak.has_node("SnowKingBoss") and peak.can_retry_court(),"retry the rift, not both keepers")
		if not echo: break
		_expect(echo.hp == Echo.MAX_HP and echo.phase == 1 and peak._player.hp == peak._player.max_hp,
			"one fair restart on both sides of the duel")
		_expect(peak.get_node("CourtReturn").rider == null and peak._exit_portal_collision.disabled,
			"the sanctuary and the descent stay sealed during the first white night")
		if visit > 0: break
		var rider = peak._player
		var lost := false
		for frame in 4200:
			if rider._is_dead:
				lost = true
				break
			await _frames(1)
		_expect(lost,"a motionless rider cannot outlast white night")
		if not lost: break
		for frame in 500:
			await _frames(1)
			if not is_instance_valid(rider) and get_tree().current_scene and not SceneManager.is_transitioning():
				break
		await _frames(45)
		peak = get_tree().current_scene
		if peak == null or peak.scene_file_path != Peak.resource_path:
			_expect(false,"return to the pass instead of the distant camp")
			return
		_expect(GameManager.respawn_position == Vector2(311,707) and GameManager.respawn_scene.ends_with("TestMap.tscn"),
			"the temporary door never replaces the actual camp")
		_expect(GameManager.gold == purse and GameManager.has_story_flag(KING) and Fate.needs_duel(),
			"a loss cannot erase the first win, pay twice or open the pass")
	get_tree().current_scene = self
	peak.queue_free()
	await _frames(6)

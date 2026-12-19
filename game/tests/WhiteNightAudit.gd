extends "res://tests/SkiTraversalAudit.gd"

const Fate := preload("res://scripts/systems/SummitFate.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Mentor := preload("res://scripts/systems/HomewardMentor.gd")
const Echo := preload("res://scripts/enemies/WhiteNightEcho.gd")
const T := Echo.Tempest
const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Lanes := preload("res://scripts/systems/EnemyCombatRules.gd")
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
	_check_drift()
	_check_crossfire()
	await _rematch()
	await _return_after_loss(false)
	await _return_after_loss(true)
	if failures.is_empty():
		print("WHITE_NIGHT_AUDIT_OK")
	else:
		for failure in failures:
			push_error("WHITE_NIGHT: " + failure)
	get_tree().quit(int(not failures.is_empty()))


func _check_crossfire() -> void:
	var rider := CharacterBody2D.new()
	var storm := T.new()
	add_child(rider)
	rider.add_child(storm)
	rider.position = Vector2(T.CENTER,T.BED-24)
	storm.form(rider,rider.position)
	storm.anchor = Vector2(T.CENTER-435,-302)
	storm._wave = true
	storm._round = 1
	storm._hazard()
	_expect(not storm._backwash, "the first wave teaches a single jump")
	storm._late = true
	storm._crossing = true
	storm._hazard()
	var origin := storm._backwash_origin
	_expect(storm._backwash and storm._backwash_dir == -storm._wind_dir
		and storm._backwash_at - T.SHEAR_TIME >= 0.74, "reverse surge allows a second jump")
	for side in [-1.0,1.0]:
		_expect(storm._return_side(T.CENTER+side*710,side,360) == side,
			"do not pin the rider at the outer wall")
	storm._high = true
	storm._volley()
	storm._prime_crest()
	var crest := storm._crest
	rider.position.x += 100
	storm._shoot()
	_expect(origin == storm._backwash_origin and crest.y < 0 and storm._breakers[0].x == crest.x
		and storm._breakers[0].y < 0, "the low crest launches at its tell, not at the moving rider")
	storm.shell = 1
	_expect(storm.return_edge(true) and storm._breakers.is_empty() and storm._fall_age >= T.FALL_END,
		"no crossfire during a broken shell")
	storm.free()
	rider.free()


func _check_drift() -> void:
	var rider := CharacterBody2D.new()
	var storm := T.new()
	add_child(rider)
	add_child(storm)
	var launches := []
	storm.cast.connect(func(at, direction, _speed, _damage):
		launches.append((rider.position.x - at.x) * direction.x)
	)
	for high in [false, true]:
		rider.position.x = T.CENTER + (680 if high else -680)
		storm.form(rider, rider.position)
		storm._high = high
		storm.anchor = Vector2(rider.position.x + 21, -T.HIGH_EDGE if high else -T.AIM_HEIGHT)
		storm._volley()
		storm._shoot()
		_expect(storm.mode == T.Mode.DRIFT and launches.is_empty(), "no point-blank spawn")
		for tick in 40:
			if high:
				rider.position.x -= 850.0/60.0
			storm.advance(1.0/60.0, false, false)
		_expect(launches.size() == 1 and storm._thrown == 1 and storm._high == high
				and launches[0] > 222.0-58.0,
				"drift keeps the stroke and releases it towards the rider from a safe distance")
		launches.clear()
	storm.free()
	rider.free()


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
	_expect("鞍口" in Fate.trail_word(), "one clue for the unpaired relay")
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
	GameManager.set_story_flag(Fate.LAMP_DUEL,false) # Pre-invitation saves only carried RIFT.
	Fate.arrive()
	_expect(GameManager.has_story_flag(Fate.RIFT) and Fate.ending() == Fate.Tier.LAMPS,
		"a full first ascent can descend without earning the aurora")
	GameManager.set_story_flag(Fate.RIFT,false)
	GameManager.set_story_flag(Fate.LIGHTS,false)
	GameManager.set_story_flag(Fate.LAMP_DUEL,false)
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
		_expect(actor != null and actor.position.y == Hall.THRESHOLD.y and actor.pose == Mentor.Pose.GOGGLES, "the mentor stands or braces on the actual floor")
		_expect(peak.has_node("MentorOnSkis") and not peak.get_node("MentorOnSkis").visible
				and GameManager.has_story_flag("mentor_unmasked"), "the companion waits outside, even on a plain descent")
		await _frames(77)
		_expect(is_instance_valid(actor) and actor.pose == Mentor.Pose.SMILE and actor.modulate.a > 0.99,
				"the mentor stays until the rider chooses the rift or the pass")
		_expect(GameManager.gold == purse and experience == GameManager.player_exp, "no repeated loot or experience")
		_expect(StoryLogManager.get_entry(PORTRAIT) == leaf,"the first encounter is not rewritten")
		if not high:
			_expect(door.rider == p and signpost.visible and not peak.can_retry_court(),"the pass reopens")
			_expect(Fate.ending() == Fate.Tier.DAWN, "winning a rematch does not skip the ride")
			_expect("山口" in Fate.trail_word(), "the guide remembers an unfinished descent")
			Fate.arrive()
			_expect(Fate.ending() == Fate.Tier.LAMPS, "the lantern run banks its own ending")
		else:
			_expect(GameManager.has_story_flag(Fate.RIFT) and door.rider == p and signpost.visible
					and not peak._exit_portal_collision.disabled, "the open rift is optional")
			_press_interact()
			await _frames(45)
			_expect(door.rider == null and peak._exit_portal_collision.disabled, "only a live duel seals the pass")
	await _wait_for_opening(peak)
	var boss = peak.get_node_or_null("WhiteNightEcho")
	_expect(boss != null and boss.phase == 1 and p.hp == p.max_hp and p.edge_speed == p.max_ski_speed,
			"the mentor protects one full opening")
	if not boss: return
	var guide = peak.get_node_or_null("HomewardMentor")
	_expect(guide != null and guide.facing < 0 and guide.position.distance_to(door.position) < 90.0,
			"the mentor braces against the return door, not the far wall")
	_expect(boss._weather.global_position.is_equal_approx(Vector2(Hall.BOUNDS.position.x,Hall.THRESHOLD.y)),
			"wind and ice share the chamber floor")
	await _threshold(boss,2,true)
	_locks(boss)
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
	await _threshold(boss,3,true)
	_expect(boss._weather._waves.is_empty(), "old fractures cannot reach the next phase")
	if not await _shield(boss):
		get_tree().current_scene = self
		peak.queue_free()
		await _frames(3)
		return
	var sky: T = boss.tempest
	var mentor_start: float = guide.position.x
	var chase: Camera2D = p.get_node("Camera2D")
	var wide := chase.zoom
	var bookmark := StoryLogManager.bookmark
	_expect(Fate.Book.CROWN_DAWN not in Fate.Book.letter_text(leaf), "no dawn on the unbroken rift")
	boss.take_damage(99999)
	await _frames(15)
	_expect(door.rider == p and not peak.can_retry_court() and GameManager.has_story_flag(Fate.CLEAR)
			and not GameManager.has_story_flag(Fate.RIFT), "the shadow leaves no lock")
	_expect(sky.mode == T.Mode.THAW and sky.shell == 0 and not boss.has_solid_body()
			and not boss.take_damage(1) and boss._echoes.is_empty() and sky._breakers.is_empty(),
			"the last blow retires every attack before the aurora")
	_expect(SoundManager._score_key == SoundManager.CODA and SoundManager._music.stream == SoundManager.DAYBREAK
			and not SoundManager.DAYBREAK.loop and absf(SoundManager.DAYBREAK.get_length()-4.5)<0.025
			and SoundManager._turn_trim_db < 0.0, "a single phrase answers the final blow")
	var held := sky.time
	get_tree().paused = true
	await _frames(25)
	get_tree().paused = false
	_expect(sky.time == held and SoundManager._score_key == SoundManager.CODA,
			"pausing does not skip the first light")
	_expect(Fate.ending() == Fate.Tier.LAMPS and not StoryLogManager.is_read("home_negatives"), "no automatic photograph")
	var after := Fate.Book.letter_text(leaf)
	_expect(after.count(Fate.Book.CROWN_DAWN) == 1 and after == Fate.Book.letter_text(leaf)
			and StoryLogManager.get_entry(PORTRAIT) == leaf and StoryLogManager.bookmark == bookmark,
			"an old portrait gains a single margin without altering ink or bookmark")
	await _frames(160)
	Input.action_press("move_right")
	await _frames(3)
	Input.action_release("move_right")
	await _frames(33)
	_expect(not is_instance_valid(sky) and SoundManager._score_key == SoundManager.CODA,
			"the score outlives the thaw through the pencil handover")
	_expect(is_instance_valid(guide) and guide.pose == Mentor.Pose.PENCIL
			and guide._wear_skis == (absf(guide.position.x-mentor_start) > 72.0)
			and absf(guide.position.x-p.position.x) < 82
			and p._facing == -guide.facing,
			"the pencil changes hands before the mentor leaves")
	_expect(p._borrowed_scarf, "accepting the pencil secures the scarf before push-off")
	_expect(not signpost.visible and chase.is_current() and chase.zoom.x > wide.x,
			"linger with the mentor without a rematch prompt or camera takeover")
	_expect(peak.has_node("MentorOnSkis") and not peak.get_node("MentorOnSkis").visible,
			"no duplicate skier inside the court")
	await _frames(22)
	_expect(p._wrap != null and p._borrowed_scarf and not GameManager.has_story_flag(Fate.PRINT)
			and not GameManager.has_story_flag(Fate.SCARF), "the descent scarf is not a wardrobe unlock")
	var boots: Vector2 = guide.position
	var leave := "move_right" if p.position.x < T.CENTER else "move_left"
	Input.action_press(leave)
	await _frames(40)
	Input.action_release(leave)
	_expect(guide.pose == Mentor.Pose.SMILE and guide.position == boots,
			"a departing skier is not chased by the outstretched hand")
	_expect(chase.zoom == wide and is_zero_approx(p._nod_remaining),
			"input takes priority over the nod and eases out of the closer view")
	await _frames(108)
	_expect(SoundManager._score_key == "SnowyPeak", "resume the summit after the closing phrase")
	_expect(not is_instance_valid(guide) and chase.zoom == wide and door.rider == p,
			"the handover releases the view without confirmation")
	_expect(peak.has_node("HUD/Echo") and not signpost.visible, "no rematch prompt over the farewell")
	await _frames(90)
	_expect(not peak.has_node("HUD/Echo") and signpost.visible, "the broken crown returns after the line")
	_expect(signpost.prompt_label.text == "再战师父", "clearing the rift refreshes the rematch prompt in place")
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.AURORA and GameManager.has_story_flag(Fate.LIGHTS) and not GameManager.has_story_flag(Fate.PRINT),
			"three endings; the shutter is separate")
	p.travel_rescue_passage(signpost.position + Vector2.UP*13)
	await _frames(65)
	_press_interact()
	await _frames(78)
	_expect(peak.has_node("SnowKingBoss") and not peak.has_node("WhiteNightEcho") and door.rider == null,
		"the broken crown still starts with the mentor after the hidden ending")
	_expect(not p._borrowed_scarf and not p._wrap, "the borrowed hem returns for a rematch")
	if peak.has_node("SnowKingBoss"):
		await _leave_at_dawn(peak,door)
	GameManager.set_story_flag(NORTH,false)
	Fate.crown_broken()
	Fate.arrive()
	_expect(Fate.ending() == Fate.Tier.AURORA, "never demote an earned ending")
	get_tree().current_scene = self
	peak.queue_free()
	await _frames(3)


func _wait_for_opening(peak) -> void:
	for frame in 620:
		var boss := peak.get_node_or_null("WhiteNightEcho") as Echo
		if boss and boss.has_solid_body():
			return
		await _frames(1)
	_expect(false, "the first form never came out of its introduction")


func _leave_at_dawn(peak,door) -> void:
	peak.get_node("SnowKingBoss").take_damage(9999)
	await _frames(190)
	_press_interact()
	await _wait_for_opening(peak)
	var boss := peak.get_node_or_null("WhiteNightEcho") as Echo
	if not boss:
		_expect(false, "the rematch reaches the rift again")
		return
	await _threshold(boss,2)
	await _threshold(boss,3)
	if not await _shield(boss):
		return
	boss.take_damage(99999)
	peak._player.travel_rescue_passage(door.position+Vector2.UP*24)
	await _frames(12)
	_expect(door.can_focus() and SoundManager._score_key == SoundManager.CODA,
			"the door accepts the rider during the coda")
	_press_interact()
	await _frames(72)
	_expect(not is_instance_valid(boss) and not peak.has_node("HomewardMentor")
			and not get_tree().has_group("story_echo") and not Hall.BOUNDS.has_point(peak._player.position),
			"no second mentor, toast delay or recital follows through the door")
	_press_interact()
	await _frames(72)
	_expect(Hall.BOUNDS.has_point(peak._player.position) and not peak.has_node("SnowKingBoss")
			and SoundManager._score_key == "SnowyPeak" and peak.get_node("BrokenCrown").visible,
			"immediate re-entry leaves the choice to rematch with the skier")


func _threshold(boss: Echo, next: int, pause := false) -> void:
	var camera := get_viewport().get_camera_2d()
	var zoom := camera.zoom
	var hud := boss.get_parent().get_node("HUD/TrailGauge") as Control
	var snow := boss.get_parent().get_node("HUD/SnowParticles") as GPUParticles2D
	var ink := hud.modulate
	var flakes := snow.modulate
	var health: int = boss.rider.hp
	boss.take_damage(99999)
	var fence := boss.hp
	boss.take_damage(99999)
	_expect(boss.phase == next and boss.hp == Echo.LIMIT[next-1] and boss.hp == fence and not boss.has_solid_body(),
			"overkill cannot skip phase %d" % next)
	var turn := boss.changeover
	var tracks := {}
	for child in turn.get_children():
		if child is AudioStreamPlayer:
			tracks[child.bus] = child.stream
			_expect(not child.stream.loop and absf(child.stream.get_length()-boss.duration) < 0.05,
				"the one-shot fits inside the form change")
	_expect(tracks.get(&"Score") == (Echo.Change.PEAL if next == 2 else Echo.Change.INHALE)
			and tracks.get(&"Trail") == (null if next == 2 else Echo.Change.FAULT),
			"the bell, breath and mountain honour the player's separate sliders")
	var beat := roundi(turn.downbeat()*60)
	var total := roundi(boss.duration*60)
	await _frames(beat-18)
	var lens := get_viewport().get_camera_2d()
	_expect(lens != camera and lens.zoom.x < zoom.x and hud.modulate.a == 0 and
			(next == 2 or (snow.modulate.a == 0 and lens.zoom.x < 0.8)),
			"the whole court comes into view before the impact")
	var x := absf(boss.rider.global_position.x - lens.get_screen_center_position().x)
	_expect((x+48.0)*lens.zoom.x < lens.get_viewport_rect().size.x*0.5,"the rider stays inside the frame")
	_expect(not turn._played and SoundManager._score_key == "WhiteNight" and is_zero_approx(SoundManager._music.gain),
			"the old loop cannot cover the breath before the downbeat")
	_expect(SoundManager._turn_trim_db <= -10.0,"a late landing cannot bury the last bell or the held breath")
	if pause:
		var elapsed := turn.age
		get_tree().paused = true
		await _frames(25)
		get_tree().paused = false
		_expect(turn.age == elapsed and not turn._played, "opening a menu cannot spend the downbeat")
	await _frames(18)
	_expect(boss.time == turn.downbeat() and boss.mountain_awake() == (next == 3),
			"the impact falls on the intended physics tick")
	await _frames(12)
	_expect(turn._played and not turn.take_downbeat() and SoundManager._music.gain > 0.0 and
			SoundManager._score_key == ("WhiteNight" if next == 2 else "WhiteNightRise") and
			is_equal_approx(SoundManager._music.phase,0.46 if next == 2 else 1.0),
			"the correct arrangement lands once while the form is still changing")
	_expect(not boss.take_damage(99999) and boss.hp == fence and not boss.has_solid_body() and boss._echoes.is_empty(),
			"neither the stage impact nor a leftover blade can skip the shield")
	await _frames(total-beat-12)
	_expect(boss.changeover == null,"the last musical beat and the playable form share a tick")
	await _frames(4)
	_expect(boss.has_solid_body() and boss.rider.hp == health and boss._combat_grace_timer > 0,
			"no contact hit before the handback")
	if next == 2:
		var landing := boss.global_position
		var gap := Hall.THRESHOLD.y - landing.y
		_expect(gap >= 0.0 and gap < 1.0 and Lanes.share_lane(boss.rider,boss),
				"the snow under the bell cannot block a sword on the same floor")
		boss.get_parent()._unstuck_active_enemies()
		_expect(boss.global_position == landing and Lanes.share_lane(boss.rider,boss),
				"the map's terrain pass cannot lift the bell or change its targetability")
		await _frames(22)
		_expect(boss.state == Echo.State.COIL and boss._combat_grace_timer > 0 and boss.rider.hp == health,
				"the landing cannot hurt a rider under the opening windup")
	_expect(boss.changeover == null and not is_instance_valid(turn) and is_zero_approx(SoundManager._turn_trim_db)
			and camera.is_current() and camera.zoom == zoom
			and hud.modulate == ink and snow.modulate == flakes,
			"the skier gets the original lens, gauge and snowfall back")


func _locks(boss: Echo) -> void:
	# A blade can always reach an unsealed form. Landing it on the bell
	# once is stronger than pressing through the frost that follows it.
	var phrase := boss._phrase
	boss._phrase = 1
	var earlier := boss._cast_beat(1)
	boss._phrase = 2
	_expect(boss._cast_beat(1) - earlier > 0.25 and boss._cast_beat(2) - boss._cast_beat(1) >= 0.53,
		"a delayed middle blade still leaves time for another guard")
	boss._phrase = phrase
	var start := boss.hp
	_expect(not boss.take_damage(30) and boss.hp < start, "a glancing hit is not a miss")
	var guarded := start - boss.hp
	boss._change(Echo.State.OPEN,0.61)
	boss._pose(0.10)
	var before := boss.hp
	_expect(boss._figure._opening > 0.9 and boss.take_damage(30), "the first cut rings the open bell")
	var answer := before - boss.hp
	before = boss.hp
	boss._pose(0.16)
	_expect(is_zero_approx(boss._figure._opening) and not boss.take_damage(30), "no second reply in one opening")
	var follow := before - boss.hp
	_expect(guarded < follow and follow < 30 and answer > 30, "recovery and guard soften repeated cuts")
	boss._coil(Echo.Move.BLADES)
	boss._release()
	var cast_x: float = boss.rider.position.x
	boss._weather.advance(0.71,boss.rider)
	var hammer = boss._weather._waves.back()
	_expect(hammer.age < 0.0 and is_equal_approx(hammer.x+boss._weather.position.x,cast_x),
		"the suspended mallet is still committed when the first blade leaves")
	boss._weather.fracture(boss.position.x,cast_x)
	boss._change(Echo.State.CAST,2.12)
	_expect(not boss.take_posture_damage(10,boss.rider.position), "a nail cannot skip the two returns")
	boss.returned_frost()
	_expect(boss.state == Echo.State.CAST and not boss.counter_open, "one return leaves the volley alive")
	boss.returned_frost()
	_expect(boss.state == Echo.State.BREAK and boss.counter_open, "a pair interrupts the volley")
	_expect(boss._weather._waves.is_empty(), "the counter window clears the hammer and moving fractures")
	before = boss.hp
	_expect(boss.take_damage(30) and before - boss.hp > answer, "the two-blade parry earns the strongest reply")
	boss._coil(Echo.Move.REAP)
	boss.returned_frost()
	_expect(boss.state == Echo.State.COIL, "a stray return cannot interrupt the claw")
	var ground := boss._weather
	var target := Hall.BOUNDS.get_center().x+212
	ground.fracture(boss.position.x,target)
	ground.advance(0.2,boss.rider)
	_expect(ground._waves.size() == 2 and ground._waves[0].age > 0 and ground._waves[1].age < 0
			and is_equal_approx(ground._waves[1].x + ground.position.x,target),
			"the returning hammer stays over the old track while the first fracture moves")


func _shield(boss: Echo) -> bool:
	var storm := boss.tempest
	var hp := boss.hp
	var rider := boss.rider
	_expect(not boss._figure.visible and storm.shell == 2, "the last stage has no rider silhouette")
	boss.take_damage(99999)
	var hit := Impact.new()
	_expect(hit.land(boss,rider.position,Vector2.RIGHT,99999,1.0) and hit.kind == Impact.Kind.ARMOUR
			and hit.damage == 0 and boss.blade_reply() == RiderImpact.Reply.REBOUND, "a banked cut rebounds on the shell")
	var ice = preload("res://scenes/player/IceBlade.tscn").instantiate()
	boss.get_parent().add_child(ice)
	ice.position = boss.position
	ice.pierce = 2
	ice._land(boss.get_instance_id())
	_expect(ice.is_queued_for_deletion(), "even piercing ice stops at the closed shell")
	_expect(not boss.take_posture_damage(9999,rider.position), "no posture bypass")
	boss.returned_frost()
	_expect(boss.hp == hp and storm.shell == 2 and not boss.counter_open, "no damage or forged return")
	if not await _parry_volley(boss):
		return false
	_expect(boss.blade_reply() == RiderImpact.Reply.DRIVE, "melee drives into the exposed core")
	boss.take_damage(280,rider.position)
	_expect(boss.hp * 2 == hp and not boss.counter_open, "the first crown closes at half health")
	boss.take_damage(99999,rider.position)
	_expect(boss.hp * 2 == hp and not storm.exposed(), "no second hit can skip the three-facet crown")
	_expect(storm._force > 0 and storm._force < 0.62, "a sword cut never replays the full split")
	await _frames(ceili(storm.duration*60) + 4)
	var left := boss.hp
	boss.take_damage(99999)
	_expect(boss.hp == left and storm.shell == 3, "the core refreezes behind three new facets at half health")
	return await _parry_volley(boss)


# Use actual sword and projectile contacts in both directions. The last
# return must never count as the first hit on the exposed core.
func _parry_volley(boss: Echo) -> bool:
	const KEYS := { KEY_J:"attack", KEY_SPACE:"jump", KEY_S:"brake", KEY_D:"move_right", KEY_A:"move_left" }
	var drill := preload("res://tests/WhiteNightDrill.gd").new()
	var storm := boss.tempest
	var hp := boss.hp
	var plates := {}
	var heights := {}
	var lifted := false
	var together := false
	var whiteout := false
	var held := []
	var checked_foreign := false
	var late_edge := false
	for tick in 1100:
		if boss.rider._is_dead or storm.mode == T.Mode.OPEN:
			break
		if late_edge and storm.mode != T.Mode.RETURN:
			_expect(false, "the core left before the last reflected blade could reach it")
			break
		plates[storm.shell] = true
		if storm._fall_age >= T.SHEAR_TIME and storm._fall_age < T.SHEAR_TIME+T.DROP_TIME:
			_expect(storm._teeth.size() == (2 if storm._late else 1) and is_equal_approx(storm._teeth[0], storm._fall_x),
				"the first tooth stays on the marked track and the second only joins late")
			if storm._teeth.size() == 2:
				var offset: float = storm._teeth[1] - storm._teeth[0]
				_expect(is_equal_approx(absf(offset),320) and offset * (Echo.CENTER - storm._fall_x) >= 0,
					"the inner gap always lies on the open side of the rider")
			together = together or storm.mode == T.Mode.VOLLEY
			whiteout = whiteout or storm.mode == T.Mode.AVALANCHE
		if storm.mode == T.Mode.VOLLEY:
			heights[storm.shell] = storm._high
			if not storm._breakers.is_empty() and boss.rider.position.y < Echo.BED-110:
				lifted = true
		if not checked_foreign and storm.mode == T.Mode.VOLLEY:
			var foreign := Echo.Shot.instantiate() as Echo.Edge
			foreign.returned = true
			_expect(not boss.catch_return(foreign), "only the current volley can chip the shell")
			_expect(foreign.get_node("Area2D/CollisionShape2D").shape.radius == 6.0, "ordinary ice keeps its small circle")
			foreign.free()
			checked_foreign = true
		for blade in boss._echoes:
			# Simulate the last blade still crossing the court at the end
			# of the recovery timer. It must finish the actual return trip.
			if not late_edge and storm.shell == 1 and is_instance_valid(blade) and blade.returned:
				_expect(blade.reply == RiderImpact.Reply.RETURN and boss.rider._reply == RiderImpact.Reply.RETURN,
					"the rider returns the mountain's blade with the rising guard")
				_expect(blade.get_node("Area2D/CollisionShape2D").shape.radius == 15.0,
					"the enlarged edge has a matching parry circle")
				storm._enter(T.Mode.RETURN,0.01)
				late_edge = true
			if is_instance_valid(blade) and not blade.returned and not blade.is_queued_for_deletion():
				_expect(not boss.catch_return(blade),"unreflected frost cannot be credited")
		var keys := drill.keys_for(boss)
		for key in held:
			if key not in keys:
				Input.action_release(KEYS[key])
		for key in keys:
			if key not in held:
				Input.action_press(KEYS[key])
		held = keys
		await _frames(1)
	for key in held:
		Input.action_release(KEYS[key])
	_expect(late_edge and checked_foreign and plates.size() == storm.max_shell and storm.shell == 0 \
			and boss.hp == hp and not boss.counter_open,
		"each returned edge removes one facet without touching health")
	_expect(boss._echoes.is_empty(),"a volley cannot follow the rider into an opening")
	_expect(storm._splinter > 0 and is_equal_approx(storm._force,1.0),
			"the returned edge fractures the crown before any core damage")
	_expect(together and storm._fall_age >= T.FALL_END, "cornice overlaps the draw but never the exposed core")
	if storm._late:
		_expect(whiteout, "late avalanche shares the lane with falling ice")
	_expect(lifted and storm._breakers.is_empty(), "jump the low breaker before reflecting the high edge")
	for i in range(1,storm.max_shell):
		_expect(heights.has(i) and heights.has(i+1) and heights[i] != heights[i+1],
				"each broken facet changes the parry height")
	if storm.mode != T.Mode.OPEN:
		return false
	boss.take_damage(99999)
	_expect(boss.hp == hp, "a lingering hit cannot slip through the shattering ice")
	await _frames(ceili(T.SPLIT_TIME*60)+1)
	_expect(storm.exposed() and boss.counter_open, "the opening starts with the visible gold core")
	if storm.max_shell == 3:
		_expect(drill.modes.has(T.Mode.REVERSE), "the last shell crosses the court after its first return")
	return storm.exposed()


func _return_after_loss(veteran: bool) -> void:
	# Cover both a pending first duel and a failed rematch after the aurora.
	GameManager.set_story_flag(Fate.ENTERED,false)
	GameManager.set_story_flag(Fate.HOME,veteran)
	GameManager.set_story_flag(Fate.NIGHT,veteran)
	GameManager.set_story_flag(Fate.CLEAR,veteran)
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
	for visit in range(2 if veteran else 0, 4):
		_expect((Fate.ending() == Fate.Tier.AURORA) == veteran, "a pending challenge preserves the banked ending")
		_expect(InteractionFocus.focused == peak.get_node("CourtMouth"),"retry within reach of the real entrance")
		_press_interact()
		await _frames(137)
		var crown = peak.get_node("BrokenCrown")
		_expect(not peak._get_final_boss_trigger().monitoring and not peak._duel.active
				and peak.get_node("CourtReturn").rider == peak._player and not peak._exit_portal_collision.disabled,
				"walking into the court never forces a retry")
		peak._player.travel_rescue_passage(crown.position + Vector2.UP*13)
		await _frames(56)
		_expect(InteractionFocus.focused == crown and crown.prompt_label.text == ("踏入裂口" if visit == 0 else "重入裂口"),
				"the rift can be chosen at the broken crown")
		_press_interact()
		await _frames(70)
		if visit == 0:
			_expect(not peak.has_node("WhiteNightEcho") and GameManager.has_story_flag(Fate.ENTERED),
				"an unentered rift keeps its first dialogue through a save and reload")
			await _frames(330)
		var echo = peak.get_node_or_null("WhiteNightEcho")
		peak._duel.challenge()
		_expect(echo != null and not peak.has_node("SnowKingBoss") and peak.can_retry_court()
				and peak._duel.shadow == echo, "pending rift resumes once on attempt %d" % visit)
		if not echo: break
		_expect(echo.hp == Echo.MAX_HP and echo.phase == 1 and peak._player.hp == peak._player.max_hp,
			"one fair restart on both sides of the duel")
		_expect(peak.get_node("CourtReturn").rider == null and peak._exit_portal_collision.disabled,
			"the sanctuary and the descent stay sealed during the first white night")
		if visit == 3:
			await _frames(153)
			var camera := get_viewport().get_camera_2d()
			var gauge := peak.get_node("HUD/TrailGauge") as Control
			var tint := gauge.modulate
			echo.take_damage(99999)
			await _frames(45)
			_expect(not camera.is_current(), "a retry owns a fresh cutaway")
			echo.queue_free()
			await _frames(5)
			_expect(camera.is_current() and gauge.modulate == tint and is_zero_approx(SoundManager._turn_trim_db),
					"leaving the fight during a cutaway cannot leave a hidden HUD or an orphan camera")
			break
		# Test the retry route after a loss in each form. The full campaign
		# audit fights each one through with player inputs instead.
		await _frames(153)
		for step in visit:
			await _threshold(echo,step+2)
		_expect(echo.phase == visit+1,"reached the intended form before losing")
		var rider = peak._player
		var lost := false
		for frame in 4200:
			if rider._is_dead:
				lost = true
				break
			await _frames(1)
		_expect(lost,"a motionless rider cannot outlast form %d" % (visit+1))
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
		_expect(GameManager.gold == purse and GameManager.has_story_flag(KING) and GameManager.has_story_flag(Fate.RIFT),
			"a loss cannot erase the first win, pay twice or close the rift")
	get_tree().current_scene = self
	peak.queue_free()
	await _frames(6)

extends "res://tests/SkiTraversalAudit.gd"

const SCENE := preload("res://scenes/maps/GlacierMaze.tscn")

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("EastCirqueRouteAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	var map := SCENE.instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var p: CharacterBody2D = map.get_node("Player")
	await _frames(20)
	_check_ice_banks(map.get_node("EastCirque"))
	p.travel_rescue_passage(Vector2(3010,824))
	await _ski(p,3510)
	var hp := GameManager.player_hp
	_press_interact()
	await _frames(5)
	_expect(not GameManager.has_story_flag("cirque_passage_open") and p.position.x<3600,"workshop cannot open the far latch")
	await _ski(p,5200)
	_press_interact()
	await _frames(5)
	_expect(not GameManager.has_story_flag("cirque_matches"),"tin needs the patrol clasp")
	GameManager.set_story_flag("old_gallery_guard_broken")
	_press_interact()
	await _frames(6)
	_expect(GameManager.has_story_flag("cirque_matches"),"sealed matches by the red tent")
	await _ski(p,5385)
	_expect(absf(p.position.x-5385)<25 and GameManager.current_room_id=="cirque_bivouac","unbroken valley floor reaches the bivouac: "+str(p.position))
	_expect(GameManager.respawn_scene==SCENE.resource_path and absf(GameManager.respawn_position.x-5390)<1,"shelter is a real checkpoint")
	p.travel_rescue_passage(GameManager.respawn_position)
	await _frames(180)
	_expect(p.is_on_floor() and absf(p.position.x-5390)<3,"the skier can wait at the tent without braking")
	_expect(not GameManager.is_room_discovered(SCENE.resource_path,"cirque_core"),"passing underneath does not discover the sample pocket")
	await _ski(p,8140)
	_expect(absf(p.position.x-8140)<25 and p.position.y>595 and GameManager.player_hp==hp,"ordinary skiing reaches the return door without jumping or taking damage: "+str(p.position))
	await _hop_toward("move_right", 44)
	await _ski(p,8300)
	_expect(absf(p.position.x-8300)<25 and InteractionFocus.focused != map.get_node("EastCirque/PassSnowDoor"),
		"the low timber is jumpable and the locked grille does not offer to enter the tunnel")
	_expect(get_tree().current_scene==map and not map.get_node("PortalToBlizzard")._is_unlocked(),"eastern boundary cannot advance the chapter before the boss")
	_expect(GameManager.is_room_discovered(SCENE.resource_path,"cirque_ascent") and not GameManager.is_room_discovered(SCENE.resource_path,"cirque_balloon"),
		"following the lower stream charts the ascent but not the balloon cliff")
	await _ski(p,7915)
	await _hop_toward("move_left", 72)
	await _frames(14)
	_expect(p.position.y > 620 and not GameManager.is_room_discovered(SCENE.resource_path,"cirque_balloon"),
		"a short jump against the ice wall never charts the spur: " + str(p.position))
	await _ski(p,7865)
	await _hop_toward("move_left", 70)
	await _ski(p,7540)
	_expect(p.position.y < 520 and GameManager.current_room_id=="cirque_balloon",
		"the saddle reconnects to the spur with one full jump: " + str(p.position))
	await _ski(p,8140)
	_press_interact()
	await _frames(5)
	_expect(p.position.x<3550 and GameManager.has_story_flag("cirque_passage_open"),"opening the far shutter returns to the workshop")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved is Dictionary and saved.story_flags.get("cirque_passage_open",false),"shortcut unlock is on disk")
	_press_interact()
	await _frames(5)
	_expect(absf(p.position.x-8140)<25,"return passage works both ways")
	await _ski(p,6440)
	Input.action_press("jump")
	var took_wind := false
	for i in 160:
		await get_tree().physics_frame
		if p.position.y<353:
			took_wind = true
			break
	Input.action_release("jump")
	_expect(took_wind,"one ordinary jump catches the wind from the basin: "+str(p.position))
	await _ski(p,6700)
	_expect(GameManager.current_room_id=="cirque_balloon" and p.position.y<388,"updraft lands on the balloon ridge: "+str(p.position))
	_press_interact()
	await _frames(8)
	_expect(GameManager.has_story_flag("cirque_pilot_log"),"upper route delivers the balloon tag")
	_expect(StoryLogManager.is_read("cirque_pilot_log"),"the fuel clue remains in the journal")
	var note: String = StoryLogManager.get_entry("cirque_pilot_log").body
	_expect("红帐篷" in note and "火柴盒" in note and "云上测风所" not in note, "pilot remembers a scene, not an address")
	var balloon = map.get_node("EastCirque/SoundingBalloon")
	var original_frame := (p.get_node("Camera2D") as Camera2D).position
	GameManager.set_story_flag("cirque_matches",false)
	GameManager.set_story_flag("glacier_melt_beacon_lit")
	await _ski(p,7020)
	_expect(balloon.prompt_label.text == "察看", "unlit basket hides both the solution and destination")
	_press_interact()
	await _frames(6)
	_expect(not p.aboard_balloon and not GameManager.has_story_flag("cirque_burner_lit"),"wet wick blocks takeoff")
	var talk = map.get_node("HUD").dialogue
	_expect(talk.actor == balloon and "红帐篷" in talk.line.text and "火柴" in talk.line.text,
			"the wet wick identifies the next reachable landmark")
	await _frames(124)
	_expect(talk.visible and "火柴" in talk.line.text, "time alone does not skip the clue")
	_press_interact()
	await _frames(18)
	_expect(talk.actor == balloon and "鞍口" in talk.line.text and "风柱" in talk.line.text,
			"the second page gives both directions")
	_press_interact()
	await _frames(18)
	_expect(not talk.visible, "the rider closes the clue before ignition")
	GameManager.set_story_flag("cirque_matches",true)
	_expect(balloon.prompt_label.text == "点火", "matches enable lighting")
	_press_interact()
	await _frames(10)
	_expect(GameManager.has_story_flag("cirque_burner_lit") and not p.aboard_balloon,"first light the wick without leaving")
	_expect(balloon.prompt_label.text == "登篮" and InteractionFocus.caption.text == "登篮",
			"lighting replaces stale inspection feedback with boarding")
	var chalk: Dictionary = GameManager.charted_tracks[SCENE.resource_path]["cirque_balloon"].duplicate()
	_press_interact()
	await _frames(125)
	_expect(GameManager.charted_tracks[SCENE.resource_path]["cirque_balloon"] == chalk,
		"flight is not inked as a rideable trail from the launch station")
	_expect(p.aboard_balloon and p.position.y<400 and p.position.x>7230,"the basket carries its passenger above the ridge")
	var body := p.get_node("Sprite2D") as Sprite2D
	var sole: Vector2 = balloon.to_local(body.to_global(Vector2(0, 189 + body.get_rect().position.y)))
	_expect(sole.y < -2.0 and sole.y > -16.0 and not body.get_node("TwinSkis").visible and balloon.rim.visible,
		"boots stay inside the wicker basket: "+str(sole))
	await _frames(202)
	_expect(balloon.position.x > 9390 and balloon.position.x < 9700 and balloon.position.y < -840,
		"the basket clears the west shoulder rather than tunnelling under the crag")
	await _frames(163)
	_expect(not p.aboard_balloon and p.is_on_floor() and balloon.dock==1 and not GameManager.has_story_flag("boss1_defeated"),"cloud station does not bypass the guardian")
	_expect(balloon.prompt_label.text == "返航", "the return action stays short")
	_expect(GameManager.current_room_id=="cirque_cloud","air route has an isolated landing: "+str(p.position))
	await _ski(p,11050)
	_press_interact()
	await _frames(8)
	_expect(GameManager.has_story_flag("cirque_cloud_spurs"),"claim uphill wax at the wind station: "+str(p.position))
	await _watch_upgrade("逆风齿蜡")
	await _ski(p,10040)
	_press_interact()
	await _frames(127)
	_expect(balloon.position.x > 9390 and balloon.position.x < 9700 and balloon.position.y < -840,
		"the return flight climbs over the shoulder before descending")
	await _frames(363)
	_expect((p.get_node("Camera2D") as Camera2D).position == original_frame, "framing restored after landing")
	_expect(balloon.dock==0 and not p.aboard_balloon and p.is_on_floor(),"the same basket flies back to the launch spur")
	_expect(body.get_node("TwinSkis").visible and not balloon.rim.visible, "skis are back on after landing")
	# The long jump should clear both the patrol and the drop to the saddle.
	var scout := map.get_node("PassScout") as CharacterBody2D
	hp = GameManager.player_hp
	Input.action_press("move_right")
	for frame in 140:
		if p.is_on_floor() and scout.position.x - p.position.x < 185: break
		await _frames(1)
	_expect(p.position.x < scout.position.x and p.velocity.x > 450, "reachable takeoff above the scout")
	await _hop_toward("move_right", 30)
	await _ski(p,7908)
	_expect(GameManager.current_room_id == "cirque_pass" and p.is_on_floor() and
		InteractionFocus.focused == map.get_node("SledHatch") and GameManager.player_hp == hp,
		"a running vault over the scout lands at the hatch without a second hit: " + str(p.position))
	p.travel_rescue_passage(Vector2(4280,800))
	await _ski(p,4320)
	await _hop_toward("move_right",30)
	await _ski(p,4575)
	_expect(GameManager.current_room_id=="cirque_core" and p.position.y<809,"a jump at the blue ice lip enters the pocket: "+str(p.position))
	_press_interact()
	await _frames(8)
	_expect(GameManager.has_story_flag("cirque_blue_core"),"sample is reachable from the pocket floor")
	p.travel_rescue_passage(Vector2(3620,674))
	await _ski(p,3672)
	await _hop_toward("move_right",32)
	await _ski(p,4090)
	_expect(p.position.x>4050 and GameManager.current_room_id=="cirque_moraine","one jump at the mouth accesses the independent middle line: "+str(p.position))
	await _ski(p,4948)
	await _hop_toward("move_right",28)
	await _ski(p,5022)
	_expect(p.position.y<530,"fallen ice step is reachable from the moraine: "+str(p.position))
	await _hop_toward("move_right",32)
	await _ski(p,5200)
	_expect(GameManager.current_room_id=="cirque_arete" and p.position.y<500,"the middle line rejoins the upper route without the boss portal or a double jump: "+str(p.position))
	# Approach from outside. A visit to the supply chest must not start the duel.
	GameManager.set_story_flag("boss1_intro_seen",true)
	var outside_zoom: Vector2 = p.get_node("Camera2D").zoom
	p.travel_rescue_passage(map.OUTER_DOOR+Vector2.UP*30)
	await _frames(25)
	_expect(InteractionFocus.focused==map.get_node("VaultMouth") and GameManager.current_room_id=="rescue_haul_vestibule","lock porch is a safe threshold")
	_press_interact()
	await _frames(55)
	_expect(GameManager.current_room_id=="star_vault" and p.get_node("Camera2D").zoom.x<outside_zoom.x,"cave frames the duel independently")
	_expect(not map.get_node("VaultReturn").can_focus() and not map.get_node("LockShutter/Col").disabled,"both exits are sealed during the duel")
	_expect(SoundManager._score_key=="Lynx","the vault switches from glacier music to the chase")
	var lynx = map.get_node("IceLynxBoss")
	_expect(not map.get_node("HUD").has_method("_draw_keeper") and lynx.hp>0,"the duel never exposes a life gauge")
	var start_x: float = lynx.position.x
	await _frames(135)
	_expect(start_x-lynx.position.x>200,"the lynx crosses the vault to engage")
	lynx.take_damage(ceili(lynx.hp*0.5))
	await _frames(95)
	_expect(lynx._phase2 and SoundManager._score_key=="LynxRise","the chase opens up when the lynx enters phase two")
	lynx.take_damage(lynx.hp)
	await _frames(30)
	const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
	var drops: Array[Reward] = []
	for node in map.get_children():
		if node is Reward:
			drops.append(node)
	_expect(drops.size() == 2 and drops[0].texture != drops[1].texture and GameManager.has_suit_fragment and SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING),
		"the pattern and skis are separate illustrations of rewards already received")
	await _frames(65)
	_expect(drops.all(func(drop): return not is_instance_valid(drop)), "no uncollectable tokens left hanging above the vault")
	await _frames(335)
	_expect(GameManager.has_story_flag("boss1_defeated") and map.get_node("LockShutter/Col").disabled,"defeating the guardian releases the pass")
	_expect(SoundManager._score_key=="GlacierMaze","the glacier score returns after victory")
	var victory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(victory.story_flags.get("boss1_defeated",false) and victory.has_suit_fragment,"duel victory and fragment persist before leaving the cave")
	_expect(p.max_ski_speed == EquipmentManager.BASE_SKI_SPEED + 120, "parallel skiing takes effect before leaving")
	await _ski(p,2580)
	_press_interact()
	await _frames(24)
	await _watch_upgrade("平行式")
	await _frames(36)
	_expect(GameManager.current_room_id=="rescue_haul_vestibule" and p.get_node("Camera2D").zoom==outside_zoom,"vault returns to the same porch and restores camera scale")
	_check_tailor(map.get_node("ShopMerchantRight"))
	# A won fight uses the same persisted state when the map is entered again.
	get_tree().current_scene = self
	map.free()
	await _frames(5)
	map = SCENE.instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	p = map.get_node("Player")
	await _frames(10)
	_expect(map.get_node("LockShutter/Col").disabled,"winning the lock opens the arena's east wall")
	p.travel_rescue_passage(Vector2(3230,131))
	await _ski(p,4600)
	_expect(p.position.x>4550 and GameManager.current_room_id=="cirque_lock_spur","the former porch is part of the high line: "+str(p.position))
	await _ski(p,5210)
	_expect(p.position.x>5170 and p.position.y<690,"missing the ridge jump lands on a traversable shelf or the far lip: "+str(p.position))
	p.travel_rescue_passage(map.get_node("SpawnFromBlizzard").position)
	await _frames(40)
	_expect(get_tree().current_scene==map and GameManager.current_room_id=="cirque_pass","return spawn stands clear of the border portal")
	Input.action_press("move_right")
	for i in 260:
		await get_tree().physics_frame
		if is_instance_valid(get_tree().current_scene) and get_tree().current_scene.scene_file_path.ends_with("BlizzardHighlands.tscn"):
			break
	Input.action_release("move_right")
	_expect(is_instance_valid(get_tree().current_scene) and get_tree().current_scene.scene_file_path.ends_with("BlizzardHighlands.tscn"),"crossing the pass after victory actually loads the highlands")
	await _frames(12)
	_expect(SceneManager._chapter.visible and SceneManager._chapter.act == 2, "first pass introduces the highlands")
	await _frames(220)
	_expect(not get_tree().paused and not SceneManager.is_transitioning(), "chapter finishes without skip input")
	_check_exposure(get_tree().current_scene)
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("EAST_CIRQUE_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_ice_banks(cirque: Node) -> void:
	const Terrain := preload("res://scripts/systems/EastCirque.gd")
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	var shelves := [Terrain.BENCH.slice(0, 4), Terrain.BENCH.slice(4), Terrain.SERAC]
	var supported := {}
	for arch in cirque.get_children():
		if not (arch is MeshInstance2D and arch.mesh is ArrayMesh):
			continue
		var points: PackedVector2Array = arch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for shelf in shelves:
			if not is_equal_approx(points[0].x, shelf[0].x) or not is_equal_approx(points[-1].x, shelf[-1].x):
				continue
			var bed := PackedVector2Array(Terrain.BENCH if shelf == Terrain.SERAC else Terrain.VALLEY)
			for foot: Vector2 in [points[3], points[-1]]:
				var depth := foot.y - Contour.height_at(bed, foot.x)
				_expect(depth >= 0 and depth < 16, "ice arch reaches the lower snow at " + str(foot))
			_expect(arch.z_index < -3, "ice pillars sit behind both ski lines")
			supported[shelf[0].x] = true
	_expect(supported.size() == shelves.size(), "independent supports either side of the ice break and under the serac")


func _check_tailor(workshop: Node) -> void:
	const Cloth := preload("res://scripts/systems/TrailRelics.gd")
	var slot := EquipmentManager.Slot.SUIT
	var funds := GameManager.gold
	GameManager.gold = workshop.SUIT_COST
	for i in Cloth.FABRIC.size():
		_expect(Cloth.thread_count()==i and not workshop._purchase(slot,false),
			"the old fragment is a pattern, not a free garment")
		_expect(GameManager.gold==workshop.SUIT_COST,"an incomplete coat charges nothing")
		GameManager.set_story_flag(Cloth.FABRIC[i])
	GameManager.has_suit_fragment = false
	_expect(not workshop._purchase(slot,false) and GameManager.gold == workshop.SUIT_COST, "fabric alone cannot replace the pattern")
	GameManager.has_suit_fragment = true
	_expect(workshop._purchase(slot,false) and GameManager.gold==0,"one coat costs exactly one tailoring fee")
	_expect(not GameManager.has_suit_fragment, "first fitting consumes the pattern")
	_expect(EquipmentManager.is_cold_proof() and not workshop._purchase(slot,false),"coat equipped only once")
	EquipmentManager.unequip(slot)
	for key in Cloth.FABRIC: GameManager.set_story_flag(key,false)
	_expect(Cloth.thread_count()==3 and not EquipmentManager.is_cold_proof(),"an unequipped legacy coat is owned but not warm")
	GameManager.gold = funds

func _check_exposure(highlands) -> void:
	if not is_instance_valid(highlands) or not highlands.has_method("_shelter_at"): return
	var player = highlands.get_node("Player")
	var start: Vector2 = player.global_position
	var life := GameManager.player_hp
	var impact: float = player._invincible_timer
	highlands._tick_exposure(1.0)
	_expect(GameManager.player_hp==life,"the pass entrance gives time to turn back")
	player.global_position = Vector2(1340,780)
	highlands._tick_exposure(0.7)
	player.global_position = Vector2(1730,811)
	highlands._tick_exposure(0.4)
	player.global_position = Vector2(1340,780)
	highlands._tick_exposure(0.6)
	_expect(GameManager.player_hp==life,"shelter cancels accumulated exposure")
	highlands._tick_exposure(0.45)
	_expect(GameManager.player_hp==life-3 and player._invincible_timer==impact,
		"weather does not parry a foe or stagger the rider")
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	highlands._tick_exposure(1.1)
	_expect(GameManager.player_hp==life-3 and highlands._cold_timer==0,"wearing the garment stops exposure")
	player.global_position = start

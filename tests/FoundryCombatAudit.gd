extends "res://tests/SkiTraversalAudit.gd"

class Punchbag extends CharacterBody2D:
	var hits := 0
	func take_damage(_n: int,_p: Vector2,_id: String,_weight: int = RiderImpact.LIGHT) -> void:
		hits += 1

func _ready() -> void:
	_run.call_deferred()

func _check_machine(stage, id: String, dummy: Punchbag) -> void:
	dummy.hits = 0
	var machine = stage.get_node(id)
	machine.set_physics_process(false)
	# The machine only engages on its own side of the room boundary.
	stage._player.travel_rescue_passage(machine.global_position+Vector2(32,-8))
	stage._refresh_room_membership()
	machine.player = dummy
	machine.face = 1
	machine._enter(machine.Beat.PATROL)
	_expect(is_zero_approx(machine.light_strength()), "no idle light from " + id)
	machine._enter(machine.Beat.PREPARE)
	dummy.position = machine.global_position+Vector2(27,0)
	machine._physics_process(0.016)
	_expect(dummy.hits==0,"machine windup never deals contact damage: "+id)
	machine._enter(machine.Beat.STRIKE)
	_expect(machine.light_strength() > 0.8, "visible strike from " + id)
	if machine.kind == machine.Kind.CALIPER:
		dummy.position = machine.global_position+Vector2(121,0)
		machine._physics_process(0.16)
	elif machine.kind == machine.Kind.BELL:
		dummy.position = machine.global_position+Vector2(12,0)
		for i in 65:
			machine._physics_process(1.0/60.0)
	else:
		machine._physics_process(0.02)
	_expect(dummy.hits==1,"machine's represented strike reaches the target once: "+id)
	dummy.hits=0

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("FoundryCombatAudit requires a disposable profile")
		get_tree().quit(2)
		return
	var cave = load("res://scenes/maps/IceCave.tscn").instantiate()
	cave.area_title = ""
	get_tree().root.add_child(cave)
	get_tree().current_scene = cave
	var p = cave._player
	await _frames(18)
	_expect(not cave.get_node("ChainFoundry")._drive.playing, "shaft sleeps at the cave entrance")
	p.travel_rescue_passage(Vector2(3380,1480))
	await _ski(p,3750)
	_expect(absf(p.position.x-3750)<28 and GameManager.current_room_id=="chain_intake","existing drumhouse opens onto the foundry floor")
	var m = cave.get_node("ChainFoundry/IntakeBell")
	m.set_physics_process(false)
	m.position = p.position+Vector2(56,0)
	var hp: int = m.hp
	p._facing = 1
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	_expect(m.hp==hp and not p.attack_area.monitoring,"the draw-back cannot hit before the sword")
	await _frames(9)
	var hit_hp: int = m.hp
	_expect(hit_hp<hp and p._attack_hit_bodies.has(m),"the active blade hits a real enemy body")
	await _frames(16)
	_expect(m.hp==hit_hp and not p.attack_area.monitoring,"one swing makes only one confirmed hit")
	m.set_physics_process(true)
	await _ski(p,4667)
	await _hop_toward("move_right",32)
	await _ski(p,5260)
	_expect(p.position.y<1425 and GameManager.current_room_id=="stamp_walk","normal jump takes the loading rack above the low fight: "+str(p.position))
	var car = cave.get_node("ChainFoundry/Bucket")
	var hall = cave.get_node("ChainFoundry")
	var drive := hall._drive.stream as AudioStreamWAV
	_expect(drive.loop_mode == AudioStreamWAV.LOOP_FORWARD and hall._drive.bus == "Trail" and hall._drive.playing,
		"the local shaft loops on the environment bus")
	var stroke := 0.0
	var turn := 0.0
	Input.action_press("brake")
	for i in 580:
		await get_tree().physics_frame
		if absf(car.position.x-5370)<6: break
	await _ski(p,5363)
	Input.action_press("brake")
	for i in 510:
		await get_tree().physics_frame
		stroke = maxf(stroke, 330.0 - hall._head.position.y)
		turn = maxf(turn, absf(hall._flywheel.rotation))
		if car.position.x>=5646 and p.position.x>5590 and p.position.y<1360: break
	Input.action_release("brake")
	_expect(p.position.x>5590 and p.position.y<1360,"a standing skier rides across the open span: "+str(p.position))
	_expect(stroke > 40 and turn > 11 and hall._head.position.y > 328, "bucket turns the wheel and seats the die")
	await _ski(p,6080)
	_expect(GameManager.current_room_id=="stamp_walk" and InteractionFocus.focused==cave.get_node("ChainFoundry/CastMark"),"upper press holds a reachable cast, not an icon below the floor: "+str(p.position))
	_press_interact()
	await _frames(6)
	_expect(GameManager.has_story_flag("foundry_third_impression"),"the upper press reward is collected")
	await _ski(p,6480)
	_expect(InteractionFocus.focused == cave.get_node("ChainFoundry/ToolChest"), "the return ramp reaches the supply kit")
	_press_interact()
	await _frames(3)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "the kit replenishes health before the return crossing")
	var hits := []
	var watch := func(_current: int, _maximum: int): hits.append(p._last_damage_source)
	GameManager.hp_changed.connect(watch)
	await _ski(p,5530)
	GameManager.hp_changed.disconnect(watch)
	var service = cave.get_node("ChainFoundry/ServiceWalk")
	var snow: float = service.global_position.y + service.surface_y(p.global_position.x-service.global_position.x)
	_expect(p.is_on_floor() and absf(p.global_position.y+25-snow)<5 and "坠落" not in hits,
			"the service walk catches a missed bucket without fall damage: "+str(p.position))
	var return_hp := GameManager.player_hp
	for x in [5110, 5530]:
		await _ski(p,x)
		if not is_instance_valid(p) or p._is_dead:
			push_error("died on the service runout to " + str(x))
			get_tree().quit(1)
			return
	_expect(GameManager.player_hp == return_hp, "the forced landing clears the shell's strike and body")
	_expect(p.position.y>1640 and GameManager.current_room_id=="die_bed","upper ramp rejoins the usable lower gallery: "+str(p.position))
	_expect(not cave.get_node("PortalToPeak")._is_unlocked(),"factory branch never bypasses the giant")
	var dummy := Punchbag.new()
	add_child(dummy)
	_check_machine(cave, "ChainFoundry/Bell", dummy)
	var giant = cave.get_node("AvalancheGiantBoss")
	for x in range(3690,4441,50):
		var surface := PhysicsRayQueryParameters2D.create(Vector2(x,430),Vector2(x,789),1)
		var hit: Dictionary = p.get_world_2d().direct_space_state.intersect_ray(surface)
		_expect(not hit.is_empty() and absf(hit.position.y-780.0)<2.0,"the duelling floor is unobstructed at "+str(x))
	giant.set_physics_process(false)
	giant._player = dummy
	giant._set_facing(1)
	giant._change_state(giant.State.SWEEP)
	giant._attack_hit_done=false
	giant._state_timer=0.28
	dummy.position=giant.position+Vector2(100,40)
	giant._sweep_contact(0.016)
	_expect(dummy.hits==0,"standing inside the old rectangular sweep but away from its head is safe")
	dummy.position=giant.position+giant._stamp_tip()
	giant._sweep_contact(0.016)
	giant._sweep_contact(0.016)
	_expect(dummy.hits==1,"the drawn weight and its swept contact agree")
	get_tree().current_scene=self
	cave.free()
	var ridge = load("res://scenes/maps/BlizzardHighlands.tscn").instantiate()
	ridge.area_title = ""
	get_tree().root.add_child(ridge)
	get_tree().current_scene = ridge
	await _frames(18)
	for id in ["GullyReel", "ShelfCaliper"]:
		_check_machine(ridge, id, dummy)
	get_tree().current_scene = self
	ridge.free()
	await _frames(12)
	GameManager.set_story_flag("final_boss_defeated",true)
	var peak = load("res://scenes/maps/SnowyPeak.tscn").instantiate()
	peak.area_title=""
	get_tree().root.add_child(peak)
	get_tree().current_scene=peak
	p=peak._player
	await _frames(18)
	var survey = peak.get_node("HUD/Minimap")._survey
	p.travel_rescue_passage(Vector2(5115,368))
	await _frames(16)
	_expect(GameManager.current_room_id == "new_snow_descent" and survey.room_at(p.position) == "new_snow_descent",
		"the lower slope under the flag walk stays on the descent in play and on the map")
	_expect(not GameManager.is_room_discovered(peak.scene_file_path, "summit_ribbon"), "skiing under the west lip cannot chart the walkway")
	p.travel_rescue_passage(Vector2(5030,367))
	await _ski(p,5068)
	await _hop_toward("move_right",32)
	await _ski(p,5640)
	_expect(GameManager.current_room_id=="summit_ribbon" and p.position.y<350,"an ordinary jump from the first summit shelf reaches the return flag walk: "+str(p.position))
	_expect(survey.room_at(p.position) == "summit_ribbon", "the upper walk agrees with the map")
	await _ski(p,5721)
	await _hop_toward("move_right",32)
	await _ski(p,6100)
	_expect(absf(p.position.x-6100)<30 and p.position.y>305 and p.position.y<400 and p.is_on_floor(),"the flag gap can be jumped onto the second shelf: "+str(p.position))
	p.travel_rescue_passage(Vector2(5792,351))
	Input.action_press("brake")
	await _frames(100)
	Input.action_release("brake")
	_expect(p.position.y>426 and p.is_on_floor() and not p._is_dead,"a missed jump lands on the original descent: "+str(p.position))
	get_tree().current_scene=self
	peak.free()
	await _frames(150)
	for fault in failures:
		push_error(fault)
	if failures.is_empty(): print("FOUNDRY_COMBAT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

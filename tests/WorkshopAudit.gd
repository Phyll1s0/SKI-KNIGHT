extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	SaveSystem.select_slot(4)
	var cabin := preload("res://scenes/maps/IntroCabin.tscn").instantiate()
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	SaveSystem.save()
	get_tree().current_scene = self
	cabin.free()
	SaveSystem.select_slot(5)
	for chapter in ["BlizzardHighlands","IceCave","SnowyPeak"]:
		var map = load("res://scenes/maps/"+chapter+".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(28)
		await _route(map)
		get_tree().current_scene = self
		map.free()
		await _frames(5)
		var revisit = load("res://scenes/maps/"+chapter+".tscn").instantiate()
		revisit.area_title = ""
		get_tree().root.add_child(revisit)
		_expect(not revisit.has_node("SummitWorkshop/WorkshopWarden") and not revisit.get_node("MountainWell/WorkshopGate1").locked(),chapter+" stays cleared")
		revisit.free()
		await _frames(5)
	SaveSystem.select_slot(4)
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	_expect(SaveSystem.load_save(),"load other slot")
	await SceneManager.scene_transition_finished
	_expect(not EquipmentManager.fitted(EquipmentManager.Slot.SNOWBOARD),"slot isolation")
	SaveSystem.select_slot(5)
	_expect(SaveSystem.load_save(),"reload cleared game")
	await SceneManager.scene_transition_finished
	_expect(is_equal_approx(EquipmentManager.steering_multiplier(),1.2),"board steering")
	EquipmentManager.equip(EquipmentManager.Slot.HELMET)
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES,2)
	_expect(is_equal_approx(EquipmentManager.knockback_received_multiplier(),0.4),"helmet liner")
	_expect(is_equal_approx(EquipmentManager.attack_damage_bonus(),0.4),"lens damage")
	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	_expect(EquipmentManager.attack_damage_bonus()==0,"lost gear suspends fitting")
	await _frames(6)
	for message in failures: push_error(message)
	if failures.is_empty(): print("WORKSHOP_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _cross(door, destination: String) -> void:
	_expect(InteractionFocus.focused==door,"focus "+door.name+" at "+str(door.rider.global_position))
	Input.action_press("brake")
	_press_interact()
	await _frames(24)
	if door.name == &"Gate1":
		await _watch_upgrade(EquipmentManager.FITTINGS[door.get_parent().plan.slot].label)
	await _frames(36)
	Input.action_release("brake")
	_expect(GameManager.current_room_id==destination,"expected "+destination+" got "+GameManager.current_room_id)

func _check_cutaway(wing, well, prefix: String) -> void:
	const Land := preload("res://scripts/patrol/Relief.gd")
	const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")
	var high = wing.get_node("UpperGallery")
	_expect(high.externally_skinned and wing.has_node("ExposedMountainside"),
		prefix+" one snowline for the upper gallery")
	var entry := PackedVector2Array(well.route.ledges[2 if wing.style == 2 else 1])
	var gates := [well.get_node("WorkshopGate0"), well.get_node("WorkshopGate1")]
	for i in 2:
		var outside = gates[i]
		for gate in [outside, outside.other]:
			_expect(gate.mouth is Wayside and not gate.has_node("Insignia"),prefix+" uncovered arch")
			if not gate.mouth is Wayside: continue
			var door = gate.mouth
			_expect(door.arch.texture == outside.mouth.arch.texture and door.arch.uv == outside.mouth.arch.uv,
				prefix+" same landmark on both sides")
			_expect(door.barrier.visible == (i == 1),prefix+" only the return gate is barred")
			var deck: PackedVector2Array = wing.snow if gate != outside else (
				entry if i == 0 else PackedVector2Array(well.route.bed))
			for index in range(2,door.arch.polygon.size(),3):
				var foot: Vector2 = door.arch.polygon[index] + gate.position
				_expect(absf(foot.y - Land.foot(deck,foot.x).y - Land.SINK) < 0.1, prefix+" jamb follows its own ledge")

func _route(map) -> void:
	var p = map._player
	var well = map.get_node("MountainWell")
	var wing = map.get_node("SummitWorkshop")
	var b = wing.get_node("WorkshopWarden")
	var gate = well.get_node("WorkshopGate0")
	var exit = well.get_node("WorkshopGate1")
	var prefix: String = "rescue_"+well.route.key+"_"
	if wing.style != 0: _check_cutaway(wing,well,prefix)
	var checkpoint: Vector2 = GameManager.respawn_position
	_expect(exit.locked() and wing.get_node("Gate1").locked(),"no reverse route before duel")
	p.travel_rescue_passage(gate.global_position+Vector2.UP*32)
	Input.action_press("brake")
	await _frames(22)
	await _cross(gate,prefix+"pass")
	if GameManager.current_room_id!=prefix+"pass": return
	const Story := preload("res://scripts/systems/MountainJourney.gd")
	_expect(Story.question(map) == wing.plan.trace, prefix+" first impression")
	await _ski(p,wing.position.x+339)
	await _hop_toward("move_right",43)
	await _ski(p,wing.position.x+730)
	_expect(GameManager.chart_has_room(map.scene_file_path,prefix+"pass") and not GameManager.chart_has_room(map.scene_file_path,prefix+"works"),prefix+" no spoilers")
	_expect(wing.to_local(p.position).y<500 and p.is_on_floor(),prefix+" high route from a single jump")
	await _ski(p,wing.position.x+1960)
	_expect(GameManager.current_room_id==prefix+"works" and b.state==b.Beat.PATROL,prefix+" safe arena entry")
	_expect(GameManager.chart_has_room(map.scene_file_path,prefix+"works"),prefix+" inked court")
	Input.action_press("brake")
	for trial in 2:
		var side := -1 if b.position.x>2400 else 1
		p.travel_rescue_passage(wing.position+Vector2(b.position.x+side*216,552))
		for frame in 120:
			await _frames(1)
			if b.state == b.Beat.TELL: break
		_expect(b.state==b.Beat.TELL,prefix+" automatic targeting")
		var aim: Vector2 = b.aim
		var blink := Vector2.INF
		var origin: Vector2 = b.global_position
		if wing.style == 2:
			blink = b.gate
			_expect(blink.is_finite() and blink.distance_to(b.global_position)>69,prefix+"visible blink preview")
			if trial == 1 and blink.is_finite():
				p.travel_rescue_passage(blink + Vector2.DOWN * 39)
		p._invincible_timer = 0
		var before := GameManager.player_hp
		await _frames(29)
		_expect(b.state==b.Beat.TELL and b.aim==aim and GameManager.player_hp==before,prefix+" readable windup")
		if blink.is_finite():
			if trial == 0:
				_expect(b.arrived and b.global_position.distance_to(blink)<4,prefix+"teleports to the same mark")
			else:
				_expect(not b.arrived and b.global_position.distance_to(origin)<4, prefix+"occupied seal blocks blink")
		if trial == 1:
			p.travel_rescue_passage(wing.position+Vector2(b.position.x-side*423,548))
			p._invincible_timer = 0
		for frame in 142:
			await _frames(1)
			if b.state == b.Beat.RECOVER: break
		_expect(b.state==b.Beat.RECOVER,prefix+" return to recovery")
		if trial == 0:
			_expect(before-GameManager.player_hp==b.attack_damage,prefix+" one hit per cast")
		else:
			_expect(b.aim==aim and GameManager.player_hp==before,prefix+" locked aim can be evaded")
	if wing.style < 2:
		await _second_beat(wing, b, p)
	Input.action_release("brake")
	# Use the actual sword hitbox for the finishing blow.
	var purse := GameManager.gold
	var reward: int = b.gold_max*2
	b.take_damage(b.hp-1,p.position)
	p.travel_rescue_passage(wing.position+Vector2(b.position.x-50,553))
	Input.action_press("move_right")
	await _frames(2)
	Input.action_release("move_right")
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(36)
	_expect(GameManager.has_story_flag(wing.flag) and not exit.locked(),prefix+" award and unlock")
	_expect(Story.question(map) == wing.plan.reply and wing.plan.trace != wing.plan.reply, prefix+" new thought after the fitting")
	_expect(not exit.mouth.barrier.visible and not exit.other.mouth.barrier.visible,
		prefix+" both shutters lift on the award")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(data.story_flags.has(wing.flag) and GameManager.respawn_position==checkpoint,prefix+" saved without moving checkpoint")
	_expect(GameManager.gold==purse+reward and int(data.gold)==GameManager.gold,prefix+" single saved reward")
	await _ski(p,wing.position.x+3370)
	await _cross(wing.get_node("Gate1"),prefix+"0")
	await _cross(exit,prefix+"works")
	GameManager.player_hp = GameManager.player_max_hp


# Isolate the half-health patterns after checking both ordinary casts.
func _second_beat(wing, b, p) -> void:
	var side := -1 if b.position.x > 2500 else 1
	b.take_damage(ceili(b.hp * 0.5), p.global_position)
	p.travel_rescue_passage(wing.position + Vector2(b.position.x + side * 182, 552))
	for tick in 180:
		await _frames(1)
		if b.state == b.Beat.TELL: break
	_expect(b.enraged and b.state == b.Beat.TELL, "second pattern armed")
	var start: float = b.position.x
	var before := GameManager.player_hp
	# Step off the wind line or beyond the outgoing crest.
	var setback := 126 if wing.style == 0 else 414
	p.travel_rescue_passage(wing.position + Vector2(start - side * setback, 552))
	for tick in 110:
		await _frames(1)
		if b.chain == 1: break
	_expect(b.chain == 1, "second beat released")
	if wing.style == 0:
		_expect(b.state == b.Beat.TELL and b.face == -side, "captain shows a second windup")
		p.travel_rescue_passage(wing.position + Vector2(b.position.x + side * 141, 552))
	else:
		_expect(b._echo(b.trail) > 260 and b._echo(b.back) > 260, "both rims turn outside")
		_expect(b._echo(b.trail.slice(0, 8)) < 0, "no rebound across a missing ledge")
		p.travel_rescue_passage(wing.position + Vector2(start + side * 84, 552))
	for tick in 90:
		await _frames(1)
		if b.state == b.Beat.RECOVER: break
	_expect(GameManager.player_hp == before and b.state == b.Beat.RECOVER, "safe counter window")
	if wing.style == 0:
		_expect(absf(b.position.x - start) < 8, "tack ends on the old track despite changing sides")
	else:
		_expect(absf(p.global_position.x - b.global_position.x) < b.HUB, "within the hub")
		Input.action_press("move_right" if side < 0 else "move_left")
		await _frames(1)
		Input.action_release("move_right" if side < 0 else "move_left")
		var hp: int = b.hp
		Input.action_press("attack")
		await _frames(3)
		Input.action_release("attack")
		await _frames(31)
		_expect(b.hp < hp and GameManager.player_hp == before, "counter from inside the wheel")

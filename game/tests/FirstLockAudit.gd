extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	GameManager.set_story_flag("boss1_intro_seen")
	var m = preload("res://scenes/maps/GlacierMaze.tscn").instantiate()
	m.area_title = ""
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	var p = m._player
	var lift = m.get_node("RightCableCar")
	p.travel_rescue_passage(Vector2(1090,820))
	await _frames(32)
	Input.action_press("brake")
	await _frames(10)
	var patrol := preload("res://scenes/enemies/SnowmanSoldier.tscn").instantiate()
	patrol.position = p.position + Vector2.UP * 32
	m.add_child(patrol)
	patrol.set_physics_process(false)
	var hp := GameManager.player_hp
	var shelf := StaticBody2D.new()
	shelf.position = p.position + Vector2.UP * 17
	var face := CollisionShape2D.new()
	face.shape = RectangleShape2D.new()
	face.shape.size = Vector2(110, 5)
	face.one_way_collision = true
	shelf.add_child(face)
	m.add_child(shelf)
	await _frames(12)
	_expect(p.get_node("RiderContact").overlaps_body(patrol), "the fixture really overlaps across the shelf")
	_expect(GameManager.player_hp == hp, "an overlapping patrol on the upper shelf cannot hurt the rider below")
	shelf.queue_free()
	patrol.position.x -= 90
	await _frames(8)
	patrol.position = p.position
	await _frames(100)
	_expect(GameManager.player_hp == hp - 20, "slow contact hurts once even if the overlap outlasts invulnerability")
	EquipmentManager.equip(EquipmentManager.Slot.HELMET)
	patrol.position.x -= 90
	await _frames(8)
	patrol.position = p.position
	await _frames(8)
	_expect(GameManager.player_hp == hp - 34, "helmet absorbs 30 percent on the second crossing")
	Input.action_release("brake")
	patrol.queue_free()
	GameManager.gain_exp(299)
	_expect(GameManager.player_level==1,"no early level on the first patrols")
	GameManager.gain_exp(1550)
	_expect(GameManager.player_level==3 and GameManager.player_exp==1849,"retain surplus until the first lock opens")
	GameManager.heal(200)
	p.travel_rescue_passage(Vector2(570,820))
	await _frames(38)
	_expect(not m.get_node("CampRelayLift").is_active(),"cold west lift")
	m.get_node("LightMeltCampBeacon").interact(false,false)
	await _frames(219)
	_expect(p.position.y<530,"lit beacon powers the west lift: "+str(p.position))
	p.travel_rescue_passage(Vector2(3370,665))
	await _frames(70)
	_expect(lift.position==lift._start,"empty car waits below the grille")
	await _ski(p,3250)

	Input.action_press("brake")
	await _frames(279)

	Input.action_release("brake")
	_expect(p.position.y<158 and p.is_on_floor(),"ride through the lock floor without a skill")
	if p.position.y<158:
		await _ski(p,3330)
		_expect(InteractionFocus.focused==m.get_node("VaultMouth"),"the grille offers the same guardian encounter")
		_press_interact()
		await _frames(65)
		_expect(GameManager.current_room_id=="star_vault" and not m.get_node("LockShutter/Col").disabled,"door starts duel without unlocking pass")
	for f in failures: push_error(f)
	if failures.is_empty(): print("FIRST_LOCK_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

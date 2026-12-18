extends "res://tests/SkiTraversalAudit.gd"

const Roster := preload("res://tests/RegionalRosterAudit.gd")
const BOSSES := {"IceLynx":22, "FrozenGuard":24, "AvalancheGiant":29, "SnowKing":30, "WhiteNightEcho":49}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	var rider = preload("res://scenes/player/Player.tscn").instantiate()
	add_child(rider)
	rider.set_physics_process(false)
	PlaytestTelemetry.start_new_save_session()
	var species := {}
	for chapter in Roster.STAGES.values():
		for id in chapter:
			species[id] = true
	for id in Roster.KEEPERS:
		species[id] = true
	species.BronzeCantor = true
	species.WhiteNightEcho = true
	for id in species:
		var enemy
		if id in ["BronzeCantor", "WhiteNightEcho"]:
			enemy = load("res://scripts/enemies/%s.gd" % id).new()
			enemy.rider = rider
		else:
			enemy = load("res://scenes/enemies/%s.tscn" % id).instantiate()
		enemy.position = Vector2(500, 0)
		add_child(enemy)
		enemy.set_physics_process(false)
		var keeper := BOSSES.has(id)
		if keeper:
			enemy._narrative_intro_active = false
			enemy._combat_grace_timer = 0
		var hull = enemy.get_node("ArmoredBody").get_child(0) if keeper else enemy.get_node("CollisionShape2D")
		GameManager.heal(999)
		rider._invincible_timer = 0
		rider.velocity = Vector2.ZERO
		var before := GameManager.player_hp
		rider.position = hull.global_position - Vector2(65,0)
		await _frames(3)
		for j in 10:
			rider.position.x += 6.5
			await _frames(1)
		await _frames(5)
		rider._check_patrol_contacts()
		var cost: int = BOSSES.get(id, 20)
		var stats: Dictionary = PlaytestTelemetry.contact_totals.get(id, {})
		_expect(before - GameManager.player_hp == cost and stats.get("hits") == 1
			and stats.get("lost_hp") == cost and stats.get("raw") == cost, "body strike: "+id+" "+str(stats))
		enemy.queue_free()
		await _frames(3)
	print("BODY_CONTACT ", PlaytestTelemetry.contact_totals)
	_expect(PlaytestTelemetry.contact_totals.size() == species.size(), "every encounter has a stable identity")
	PlaytestTelemetry.finalize_report("end_of_trace")
	# A fast impact after the snapshot, with only 5 HP remaining. The impact
	# would do 34 unarmoured; 10 is absorbed and 19 is excess, never HP loss.
	var turret = preload("res://scenes/enemies/IceTurret.tscn").instantiate()
	turret.position = Vector2(900, 0)
	add_child(turret)
	turret.set_physics_process(false)
	GameManager.evolution_count = 3
	EquipmentManager.equip(EquipmentManager.Slot.HELMET)
	GameManager.player_hp = 5
	rider.hp = 5
	rider._invincible_timer = 0
	rider.velocity.x = rider.max_ski_speed
	rider.position = turret.position - Vector2(65, 0)
	await _frames(3)
	for j in 6:
		rider.position.x += rider.velocity.x / 60.0
		await _frames(1)
	rider._check_patrol_contacts()
	var totals := PlaytestTelemetry.contact_totals
	_expect(totals.IceTurret == {"hits":2,"raw":54,"lost_hp":25,"absorbed":10,"excess":19},
		"lethal impact after snapshot: "+str(totals.IceTurret))
	_expect(PlaytestTelemetry.last_report.contacts.IceTurret.hits == 1, "snapshot is immutable")
	PlaytestTelemetry.discard_session()
	var stored = JSON.parse_string(FileAccess.get_file_as_string("user://playtests/latest_contacts.json"))
	_expect(stored.IceTurret.lost_hp == 25 and PlaytestTelemetry.contact_totals.is_empty(), "contact totals survive exit but do not carry over")
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("BODY_CONTACT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

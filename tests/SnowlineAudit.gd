extends "res://tests/SkiTraversalAudit.gd"

const SKY_WATCH := preload("res://scripts/enemies/SkyWatch.gd")
const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const BOSSES := {"GlacierMaze":"IceLynxBoss","BlizzardHighlands":"FrozenGuardBoss",
	"IceCave":"AvalancheGiantBoss","SnowyPeak":"SnowKingBoss"}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	GameManager.player_hp = 44
	GameManager.on_enemy_killed()
	_expect(GameManager.player_hp==49,"an early kill restores five percent, not a full graze")
	_expect(GameManager.expected_max_hp_for_level(3)==124 and GameManager.expected_attack_for_level(3)==17,"first act curve")
	var count := 0
	for chapter: String in BOSSES:
		var map = load("res://scenes/maps/"+chapter+".tscn").instantiate()
		map.area_title = ""
		map.cold_zone = false
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(20)
		var boss = map.get_node(BOSSES[chapter])
		_expect(boss.sprite.material is ShaderMaterial,chapter+" painted keeper")
		if chapter=="GlacierMaze":
			GameManager.set_story_flag("boss1_defeated")
			GameManager.player_hp = 50
			GameManager.on_enemy_killed()
			_expect(GameManager.player_hp==54,"limited late sustain")
		else:
			_counter(boss)
		for child in map.get_children():
			if child.is_in_group("enemy") and not child is SKY_WATCH:
				child.set_physics_process(false)
		for foe in get_tree().get_nodes_in_group("air_patrol"):
			if not foe is SKY_WATCH: continue
			count += 1
			await _duel(map,foe)
		get_tree().current_scene = self
		map.free()
		await _frames(5)
	_expect(count==4,"two frost moths each on the glacier and highland routes")
	await _old_slot()
	for f in failures: push_error(f)
	if failures.is_empty(): print("SNOWLINE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _counter(boss) -> void:
	boss.set_physics_process(false)
	GameManager.player_hp = 50
	boss.take_damage(4)
	_expect(GameManager.player_hp==50,"neutral hits do not heal")
	boss._change_state(boss.State.RECOVERY)
	boss.take_damage(4)
	boss.take_damage(4)
	_expect(GameManager.player_hp==50+ceili(0.02*GameManager.player_max_hp) and not boss.counter_open,"one recovery heal per attack")
	boss._change_state(boss.State.HURT)
	boss._change_state(boss.State.RECOVERY)
	boss.take_damage(4)
	_expect(GameManager.player_hp==50+2*ceili(0.02*GameManager.player_max_hp),"the next opening can heal again")

func _duel(map, foe) -> void:
	var p = map._player
	var home: Vector2 = foe.home
	var ground: Dictionary = map.get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(home,home+Vector2.DOWN*254,1))
	_expect(not ground.is_empty(),foe.name+" has a floor")
	if ground.is_empty(): return
	var point: Vector2 = ground.position+Vector2.UP*52
	GameManager.heal(999)
	p.travel_rescue_passage(point)
	Input.action_press("brake")
	await _frames(19)
	print(foe.name," ",p.position," ",GameManager.current_room_id," vs ",RULES.get_spawn_room_id(foe))
	_expect(p.is_on_floor() and RULES.get_spawn_room_id(foe)==GameManager.current_room_id,foe.name+" shares room")
	p._invincible_timer = 0
	var hp := GameManager.player_hp
	for frame in 100:
		if foe.state==foe.Beat.TELL: break
		await _frames(1)
	_expect(foe.state==foe.Beat.TELL,foe.name+" acquires grounded target")
	await _frames(12)
	_expect(GameManager.player_hp==hp,foe.name+" harmless tell")
	await _frames(58)
	_expect(foe.state==foe.Beat.EXPOSED and hp-GameManager.player_hp==foe.attack_damage,foe.name+" one hit and open to retaliation")
	_expect(not map._is_enemy_overlapping_terrain(foe,foe.get_node("CollisionShape2D")),foe.name+" above surface")
	p.travel_rescue_passage(point)
	for frame in 200:
		if foe.state==foe.Beat.TELL: break
		await _frames(1)
	p._invincible_timer = 0
	hp = GameManager.player_hp
	var locked: Vector2 = foe.target
	Input.action_release("brake")
	Input.action_press("move_left")
	await _frames(52)
	Input.action_release("move_left")
	await _frames(20)
	_expect(foe.target==locked and not foe.struck and GameManager.player_hp==hp,foe.name+" locked strike evaded")
	foe.take_damage(foe.max_hp,p.position)
	await _frames(18)

func _old_slot() -> void:
	var cabin := preload("res://scenes/maps/IntroCabin.tscn").instantiate()
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	GameManager.set_story_flag(GameManager.GUIDE_COMPASS)
	GameManager.player_level = 40
	GameManager.evolution_count = 3
	GameManager.player_max_hp = 307
	GameManager.player_attack = 54
	SaveSystem.save()
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	legacy.erase("growth_version")
	var old := FileAccess.open(SaveSystem.SAVE_PATH,FileAccess.WRITE)
	old.store_string(JSON.stringify(legacy))
	old.close()
	for i in 2:
		_expect(SaveSystem.load_save(),"load level 40")
		await SceneManager.scene_transition_finished
		_expect(GameManager.player_level==10 and GameManager.player_max_hp==199 and GameManager.player_attack==31,"old stats migrate once")
		SaveSystem.save()

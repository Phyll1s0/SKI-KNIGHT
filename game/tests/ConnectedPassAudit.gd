extends "res://tests/SkiTraversalAudit.gd"

const MAPS := "res://scenes/maps/"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _enter(stage: String):
	# These are separate route fixtures, not continuations of the no-jump run.
	GameManager.heal(GameManager.player_max_hp)
	var map = load(MAPS + stage + ".tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	return map

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("ConnectedPassAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	var cabin = load(MAPS+"IntroCabin.tscn").instantiate()
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	await _frames(12)
	Input.action_press("move_right")
	var crossed_village := false
	for i in 730:
		await _frames(1)
		var street := get_tree().current_scene
		if not is_instance_valid(street): continue
		if street.name == &"EndingVillage": crossed_village = true
		if street.name == &"TestMap": break
	Input.action_release("move_right")
	_expect(crossed_village, "holding right passes through the village before training")
	await _frames(255)
	var map = get_tree().current_scene
	if map.scene_file_path != MAPS+"TestMap.tscn":
		push_error("Cabin door did not lead to the first pass")
		get_tree().quit(1)
		return
	var p: CharacterBody2D = map.get_node("Player")
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	survey.collect(map,[])
	_expect(absf(survey.nearest_floor(Vector2(1144,609))-612.0)<1.0 and
		absf(survey.nearest_floor(Vector2(2260,627))-630.0)<1.0,"both eaves remain on the atlas under one continuous snowcap")
	var marks := [Vector3(1680,638,690),Vector3(2540,688,747),Vector3(4610,821,908),Vector3(7740,630,692)]
	var passed := 0
	Input.action_press("move_right")
	for i in 4200:
		await _frames(1)
		if SceneManager.is_transitioning(): break
		if passed < marks.size() and p.position.x >= marks[passed].x:
			var m: Vector3 = marks[passed]
			_expect(p.position.y >= m.y and p.position.y <= m.z,"no-jump route at "+str(p.position))
			passed += 1
	Input.action_release("move_right")
	await _frames(255)
	map = get_tree().current_scene
	_expect(passed == marks.size() and GameManager.player_hp > 0 and map.scene_file_path == MAPS+"GlacierMaze.tscn",
		"one continuous descent from the cabin reaches act two alive")
	if map.scene_file_path == MAPS+"GlacierMaze.tscn":
		p = map.get_node("Player")
		# Start this independent branch at the bottom; all ascent uses ordinary inputs.
		GameManager.heal(GameManager.player_max_hp)
		p.travel_rescue_passage(Vector2(2135,842))
		await _frames(35)
		await _hop_toward("move_right",16)
		await _ski(p,2215)
		_expect(p.position.y < 775 and p.position.y > 718,"moraine to ice shelf: "+str(p.position))
		await _ski(p,2396)
		await _hop_toward("move_left",15)
		await _ski(p,2340)
		_expect(p.position.y > 529 and p.position.y < 582,"ice shelf back to the freight road: "+str(p.position))
	get_tree().current_scene = self
	map.free()
	map = _enter("TestMap")
	p = map.get_node("Player")
	p.travel_rescue_passage(Vector2(4188,580))
	await _frames(28)
	await _hop_toward("move_right",25)
	await _ski(p,4580)
	_expect(p.position.y < 546 and p.position.y > 498,"single jump at bell hill reaches the tool ridge: "+str(p.position))
	await _ski(p,4666)
	await _hop_toward("move_right",30)
	await _ski(p,4860)
	_expect(p.position.y < 611 and p.position.y > 551,"cross the open shaft without an upgrade: "+str(p.position))
	await _ski(p,5125)
	_expect(p.position.y > 680 and p.position.y < 715,"both gorge routes rejoin the glacier road: "+str(p.position))
	get_tree().current_scene = self
	map.free()
	map = _enter("BlizzardHighlands")
	p = map.get_node("Player")
	p.travel_rescue_passage(Vector2(1345,245))
	await _frames(35)
	await _ski(p,1872)
	_expect(p.position.y < 326 and p.position.x > 1840 and map._get_active_shelter_name()=="","crest stays exposed: "+str(p.position))
	await _hop_toward("move_right",32)
	await _ski(p,2795)
	_expect(p.position.y < 280 and p.position.x > 2760,"cross the wind notch and ride the eastern crest: "+str(p.position))
	p.travel_rescue_passage(Vector2(1635,547))
	await _frames(30)
	_expect(not map._get_active_shelter_name().is_empty(),"the lower line shelters a rider beneath the same cornice")
	get_tree().current_scene = self
	map.free()
	map = _enter("IceCave")
	p = map.get_node("Player")
	await _frames(25)
	await _ski(p,788)
	await _hop_toward("move_right",27)
	await _ski(p,1380)
	_expect(p.position.x > 1350 and p.position.y < 485,"climb from the cave mouth onto the upper ice seam: "+str(p.position))
	await _hop_toward("move_right",31)
	await _ski(p,1690)
	_expect(p.position.x > 1660 and p.position.y < 486,"cross the melt shaft to the eastern gallery: "+str(p.position))
	var before_drop := GameManager.player_hp
	await _ski(p,1465)
	_expect(p.position.y > 725 and p.position.y < 789,"drop through the melt shaft to the middle cave: "+str(p.position))
	_expect(map.has_node("DarkMinerLeft") and map.has_node("DarkMinerRight") and
		before_drop-GameManager.player_hp <= 8,"land between the ambushers without a heavy hit")
	get_tree().current_scene = self
	map.free()
	SoundManager._release_all_audio_for_shutdown()
	await _frames(270)
	for failure in failures: push_error(failure)
	if failures.is_empty(): print("CONNECTED_PASS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

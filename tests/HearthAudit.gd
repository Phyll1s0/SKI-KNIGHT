extends "res://tests/SkiTraversalAudit.gd"

const Fate := preload("res://scripts/systems/SummitFate.gd")
const Cabin := preload("res://scenes/maps/IntroCabin.tscn")
const Bag := preload("res://scripts/systems/TrailPack.gd")
const Table := preload("res://scripts/systems/HomeTable.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const SKIN := "heroine_blonde_skin_unlocked"
var cabin
var rider


func _ready() -> void:
	_run.call_deferred()


func _enter() -> void:
	cabin = Cabin.instantiate()
	cabin.area_title = ""
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	rider = cabin._player
	await _frames(22)


func _leave() -> void:
	get_tree().current_scene = self
	cabin.queue_free()
	await _frames(4)


func _visit(x: int, thing: String, press := false) -> void:
	rider.travel_rescue_passage(Vector2(x,766))
	await _frames(20)
	var target = InteractionFocus.focused
	_expect(target != null and target.name == thing,"reach " + thing + " without opening another object")
	if press and target and target.name == thing:
		_press_interact()
		await _frames(6)
		_expect(not get_tree().paused and not SceneManager.is_world_input_blocked(), "free to leave " + thing)


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	var start := SaveSystem.capture_progress().duplicate(true)
	await _enter()
	_expect(not cabin.has_node("Supper"),"no endgame props at the start")
	var breakfast: Node = cabin.get_node("Breakfast")
	_expect(breakfast.get_child_count() == 2 and breakfast.get_child(0).position.x < cabin.get_node("PaperNote").position.x
		and breakfast.get_child(1).position.x > cabin.get_node("PaperNote").position.x,
		"the first letter sits between two steaming bowls without adding a prompt")
	_expect(cabin.get_node("HearthLamp").position.x == cabin.get_node("SavePointStart").position.x, "a lamp marks the hearth stop")
	await _leave()
	for id in ["boss1_defeated","boss2_defeated","boss3_defeated","final_boss_defeated",Fate.HOME]:
		GameManager.set_story_flag(id)
	const Relic := preload("res://scripts/systems/Heirloom.gd")
	GameManager.gold = 179
	_expect(not Relic.commission(Relic.BELLS[0]), "cannot overdraw the purse")
	GameManager.gold = 720
	for bell in Relic.BELLS:
		_expect(Relic.commission(bell) and not Relic.commission(bell), "each bell is paid for only once")
	_expect(GameManager.gold == 0 and Relic.next_bell().is_empty(), "commission set complete")
	for tier in range(1,4):
		if tier == 2:
			GameManager.set_story_flag(Fate.LIGHTS)
		elif tier == 3:
			GameManager.set_story_flag(Fate.CLEAR)
			GameManager.set_story_flag(Fate.NIGHT)
			# The previous build gave this page away at the gate.
			StoryLogManager.record_entry("home_negatives","第六张底片","门前的新雪道","山脚村庄","底片",false)
			StoryLogManager.record_entry("firelight_home","门开着","两盏灯","山脚村庄","归途",false)
			StoryLogManager.moon_song.restore([250,425,390,205])
		await _enter()
		_expect(cabin._chimes.size() == 3, "door bells remain separate from five stations")
		var table = cabin.get_node("Supper")
		_expect(cabin.has_node("HUD/Echo") and cabin.get_node("HUD/Echo").line.text == Table.WELCOME[tier],
			"one welcome appropriate to this ending")
		_expect(table.has_node("RollCall") == (tier >= 2) and table.has_node("Shutter") == (tier == 3),
			"only physical mementos of completed journeys appear")
		_expect(cabin.has_node("Background/Aurora") == (tier == 3),"the northern night waits for the ride home")
		_expect(not Bag.contents().has("north_scarf"),"no scarf before exposure")
		await _visit(832,"Mentor",true)
		var talk = cabin.get_node("HUD").dialogue
		_expect(talk.actor == table._mentor.host and talk.speaker.text == "师父"
				and talk.line.text == table.Reunion.SUPPER[tier].get_slice("\n",0), "one conversation per homecoming")
		await _visit(250,"TwoBowls",true)
		await _visit(318,"PaperNote")
		if tier >= 2:
			await _visit(700,"RollCall",true)
			_expect(table._bells.size() == 5,"five bells on the window")
		if tier == 3:
			await _test_camera()
			for volume in Fate.Book.VOLUMES:
				for id in volume.slots:
					if not StoryLogManager.is_read(id):
						StoryLogManager.record_entry(id,id,"灯火","山脚小屋","记录",false,false)
			_expect(table.has_node("Colophon"), "the last page binds at the table without a reload")
			var book := get_tree().get_first_node_in_group("story_log_ui") as StoryLog
			book.open_log("home_negatives")
			var letter := book._detail_body
			_expect(book._print.visible and letter.pages.size() == 1
					and letter.get_content_height() <= letter.size.y
					and book._print.position.y + book._print.size.y * book._print.scale.y < letter.position.y,
					"the sixth print and its caption share the final leaf")
			book.close_log()
		await _leave()
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(slot,true)
	await _enter()
	_expect(not cabin.has_node("HUD/Echo") and cabin._player._wrap != null,"save restores the scarf, not the greeting")
	await _leave()
	GameManager.set_story_flag(Fate.SCARF, false)
	GameManager.set_story_flag(Fate.SCARF)
	SaveSystem.select_slot(2)
	SaveSystem.apply_progress(start,false)
	await _enter()
	_expect(not cabin.has_node("Supper") and not Bag.contents().has("north_scarf") and not rider._wrap,
		"global medals unlock neither clothing nor postgame scenes in a new slot")
	_expect(cabin._chimes.is_empty(), "no commissioned bells in another slot")
	await _leave()
	for issue in failures: push_error("HEARTH: " + issue)
	if failures.is_empty(): print("HEARTH_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _test_camera() -> void:
	var order := StoryLogManager.read_order.duplicate()
	var bookmark := StoryLogManager.bookmark
	_expect(not Achievements.earned.has(Fate.PRINT), "an older negative is not a new medal")
	await _visit(570,"Shutter",true)
	var reunion = cabin.get_node("Supper/HearthReunion")
	var scarf = cabin.get_node("Supper/DoorScarf")
	_expect(reunion.busy() and not scarf.visible and GameManager.has_story_flag(Fate.PRINT),
			"the sixth plate is saved before she leaves the hearth")
	await _frames(74)
	_expect(scarf.visible and reunion.position.x > 1000 and not reunion.red_scarf, "the hand reaches the hook once")
	await _frames(140)
	_expect(not reunion.busy() and rider.get_node("Camera2D").position == Vector2.ZERO,
			"return control of the frame and conversation to the rider")
	var page := StoryLogManager.get_entry("home_negatives")
	_expect(page.body == Table.EXPOSURE and not page.has("origin") and StoryLogManager.bookmark == bookmark
		and StoryLogManager.read_order == order, "revise a legacy plate without moving the bookmark or page")
	_expect(Achievements.earned.has(Fate.PRINT) and Bag.contents().has("north_scarf"),"first shutter awards the garment and seal")
	# Some existing slots recorded the plate with a real village room.
	StoryLogManager.read_entries.home_negatives.origin = ["EndingVillage","lamplight"]
	StoryLogManager.revise_body("home_negatives","门前的新雪道")
	_press_interact()
	await _frames(66)
	_expect(scarf.position == Table.Reunion.HOOK and is_zero_approx(scarf.rotation),
		"another exposure leaves the scarf where it was")
	await _frames(134)
	_expect(StoryLogManager.get_entry("home_negatives").origin == ["EndingVillage","lamplight"]
		and StoryLogManager.get_entry("home_negatives").body == Table.EXPOSURE,"keep the old location when adding the last line")
	_expect(order == StoryLogManager.read_order and not GameManager.has_story_flag(Fate.SCARF),"repeat photos never auto-equip or duplicate")
	var rest := RestMenu.new()
	add_child(rest)
	GameManager.set_story_flag(SKIN)
	var strength := GameManager.player_attack
	var coins := GameManager.gold
	var hook: Sprite2D = cabin.get_node("Supper/DoorScarf")
	_expect(hook.visible, "the scarf starts on its hook")
	_expect(rest.toggle_scarf(false) and rider._wrap != null,"tie the new scarf")
	_expect(not hook.visible, "wearing the scarf empties the hook immediately")
	var own_wrap = rider._wrap
	rider.borrow_scarf(rider.global_position,1.0)
	rider.return_scarf()
	_expect(rider._wrap == own_wrap and not rider._borrowed_scarf,"a rematch leaves the chosen scarf alone")
	_expect(rest.toggle_cosmetic_skin(false) and rider._wrap and rider.sprite.texture.resource_path.ends_with("blonde_motion.webp"),
		"the hair palette and wool can coexist")
	_expect(rest.toggle_scarf(false) and not rider._wrap,"untie the scarf")
	_expect(hook.visible, "the scarf returns without reloading the cabin")
	rider.borrow_scarf(rider.global_position,1.0)
	_expect(not rider._wrap and not rider._borrowed_scarf,"a rematch respects a stowed scarf")
	_expect(rest.toggle_scarf() and GameManager.player_attack == strength and GameManager.gold == coins, "cosmetics do not change stats")
	for label in ["北岭红围巾","北岭红","轻装","留影","察看","翻开","细看","归途余韵"]:
		_expect(Ink.title_face(label) == Ink.BRUSH_FACE, "complete title type for " + label)
	rest.queue_free()

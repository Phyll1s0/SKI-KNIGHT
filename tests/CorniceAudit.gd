extends "res://tests/SkiTraversalAudit.gd"

const Book := preload("res://scripts/patrol/LuneBook.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Lip := preload("res://scripts/patrol/Cornice.gd")
const Landing := preload("res://scripts/patrol/WindLanding.gd")
const Player := preload("res://scenes/player/Player.tscn")
const BENDS := {"long_gaze": 3, "blue_rise": 3, "split_bark": 4}
const TAKEOFFS := {"early": -64, "tap": -64, "flick": -64, "wind": -380, "late": 306, "backjump": 560}

var book := Book.new()
var hill: Hill
var rider: CharacterBody2D
var lip: Lip
var way: float
var action: String
var health: int


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var cluster := book.routes.values().filter(func(room): return room.has("cornice"))
	_expect(cluster.size() == BENDS.size(), "only the outer peaks")
	for id: String in BENDS:
		await _descend(id)
		await _cross(id, "low")
		await _cross(id, "early")
	for move in ["coast", "late", "return", "backjump", "tap", "flick", "wind"]:
		await _cross("blue_rise", move)
	await _turn_over_gap()
	await _lens()
	for message in failures: push_error(message)
	if failures.is_empty(): print("CORNICE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# Use the actual survey, world offset, one-way decks, powder, wind and player.
# Only place the skier at the start; every subsequent contact comes from input.
func _start(id: String, approach: float) -> void:
	var room: Dictionary = book.routes[id]
	var bank: PackedVector2Array = room.cornice.shoulder
	way = signf(room.cornice.reach)
	var root := bank[-1 if way > 0 else 0]
	action = "move_right" if way * approach < 0 else "move_left"
	hill = Hill.new()
	hill.book = book
	hill.route = room
	hill.position = room.origin
	hill.ground = room.ground
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	hill._lowlands.append(room.ground)
	for deck in room.decks:
		hill._build_sill(deck)
	rider = Player.instantiate()
	Circuit.prepare_runner(rider)
	rider.position = Land.foot(room.ground, root.x + way * approach) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	_expect(rider.snow_contact._fixed == hill.shelves.size() and not hill.shelves.is_empty(),
			id + " the skier inherits every shelf prepared before arrival")
	hill._paint_bend(BENDS[id])
	Lip.build(hill)
	lip = hill.get_node("Cornice")
	health = rider.hp
	await _frames(6)
	_expect(lip.phase == Lip.Phase.REST and not lip._sheltered, id + " triggered on spawn")
	Input.action_press(action)
	if id == "long_gaze" and approach < 0:
		# The west-facing ledge is an optional hop onto the old rock shoulder.
		for frame in 150:
			if _along() >= -580: break
			await get_tree().physics_frame
		Input.action_press("jump")
		await _frames(18)
		Input.action_release("jump")


func _along() -> float:
	return (rider.position.x - lip.position.x) * way


func _finish(label: String) -> void:
	Input.action_release(action)
	Input.action_release("brake")
	Input.action_release("jump")
	_expect(rider.hp == health, label + " fall damage")
	hill.queue_free()
	await _frames(2)


func _descend(id: String) -> void:
	StoryLogManager.snow_notes.pages.clear()
	await _start(id, -925)
	for tick in 240:
		if _along() >= -26: break
		await get_tree().physics_frame
	_expect(lip.phase == Lip.Phase.REST and rider.is_on_floor(), id + " unstable shoulder")
	Input.action_release(action)
	Input.action_press("brake")
	var loaded := -1
	var bent := 0.0
	var released := -1
	for tick in 90:
		if lip.phase == Lip.Phase.BENDING:
			if loaded < 0:
				loaded = tick
				_expect(_along() > 0 and _along() < 14, id + " trigger must be at the seam")
			if rider.is_on_floor():
				bent = maxf(bent, rider.position.y + 24 - lip.position.y)
		elif lip.phase == Lip.Phase.DOWN:
			released = tick
			break
		await get_tree().physics_frame
	_expect(loaded >= 0 and abs(released - loaded - 36) <= 1, id + " release timing")
	_expect(bent > 9 and not lip._sheltered, id + " follow the bend before the note")
	var page: Dictionary = StoryLogManager.snow_notes.pages.get("cornice", {})
	_expect(page.get("site") == hill.route.name and page.get("events", []) == [], id + " at the lip")
	await _frames(42)
	var foot := Land.foot(hill.ground, rider.position.x)
	_expect(lip._sheltered and rider.is_on_floor() and absf(rider.position.y + 24 - foot.y) < 3,
			id + " missed lee landing")
	_expect(page.get("events", []) == ["shelter"], id + " shelter postscript")
	# Pass up through the missing shelf on the very tick it wants to reform.
	await _frames(43)
	Input.action_press("jump")
	await _frames(12)
	_expect(lip.phase == Lip.Phase.DOWN and rider.velocity.y < 0, id + " reset through skier")
	await _frames(21)
	Input.action_release("jump")
	_expect(lip.phase == Lip.Phase.REST and not rider.is_on_floor(), id + " trigger in flight")
	await _frames(27)
	_expect(lip.phase == Lip.Phase.BENDING and rider.is_on_floor(), id + " no second contact")
	await _frames(74)
	_expect(rider.is_on_floor() and absf(rider.position.y + 24 - foot.y) < 3, id + " failed repeat")
	await _finish(id + " lee")


func _cross(id: String, move: String) -> void:
	var returning := move in ["low", "return", "backjump"]
	var start := 750 if move == "low" else (1460 if returning else -925)
	await _start(id, start)
	var label := id + " " + move
	var jump := -1
	var hold := 3 if move == "tap" else 36
	var sprung := false
	var bent := false
	var high := false
	var finished := false
	for tick in 520:
		var along := _along()
		if (returning and along < -700) or (not returning and along > 1110):
			finished = true
			break
		if jump < 0 and TAKEOFFS.has(move):
			var target: float = TAKEOFFS[move]
			if (returning and along < target) or (not returning and along > target):
				if move == "flick":
					# A gamepad tap can fit between two physics steps on a slow display.
					for down in [true, false]:
						var button := InputEventJoypadButton.new()
						button.button_index = JOY_BUTTON_A
						button.pressed = down
						Input.parse_input_event(button)
					Input.flush_buffered_events()
				else:
					Input.action_press("jump")
				jump = tick
		if jump >= 0 and tick == jump + hold:
			Input.action_release("jump")
		if move == "flick" and jump >= 0 and tick == jump + 2:
			_expect(not rider.is_on_floor() and rider.velocity.y < -140 and rider.velocity.y > -340,
					"gamepad flick must remain a short jump")
		if rider.is_on_floor() and along > 500 and along < 730:
			high = high or Land.foot(hill.ground, rider.position.x).y - (rider.position.y + 24) > 42
		bent = bent or lip.phase != Lip.Phase.REST
		sprung = sprung or hill.activities.any(func(a): return a.kind == "spring" and a.obj._caught)
		await get_tree().physics_frame
	_expect(finished and not lip._sheltered, label + " blocked or false shelter")
	_expect(bent == (move in ["late", "coast", "return", "flick"]), label + " false or missed pressure")
	_expect(sprung == (id == "blue_rise" and move in ["early", "tap", "flick", "wind"]), label + " wrong wind")
	if id == "blue_rise" and not returning:
		_expect(high == (move in ["early", "wind"]), label + " wrong landing")
	await _finish(label)


# A full jump back from the flag, followed by a correction over the gap,
# used to miss both shoulders and fall 385 px into the lower lane.
func _turn_over_gap() -> void:
	await _start("blue_rise", 1460)
	for tick in 280:
		if _along() < 650: break
		await get_tree().physics_frame
	Input.action_press("jump")
	await _frames(5)
	Input.action_release(action)
	Input.action_press("move_right")
	await _frames(31)
	Input.action_release("jump")
	await _frames(9)
	Input.action_release("move_right")
	for tick in 60:
		if rider.is_on_floor(): break
		await get_tree().physics_frame
	_expect(rider.is_on_floor() and rider.position.y + 24 < lip.position.y,
			"the returning jump missed the upper snow")
	await _finish("return correction")


func _lens() -> void:
	var goggles := EquipmentManager.Slot.GOGGLES
	for view: String in ["bare", "old", "dark", "lit"]:
		var veil: Landing.Veil
		if view == "bare":
			EquipmentManager.unequip(goggles)
		elif view == "old":
			EquipmentManager.equip(goggles)
		else:
			EquipmentManager.equip(goggles, 2)
			veil = Landing.Veil.new()
			add_child(veil)
		await _start("blue_rise", -925)
		var camera: Camera2D = rider.get_node("Camera2D")
		camera.limit_left = int(hill.position.x)
		camera.limit_right = int(hill.position.x + hill.route.width)
		camera.limit_top = int(hill.position.y)
		camera.limit_bottom = int(hill.position.y + Land.HEIGHT)
		camera.reset_smoothing()
		camera.force_update_scroll()
		var spring: Node2D = hill.activities.filter(func(a): return a.kind == "spring")[0].obj
		# Survey order also includes the western return saddle. Identify the
		# actual receiver by its joint with the ground beyond the lip.
		var join := Land.foot(hill.route.ground, 11475)
		var banks: Array = hill.route.decks.filter(func(deck):
			return deck.surface[-1].is_equal_approx(join))
		_expect(banks.size() == 1, "blue flag crest must meet the surveyed hillside")
		if banks.size() != 1:
			await _finish("wind lens")
			return
		var crest: PackedVector2Array = banks[0].surface
		for frame in 180:
			if _along() > -64: break
			await get_tree().physics_frame
		# Several physics ticks can elapse without a single presentation.
		var frames: Array[int] = []
		var watch := func():
			if spring.get_children().any(func(n): return n is Landing and n.visible):
				frames.append(Engine.get_process_frames())
		get_tree().process_frame.connect(watch)
		Input.action_press("jump")
		var first := Vector2.INF
		for frame in 120:
			if veil:
				veil.follow(rider, 0.0, Vector2(265, 210) if view == "lit" else Vector2(42, 32), 12.0)
			await get_tree().physics_frame
			if frame == 35: Input.action_release("jump")
			if rider.is_on_floor() and frame > 1: break
			for child in spring.get_children():
				if not child is Landing or not child.visible: continue
				var at := hill.to_local(child.global_position)
				if not first.is_finite():
					first = at
					_expect(not child._in_sight(child.global_position + Vector2.DOWN * 11), "saw through the deck")
					_expect(not child._in_sight(child.global_position + Vector2.UP * 1800), "saw offscreen snow")
				_expect(at.x >= crest[0].x and at.x <= crest[-1].x and absf(at.y - Land.foot(crest, at.x).y) < 1,
						"glint must follow the high landing, not the powder or empty air")
				_expect(at.distance_to(rider.position) < EquipmentManager.reading_range(), "outside the lens")
		get_tree().process_frame.disconnect(watch)
		_expect(rider.is_on_floor() and rider.position.x > crest[0].x, "ski onto the far bank")
		var expected: bool = view in ["old", "lit"]
		_expect(first.is_finite() == expected and (frames.size() > 0) == expected, "landing glint: " + view)
		if first.is_finite():
			print("WIND_LANDING ", view, " ", first, " -> ", rider.position, " frames=", frames.size())
			_expect(absf(first.x - rider.position.x) < 20, "reflection missed touchdown: %s -> %s" % [first, rider.position])
		_expect(not spring.get_children().any(func(n): return n is Landing and n.visible), "glint past touchdown")
		if veil: veil.free()
		await _finish("wind lens")

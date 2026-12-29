extends "res://tests/SkiTraversalAudit.gd"

const Pass := preload("res://scripts/patrol/PassBook.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Wind := preload("res://scripts/patrol/TrailWake.gd")
const District := preload("res://scripts/patrol/SnowDistricts.gd")
var arches := 0
var splits := 0
var rider: CharacterBody2D


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	for map in ["WindAbbey", "MoonTraverse"]:
		var world = load("res://scenes/maps/" + map + ".tscn").instantiate()
		get_tree().root.add_child(world)
		get_tree().current_scene = world
		rider = world.get_node("Player")
		await _frames(5)
		for room in world.book.routes.values():
			if District.terrain(room.id) != District.WIND:
				continue
			for bend in room.sections:
				if not bend.has("bridge"):
					continue
				var broken: bool = bend.act == Pass.TRAVERSE
				if not broken and (bend.shape != Land.TROUGH or bend.act not in [Pass.BRIDGE, Pass.OVERLOOK]):
					continue
				rider.travel_rescue_passage(room.origin + Vector2(300, Land.LINE - 24))
				world._refresh_room_membership()
				await _frames(4)
				for way in [-1, 1]:
					await _ride(world.active, bend.bridge, broken, way)
				if broken: splits += 1
				else: arches += 1
		get_tree().current_scene = self
		world.free()
		await _frames(2)
	print("WIND_ARCHES ", arches, " splits=", splits)
	_expect(arches >= 3 and splits >= 9, "wind routes")
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("WIND_BRIDGE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _ride(hill: Node2D, deck: PackedVector2Array, broken: bool, way: int) -> void:
	var lip := deck[2 if way > 0 else 3] if broken else deck[0 if way > 0 else -1]
	var marker: Wind
	var label: String = "%s %d: " % [hill.route.id, way]
	for node in hill.get_children():
		if node is Wind and node.kind == Wind.SPRING and node.way == way and absf(node.position.x - lip.x) < 200:
			marker = node
	if not marker:
		failures.append(label + "unmarked takeoff")
		return
	var x := marker.position.x
	var action := "move_right" if way > 0 else "move_left"
	for high in [true, false]:
		var bank: PackedVector2Array = deck if high and broken else hill.ground
		var start := Land.foot(bank, x - way * 235.0)
		rider.travel_rescue_passage(hill.to_global(start) + Vector2.UP * 25)
		await _frames(8)
		var health: int = rider.hp
		Input.action_press(action)
		for tick in 140:
			if (hill.to_local(rider.global_position).x - x) * way >= 0:
				break
			await _frames(1)
		var at := hill.to_local(rider.global_position)
		_expect(rider.is_on_floor() and absf(at.x - x) < 14, label + "approach " + str(at))
		# Stay low under a continuous arch. Below a broken bridge, mirror
		# the upper launch input: the gust must not reach the valley floor.
		if high or broken:
			Input.action_press("jump")
		var caught := false
		for tick in 110:
			await _frames(1)
			caught = caught or marker._caught
			if tick == 33: Input.action_release("jump")
			if tick >= (5 if high or broken else 44) and rider.is_on_floor(): break
		Input.action_release("jump")
		Input.action_release(action)
		var end := hill.to_local(rider.global_position)
		_expect(high == caught, label + "wrong floor for the gust: " + str(at))
		if high:
			var target := deck[3 if way > 0 else 2] if broken else lip
			_expect((end.x - target.x) * way > 0 and absf(Land.foot(deck, end.x).y - end.y - 24) < 7,
					label + "missed the far bank " + str(end))
		_expect(rider.is_on_floor() and rider.hp == health, label + "unsafe landing " + str(end))

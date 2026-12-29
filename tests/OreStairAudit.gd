extends "res://tests/FirstAscentAudit.gd"

const Stair := preload("res://scripts/patrol/OreStair.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Mine := preload("res://scenes/maps/ChimeFault.tscn")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	# Set up each prior state on its own hillside, then use the real tow line.
	for approach in ["unstamped", "west", "east"]:
		var has_tally: bool = approach != "unstamped"
		GameManager.set_story_flag(Stair.TARE, false)
		GameManager.set_story_flag("cart_chain")
		GameManager.set_story_flag("ore_tally", has_tally)
		var world := await _vault()
		var trip := preload("res://tests/PatrolRider.gd").new()
		trip.attach(self, false)
		var chart = world.get_node("HUD/Minimap")._survey
		var before: int = chart.runs.blue_log.size()
		_expect(not world.active.gates.bone_scale.visible, "no door under the chain")
		if approach == "east":
			await trip.coast(10950)
			_expect(not GameManager.has_story_flag(Stair.TARE) and chart.runs.blue_log.size() == before,
					"a registered cart cannot be weighed on the fly")
		await trip.coast(10300 if approach == "east" else 10530)
		await _frames(42)
		var scale = world.active.get_node("TarePlate")
		_expect(scale.load_share == 1.0, "the pans move even before the tally")
		_expect((scale.balance == 1.0) == has_tally, "requires the registered wagon")
		if has_tally:
			_expect(GameManager.has_story_flag(Stair.TARE) and world.active.gates.bone_scale.visible,
					"full wagon releases the trays")
			await _frames(42)
			_expect(chart.runs.blue_log.size() == before + 3, "only settled trays on the chart")
			await trip.coast(Stair.STEPS[0].x)
			await _hop(KEY_S, 26)
			await trip.coast(Stair.STEPS[0].x)
			for i in Stair.STEPS.size():
				var tray: Vector2 = Stair.STEPS[i]
				if i > 0:
					await trip.coast(Stair.STEPS[i - 1].x + 71)
					await trip._land(tray.x)
				var foot: Vector2 = world.active.to_local(rider.global_position) + Vector2.DOWN * 24
				_expect(foot.distance_to(tray) < 26, "tray %d actual %s" % [i, foot])
			await trip.coast(11456)
			await trip._land(11675)
			await trip.door("bone_scale")
			if not trip.failed:
				_expect(world.active.route.id == "bone_scale" and rider.position.x < 1900,
						"cross before the guard, not beyond")
				_expect(not GameManager.has_story_flag("weight_out"), "unload still required")
		else:
			_expect(not GameManager.has_story_flag(Stair.TARE), "untallied cargo must continue below")
		_hold([])
		get_tree().current_scene = self
		world.queue_free()
		await _frames(6)
	# A legacy character has no remaining cart, only a signed receipt.
	GameManager.set_story_flag(Stair.TARE, false)
	GameManager.set_story_flag("ore_shift")
	var old := await _vault()
	_expect(old.active.route.get("stair_ready", false) and old.active.gates.bone_scale.visible
			and old.active.get_node("TarePlate").balance == 1,
			"honour a wagon unloaded before these steps existed")
	get_tree().current_scene = self
	old.queue_free()
	await _frames(110)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("ORE_STAIR_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _vault() -> Node:
	var world := Mine.instantiate()
	world.area_title = ""
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	var ledger: Dictionary = world.book.routes.blue_log
	rider.travel_rescue_passage(ledger.origin + Land.foot(ledger.ground, 10090) + Vector2.UP * 25)
	world._refresh_room_membership()
	await _frames(12)
	return world

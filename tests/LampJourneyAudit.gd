extends "res://tests/HomecomingAudit.gd"

# A fresh save all the way home. No progress grants or script movements.
# The early mail, canal and wind runs can leave all three sentries alive.
func _ride_patrol(scene: String, entry_x := 0) -> bool:
	if scene not in ["ForestPost", "RimeWorks", "WindAbbey"]:
		return await super._ride_patrol(scene, entry_x)
	var destination := "GlacierMaze"
	if entry_x > 0:
		destination = str(rider.get_parent().name)
		await _stop_at(entry_x)
		await _tap(KEY_F)
	if not await _arrive(scene): return false
	var travel := preload("res://tests/LampRider.gd").new()
	travel.attach(self, false)
	match scene:
		"ForestPost": await travel.pine()
		"RimeWorks": await travel.rime()
		"WindAbbey": await travel.abbey()
	if travel.failed:
		_fail("blocked in " + scene)
		return false
	_expect(travel.map.active.gates.east.mouth.leads_uphill, "the last lamp is lit in " + scene)
	await travel.door("east")
	if not await _arrive(destination): return false
	_expect(GameManager.has_story_flag(scene.to_snake_case() + "_passed"), "passed " + scene)
	return true


func _approach_glacier() -> bool:
	if not await _cross_pass("GlacierMaze", LOW_ROAD_JUMPS): return false
	await _rest(250)
	await _stop_at(5195)
	var case = rider.get_parent().get_node("EastCirque/Matches")
	if InteractionFocus.focused != case:
		_fail("the low road cannot reach the red tent")
		return false
	_hold([KEY_F])
	await _frames(66)
	_hold([])
	await _frames(12)
	_expect(GameManager.has_story_flag("cirque_matches"), "matches without the patrol clasp")
	_expect(not GameManager.has_story_flag(preload("res://scripts/systems/TrailRelics.gd").CLASP_FLAG),
			"the patrol keeps its clasp")
	_expect(not GameManager.has_story_flag("glacier_weighbridge_lowered"), "the road under the tower is independent")
	return true


func _lower_cirque() -> String:
	# This rider goes straight from the bivouac to the balloon. The east
	# climb below the ledge belongs to the longer patrol-gallery loop.
	return "cirque_bivouac"


func _balloon() -> void:
	await _rest(5390)
	await _ride_balloon()
	_expect(GameManager.is_room_discovered(rider.get_parent().scene_file_path, "cirque_chimney"),
			"the wind shaft is the way up from the valley")


func _run() -> void:
	await super._run()
	if failures.is_empty(): print("LAMP_JOURNEY_AUDIT_OK")

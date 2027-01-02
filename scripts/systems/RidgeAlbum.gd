extends RefCounted

# Three ski photographs on the drying line. They are not glass negatives:
# taking another never edits a letter, an ending or an achievement.
const STOPS := ["dawn_scope", "shadow_cup", "brass_ridge"]
const CELLS := 12 * 7
const REELS := ["reel_dawn_scope", "reel_shadow_cup", "reel_brass_ridge"]
const WINDOWS := ["star_dawn_scope", "star_shadow_cup", "star_brass_ridge"]
const WIND := "moon_runner_wind"
const CHIMES := ["west_shutter_bells", "east_shutter_bells"]
var pictures: Dictionary = {}
# The portrait stays in its own viewer. It cannot substitute for any of
# the three pictures on the line, even in a partially developed album.
var portrait: Dictionary = {}


static func lit() -> bool:
	for key in REELS:
		if not GameManager.has_story_flag(key):
			return false
	return true


func write_lights(flags: Dictionary) -> void:
	for key in REELS + WINDOWS + [WIND] + CHIMES:
		if GameManager.has_story_flag(key):
			flags[key] = true


func write_pictures(journal: Dictionary) -> void:
	if not pictures.is_empty():
		journal.ridge_album = pictures.duplicate(true)
	if not portrait.is_empty():
		journal.ridge_portrait = portrait.duplicate(true)


func expose(room: String, actor: CharacterBody2D, friend: bool, swing := -1) -> void:
	pictures[room] = pose(actor, friend, swing)


static func pose(actor: CharacterBody2D, friend: bool, swing := -1) -> Dictionary:
	var sprite: Sprite2D = actor.sprite
	return {
		"frame":swing if swing >= 0 else sprite.frame, "left":sprite.flip_h, "air":not actor.is_on_floor(),
		"dawn":sprite.texture.resource_path == preload("res://scripts/player/RiderVisuals.gd").DAWN,
		"friend":friend, "cut":swing >= 0 or (actor._is_attacking and actor.attack_area.monitoring)
	}


func restore(raw: Variant, print_data: Variant = null) -> void:
	pictures.clear()
	portrait = _read_cell(print_data)
	if not raw is Dictionary:
		return
	for site in STOPS:
		var cell := _read_cell(raw.get(site))
		if not cell.is_empty():
			pictures[site] = cell


func _read_cell(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var f: Variant = data.get("frame")
	if not (f is int or f is float) or not is_finite(f) or f < 0 or f >= CELLS or f != int(f):
		return {}
	var cell := {"frame":int(f)}
	for key in ["left", "dawn", "air", "friend", "cut"]:
		cell[key] = data.get(key) is bool and data[key]
	return cell

extends RefCounted

# Three ski photographs on the drying line. They are not glass negatives:
# taking another never edits a letter, an ending or an achievement.
const STOPS := ["dawn_scope", "shadow_cup", "brass_ridge"]
const CELLS := 12 * 7
const REELS := ["reel_dawn_scope", "reel_shadow_cup", "reel_brass_ridge"]
const WINDOWS := ["star_dawn_scope", "star_shadow_cup", "star_brass_ridge"]
const WIND := "moon_runner_wind"
var pictures: Dictionary = {}


static func lit() -> bool:
	for key in REELS:
		if not GameManager.has_story_flag(key):
			return false
	return true


func write_lights(flags: Dictionary) -> void:
	for key in REELS + WINDOWS + [WIND]:
		if GameManager.has_story_flag(key):
			flags[key] = true


func expose(room: String, actor: CharacterBody2D, friend: bool, swing := -1) -> void:
	var sprite: Sprite2D = actor.sprite
	pictures[room] = {
		"frame":swing if swing >= 0 else sprite.frame, "left":sprite.flip_h, "air":not actor.is_on_floor(),
		"dawn":sprite.texture.resource_path == preload("res://scripts/player/RiderVisuals.gd").DAWN,
		"friend":friend, "cut":swing >= 0 or (actor._is_attacking and actor.attack_area.monitoring)
	}


func restore(raw: Variant) -> void:
	pictures.clear()
	if not raw is Dictionary:
		return
	for site in STOPS:
		var pose: Variant = raw.get(site)
		if not pose is Dictionary:
			continue
		var f: Variant = pose.get("frame")
		if not (f is int or f is float) or not is_finite(f) or f < 0 or f >= CELLS or f != int(f):
			continue
		var cell := {"frame":int(f)}
		for key in ["left", "dawn", "air", "friend", "cut"]:
			cell[key] = pose.get(key) is bool and pose[key]
		pictures[site] = cell

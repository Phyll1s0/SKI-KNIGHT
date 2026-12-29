extends Node2D

signal severed
signal struck(force: int)

const Art := preload("res://scripts/patrol/FrozenFerryArt.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const LIGHT := 3
const THICK := 5
const OLD := 6

var remaining: int
var _rider: CharacterBody2D
var _latched := false
var _rope: Sprite2D


# The caller owns the supporting post and decides what the knot releases.
# The target is the centre of the orange coil in parent-local coordinates.
static func tie(parent: Node2D, rider: CharacterBody2D, target: Vector2, strength := THICK) -> Node2D:
	var knot := new()
	knot.name = "FrostKnot"
	knot.position = target
	knot.remaining = strength
	knot._rider = rider
	knot.process_physics_priority = rider.process_physics_priority + 1
	knot._rope = Art.piece(knot, Art.KNOT, Vector2.ZERO, 30 + strength * 1.5, 0, Vector2(0.5, 0.42))
	parent.add_child(knot, true)
	return knot


static func cut_force(rider: CharacterBody2D) -> int:
	var sliding: bool = rider.is_on_floor() and rider.velocity.x * rider._strike_facing > 0 and (
			rider.get_snowflow_ratio() >= SnowOathManager.get_snowflow_tier_one_ratio())
	return 2 + EquipmentManager.refit_rank(EquipmentManager.Slot.SWORD) + int(sliding)


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	if not _rider._is_attacking:
		_latched = false
		return
	if _latched or _rider._is_dead or _rider.is_traversing_depth() or _rider._hurt_control_timer > 0:
		return
	if _rider._strike_facing * (global_position.x - _rider.global_position.x) < 0:
		return
	if not Blade.cut_reaches(_rider, global_position, Vector2(14, 12)):
		return
	_latched = true
	var force := cut_force(_rider)
	remaining = maxi(0, remaining - force)
	SoundManager.play_ice_strike()
	Art.splinters(self, Vector2.ZERO, 32)
	struck.emit(force)
	var snap := _rope.create_tween().set_trans(Tween.TRANS_QUAD)
	if remaining:
		_rope.self_modulate = Color(1.4, 1.6, 1.7)
		snap.tween_property(_rope, "rotation", _rider._strike_facing * 0.45, 0.07)
		snap.tween_property(_rope, "rotation", -0.19, 0.12)
		snap.parallel().tween_property(_rope, "self_modulate", Color("#d39e84"), 0.18)
		return
	set_physics_process(false)
	snap.tween_property(_rope, "position", Vector2(_rider._strike_facing * 24, 28), 0.29)
	snap.parallel().tween_property(_rope, "rotation", _rider._strike_facing * 1.97, 0.29)
	snap.parallel().tween_property(_rope, "modulate:a", 0.0, 0.18).set_delay(0.13)
	severed.emit()

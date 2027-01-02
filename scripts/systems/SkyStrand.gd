extends "res://scripts/patrol/WindTrain.gd"

# The first kite lands on the sun bridge even without the ring. The
# second is a reward for threading a sun here or back at the abbey.
# Its low line lets go over the crane. Trim up through the sun to
# carry the same arc all the way to the keeper's ledge.
var called := false
var _long := false
var _reach := 0.0


static func rig_valley(run: Node2D, section: int, plan: Array):
	var line := new()
	line.name = "SunLine" if section == 5 else "SwallowLine"
	line._rider = run.rider
	line._long = section == 5
	line._close = true
	line._catch_width = 184.0
	line.process_physics_priority = run.rider.process_physics_priority + 2
	line.z_index = -1
	run.add_child(line)
	var shelf := run.get_node("Landing%d" % section)
	line._string(shelf.transform * shelf.profile, plan)
	line.hide()
	return line


func ready_to_fly() -> bool:
	return not _long or called or GameManager.has_story_flag(SUN)


func _physics_process(dt: float) -> void:
	if not get_parent()._inside or not ready_to_fly():
		if _held: _drop()
		_last = Vector2.INF
		_reach = 0.0
		hide()
		return
	super(dt)


func _pull(foot: Vector2, t: float, dt: float) -> void:
	if _long and not _hit and t >= 0.346:
		_drop()
		return
	super(foot, t, dt)

# The tether sweeps towards the skier on approach. This keeps the
# actual loop within reach, including on a fast jump past the spool.
func _loose(dt: float) -> void:
	super(dt)
	if _free > 0:
		# Clear the outgoing tail before the next kite comes into view.
		if not _long: _dragon.modulate.a *= smoothstep(0.45, 0.91, _free)
		return
	var gap := to_local(_rider.global_position).x - _spool.x
	var lean := clampf(gap * 0.77, -88, 109) * (1.0 - smoothstep(164.0, 240.0, absf(gap)))
	_reach = move_toward(_reach, lean - (_loop.x - _spool.x) * 0.7, dt * 537)
	_loop.x += _reach
	_dragon.position.x += _reach

extends "res://tests/GrandTourAudit.gd"

# Start a blank slot and reach the mailbag with the ordinary jump.
# The optional short jump must land on a different, recoverable floor.
func _run() -> void:
	pad = OS.get_cmdline_user_args().has("controller")
	var short := OS.get_cmdline_user_args().has("short")
	if not await _start_journey():
		return
	TrailOptions.values.input_hints = true
	if not await _to_courier():
		return
	await _stop_at(4300)
	var hp := GameManager.player_hp
	var bridge = rider.get_parent().get_node("PostViaduct")
	await _slide(4670)
	await _hop(KEY_D, 32)
	await _slide(5120)
	_expect(bridge.on_walk(rider.position + Vector2.DOWN * 24) and rider.is_on_floor(),
			"land on the walk from the courier")
	_expect(InteractionFocus.caption.text.contains("邮灯"), "warn before the launch")
	await _slide(5440)
	await _hop(KEY_D, 10 if short else 32)
	await _stop_at(6150)
	if short:
		_expect(bridge.on_brace(rider.position + Vector2.DOWN * 24) and rider.is_on_floor(),
				"bow catches a short jump")
		_hold([KEY_SPACE])
		await _frames(32)
		_hold([])
		await _frames(45)
	_expect(rider.is_on_floor() and rider.position.y < 331 and hp == GameManager.player_hp,
			"upper deck with no damage")
	if failures.is_empty():
		await _stop_at(6478)
		await _hop(KEY_D, 22)
		await _carry_mailbag()
	_hold([])
	await _frames(10)
	_check_device()
	if failures.is_empty():
		print("MAIL_WALK_AUDIT_OK short=", short, " controller=", pad)
	else:
		push_error("; ".join(failures))
	get_tree().quit(0 if failures.is_empty() else 1)

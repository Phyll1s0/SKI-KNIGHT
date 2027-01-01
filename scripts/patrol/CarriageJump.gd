extends RefCounted

# Keep speed relative to the open carriage while the wheels move below
# a jump. A deliberate lean can still cross to a different roof or leave.
var aloft := false
var _carry := 0.0


func check_seam(rider: CharacterBody2D, roof: Node2D, width: float) -> void:
	if rider.is_on_floor() or rider.velocity.y < 0.0:
		return
	# A descending one-way car can leave a subpixel seam under a braked
	# ski. Retry on that roof alone, never in the gap between two cars.
	var tip := roof.to_local(rider.global_position + Vector2.DOWN * 24)
	if absf(tip.y) >= 3 or absf(tip.x) >= width * 0.5:
		return
	var skin := rider.safe_margin
	var snap := rider.floor_snap_length
	rider.safe_margin = 0.18
	rider.floor_snap_length = 3
	rider.apply_floor_snap()
	rider.safe_margin = skin
	rider.floor_snap_length = snap
	if rider.is_on_floor():
		rider.velocity.x -= _carry
		rider.velocity.y = 0


func follow(rider: CharacterBody2D, wind: float, same_run: bool, departed: bool, aboard: bool) -> void:
	if not same_run or rider.is_on_floor():
		if aloft and aboard:
			rider.velocity.x -= _carry
		aloft = false
	elif departed and rider.snow_takeoff:
		var aim := Input.get_axis("move_left", "move_right")
		aloft = true
		var push: float = rider._wind_launch.x if rider._wind_foot.is_finite() else 0.0
		if absf(push) < 218.0 and aim != 0.0:
			push = aim * 218.0
		rider.velocity.x = wind + push
		rider._wind_foot = Vector2.INF
	elif aloft:
		rider.velocity.x += wind - _carry
	if aloft:
		rider.air_drift = wind
	_carry = wind

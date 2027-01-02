extends "res://tests/RidgeRide.gd"

const Pine := preload("res://scripts/patrol/PineFall.gd")
const Post := preload("res://scripts/patrol/NutPost.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ForestPost")
	for key in Post.POSTS:
		SaveSystem.apply_progress(initial, true)
		var way: int = Post.POSTS[key]
		var tree: Array = Pine.PINES[key][0]
		await _arrive(key, tree[0] - way * 61)
		var post: Post = _map.active.get_node("NutPost")
		_expect(not post._ready_basket and not post._own, key + " empty basket")
		_rider.face_passage_exit(way < 0)
		_expect(SaveSystem.save(), "camp before cutting")
		var gold := GameManager.gold
		GameManager.gold += 11
		if tree[1] > 90:
			Input.action_press("jump")
			await _frames(13)
		Input.action_press("attack")
		await _frames(7)
		_release()
		await _coast(post.position.x - 82 * way)
		_expect(post._ready_basket and not post._own and _on(_room.ground),
				key + " the rolling cone reaches the bowl before the skis")
		await _rise(post, way)
		var slot := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(post._own and slot.story_flags.get(post._mark, false) and slot.gold == gold,
				key + " save the meal without banking unsaved coins")
		for sign_x in [-1, 1]:
			await _on_snow(_room.ground, post.position.x + 122 * sign_x)
			_rider.velocity.x = 575 * sign_x
			await _rise(post, sign_x)
		await _arrive("white_mail", 590)
		SaveSystem.apply_progress(slot, true)
		await _arrive(key, tree[0])
		post = _map.active.get_node("NutPost")
		_expect(post._own and post._ready_basket and post._wax.bed == post._line,
				key + " restore resin only on the bridge")
		await _arrive("white_mail", 590)
	await _other_end(initial)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("NUT_POST_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _rise(post: Post, way: int) -> void:
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(3)
	_expect(post._age >= 0 and not _rider.is_on_floor(), "push off with the basket")
	Input.action_release("jump")
	var landed := false
	for i in 123:
		await get_tree().physics_frame
		if _on(post._line):
			landed = true
			break
	_release()
	_expect(landed and GameManager.player_hp == GameManager.player_max_hp, "clear the short side of " + post._mark)
	await _frames(44)


func _other_end(initial: Dictionary) -> void:
	SaveSystem.apply_progress(initial, true)
	await _arrive("frost_hand", 8200)
	var post: Post = _map.active.get_node("NutPost")
	await _on_snow(_room.ground, post.position.x)
	Input.action_press("brake")
	await _frames(14)
	_expect(not post._ready_basket and post._age < 0, "no help before the first gift")
	SnowOathManager.unlock_oath("pine_spur", false)
	_expect(SnowOathManager.set_loadout(["pine_spur"]), "wear the spur")
	await _frames(10)
	_expect(post._ready_basket and not post._own, "the spur can call for a cone from below")
	await _on_snow(post._line, post.position.x + 225)
	await _coast(post.position.x + 69, true)
	_expect(post._own and _on(post._line), "braking on the high tread does not launch the skier")
	await _arrive("sun_tree", 4000)
	post = _map.active.get_node("NutPost")
	_expect(post._ready_basket and not post._own and not post._wax, "borrow a spare, not the other hill's track")

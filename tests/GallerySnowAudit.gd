extends "res://tests/FirstAscentAudit.gd"

const Patch := preload("res://scripts/patrol/SnowPatch.gd")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		_fail("GallerySnowAudit requires a fresh disposable profile")
		return
	for chapter in ["TestMap", "GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]:
		var map: Node2D = load("res://scenes/maps/%s.tscn" % chapter).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		rider = map.get_node("Player")
		await _frames(8)
		match chapter:
			"TestMap":
				await _basin(map, Patch.POWDER, 570, 1210)
				await _clock(map.get_node("LastPost"))
			"GlacierMaze":
				await _basin(map, Patch.ICE, 800, 1440)
				await _sled(map)
			"BlizzardHighlands":
				await _basin(map, Patch.SCREE, 700, 1360)
			"IceCave":
				await _basin(map, Patch.ICE, 370, 935)
			"SnowyPeak":
				await _basin(map, Patch.ICE, 420, 1480)
		_hold([])
		get_tree().current_scene = self
		map.free()
		await _frames(2)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("GALLERY_SNOW_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _field(host: Node2D, kind: int, west: int, east: int, deck := false) -> void:
	var patch := rider._underfoot() as Patch
	var at := str(host.name, " at ", rider.global_position)
	_expect(patch != null and patch.get_parent() == host and patch.kind == kind and patch.runout == deck
			and rider.snow_contact.surface == kind, "ski the intended level: " + at)
	if patch == null: return
	_expect(patch.position.x - patch.half_width == west and patch.position.x + patch.half_width == east,
			"one continuous field between the snow approaches: " + at)
	_expect(patch.z_index == host.get_node("ExposedMountainside").z_index + 1
			and patch.z_index < rider.z_index, "visible between the mountain and the skier: " + at)


# BackMountainAudit takes the upper route. Stay below the keepsakes here,
# including the reversed entry in the lee gallery.
func _basin(map: Node2D, kind: int, west: int, east: int) -> void:
	var hall := map.get_node("RescuePassage")
	var rear := hall.get_node("BackMountain") as Node2D
	var rock: ShaderMaterial = rear.get_node("ExposedMountainside").material
	var layer: Vector4 = rock.get_shader_parameter("district")
	_expect(roundi(layer.x + layer.y * 2.0) == kind, "gallery bed differs from the contact in " + str(map.name))
	var mouth := hall.get_node("DeepMouth") as Area2D
	rider.travel_rescue_passage(mouth.global_position + Vector2.UP * 25)
	_hold([KEY_S])
	await _frames(12)
	_expect(InteractionFocus.focused == mouth, "enter the gallery from " + str(map.name))
	await _tap(KEY_F)
	await _frames(42)
	var hp := GameManager.player_hp
	var middle := roundi(rear.global_position.x + (west + east) * 0.5)
	for door: Area2D in [hall.get_node("RearExit"), hall.get_node("RearEntry")]:
		var way := KEY_D if door.global_position.x > middle else KEY_A
		var approach := middle
		if rear.station == "crown":
			approach += -365 if way == KEY_D else 365
		await _carry(way, approach)
		_field(rear, kind, west, east)
		if rear.station == "crown":
			await _pass_skater(map.get_node("HighDancer"), way, middle)
		await _stop_at(roundi(door.global_position.x))
		_expect(InteractionFocus.focused == door and rider.is_on_floor() and rider._underfoot() == null
				and GameManager.player_hp == hp, "brake on snow at " + str(map.name, "/", door.name, ": ", rider.position))
	_expect(not GameManager.is_room_discovered(map.scene_file_path, "rescue_%s_back_ledge" % rear.station),
			"the low crossing stays below the keepsake in " + str(map.name))
	await _tap(KEY_F)
	await _frames(42)
	_expect(GameManager.current_room_id == "rescue_%s_hall" % rear.station, "return through the gallery mouth")


# Cut across the leading edge on the way out; clear the patrol unarmed on the
# way back. A full jump would ride up onto the other floor and reveal the cache.
func _pass_skater(skater: Node2D, way: Key, middle: int) -> void:
	var strike := way == KEY_D
	var dir := 1 if strike else -1
	var before: int = skater.hp
	for frame in 120:
		var distance := (skater.global_position.x - rider.global_position.x) * dir
		if distance <= 125:
			_hold([way, KEY_SPACE])
			await _frames(7)
			_hold([way])
			break
		if strike and distance < 185:
			_hold([way, KEY_J])
		await _frames(1)
	await _carry(way, middle + dir * 375)
	_expect(skater.hp < before if strike else skater.hp == before, "slash out, hop back across the blue basin")


func _clock(post: Node2D) -> void:
	# Start one span east on Reversal and take the westbound jump.
	rider.travel_rescue_passage(post.to_global(Vector2(2580, 1196)))
	await _stop_at(2680)
	await _carry(KEY_A, 2130)
	await _hop(KEY_A, 34)
	await _carry(KEY_A, 1298)
	_field(post, Patch.TRACK, 950, 1550, true)
	await _stop_at(470)
	_expect(rider._underfoot() == null, "snow at the foot of the clock sling")
	for tick in 520:
		if rider.is_on_floor() and rider.position.y < -17310: break
		await _frames(1)
	_expect(rider.is_on_floor() and rider.position.y < -17310, "the clock sling takes the rider to the eaves")


func _sled(map: Node2D) -> void:
	var haul := map.get_node("HaulGallery") as Node2D
	_gallery_feet(haul)
	var hatch := haul.get_node("SledHatchReturn") as Area2D
	rider.travel_rescue_passage(hatch.global_position + Vector2.UP * 25)
	await _frames(12)
	var chart = map.get_node("HUD/Minimap")._survey
	await _stop_at(3778)
	_expect(not GameManager.is_room_discovered(map.scene_file_path, haul.TRESTLE)
			and chart.inked_runs(map.scene_file_path, haul.TRESTLE).is_empty(),
			"skiing under the timber cannot reveal the suspended road")
	for x in [535, 660, 790]:
		var snow: Vector2 = haul.to_global(haul._foot(haul.ground, x))
		_expect(chart.room_at(snow) == haul.BASIN and chart.room_at(snow + Vector2.UP * 24) == haul.BASIN,
				"the skis and rider stay together in the lower rut")
	rider.travel_rescue_passage(hatch.global_position + Vector2.UP * 25)
	await _frames(12)
	await _carry(KEY_D, 439)
	await _hop(KEY_D, 30)
	await _stop_at(960)
	_field(haul, Patch.TRACK, 780, 1410, true)
	_expect(GameManager.current_room_id == haul.TRESTLE
			and GameManager.chart_has_room(map.scene_file_path, haul.TRESTLE),
			"the jump onto the runners charts the upper road")
	await _stop_at(1670)
	_expect(rider._underfoot() == null, "snow before the jump to the inscription")
	await _carry(KEY_D, 1755)
	await _hop(KEY_D, 32)
	await _stop_at(2268)
	_expect(InteractionFocus.focused == map.get_node("StorySteleDeepLock"), "land at the inscription above the ice")
	await _carry(KEY_A, 2030)
	await _hop(KEY_A, 32)
	await _stop_at(1200)
	_field(haul, Patch.TRACK, 780, 1410, true)
	await _stop_at(roundi(hatch.global_position.x))
	_expect(InteractionFocus.focused == hatch, "the west drop returns to the hatch")


# A short step takes a single upright. The wider ice and timber spans
# need both feet (and the middle foot of the two-bay vault) on snow.
func _gallery_feet(haul) -> void:
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var banks: Array = [haul.ground]
	for face: CollisionPolygon2D in haul.find_children("*", "CollisionPolygon2D", true, false):
		if face.one_way_collision:
			banks.append(face.polygon.slice(0, 2))
	var posts := 0
	var bays := 0
	for arch in haul.get_children():
		var points: PackedVector2Array
		var columns: Array[float]
		var offset := 10.0
		if arch is Polygon2D and arch.texture == Span.PIERS:
			points = arch.polygon
			columns = [0.5]
			offset = 15
			posts += 1
		elif arch is MeshInstance2D and arch.material is ShaderMaterial \
				and arch.material.shader == preload("res://scripts/effects/Underpass.gdshader"):
			points = arch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			columns = [0.08, 0.92]
			if arch.texture == Span.VAULTS:
				columns.append(0.5)
			bays += 1
		else:
			continue
		for column: float in columns:
			var toe := points[4 * roundi((points.size() / 4.0 - 1.0) * column) + 3]
			var seated := banks.any(func(line):
				return toe.x >= line[0].x and toe.x <= line[-1].x \
						and absf(haul._foot(line, toe.x).y + offset - toe.y) < 0.2)
			_expect(seated, "unseated gallery support at " + str(toe))
	_expect(posts == 2 and bays >= 9, "uprights below the loft and short spans below the sled road")

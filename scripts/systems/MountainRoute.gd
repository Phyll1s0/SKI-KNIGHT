extends RefCounted

# Give one physical destination at a time. There is no parallel quest log to
# keep in sync. In particular, a player returning from a camp or a side pass
# sees the next job on the ground they are on now.
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const Highlands := preload("res://scripts/systems/HighlandGuide.gd")
const Cirque := preload("res://scripts/systems/CirqueGuide.gd")
const Link := preload("res://scripts/patrol/PatrolLinks.gd")
const ACTS := preload("res://scripts/systems/MountainJourney.gd").ACTS


static func chapter(scene: String) -> int:
	if scene == "EndingVillage" and not _has("descent_homecoming_complete"):
		return 1
	for i in ACTS.size():
		if scene in ACTS[i]:
			return i + 1
	return 0


static func _has(key: String) -> bool:
	return GameManager.has_story_flag(key)


static func _site(world, path: String, label: String, tip: String, icon := "cave") -> Dictionary:
	var node := world.get_node_or_null(path) as Node2D
	if not is_instance_valid(node):
		return {}
	return Guide.point(node.global_position, label, tip, icon, path)


# Only describe an actual landing, including repeat visits to the same
# hatch. Selecting it must not change the objective, position or progress.
static func arrival(step: Dictionary, chapter_id: int) -> Dictionary:
	if step.has("beyond"):
		return step.beyond
	# The wind chapel and the summit reuse door names for different landings.
	if chapter_id > 3:
		return {}
	match step.get("key", ""):
		"SavePoint1":
			return {"title":"山腹防雪棚", "tip":"贴着雪地滑进木棚。沿屋顶的旗子滑，也能到下一处营火。"}
		"SavePointBellShelter":
			return {"title":"越过冰沟", "tip":"先在火边休息。往右滑，坡顶起跳能落到冰刺上方的石梁。"}
		"PostHouseRest":
			if _has("viaduct_last_mailbag") and not _has("viaduct_mail_delivered"):
				return {"title":"交邮袋", "tip":"停在火旁，选择休息。把末班邮袋交给值班房，取回回执。", "action":"interact"}
			return {"title":"冰川东邮站", "tip":"在营火处可以存档。继续向右，滑过带栅栏的木屋，穿过最右的山门。"}
		"DoorPortal":
			return {"title":"村口", "tip":"沿村子往右滑，出去就到北岭山口。"}
		"ReturnToPass":
			return {"title":"铃下营地", "tip":"向右滑到挂着红围巾的铃柱。贴地经过，火盆亮起就存档了。"}
		"PortalToGlacier":
			if Link.needs_pass("ForestPost"):
				return {"title":"苍松口", "tip":"沿右边的坡滑到第一座石桥，桥尾的红绸门通往分拨场。"}
			if not _has("cirque_matches") and not _has("cirque_burner_lit"):
				return {"title":"红帐篷", "tip":"沿右边的谷底走。帐篷前有一箱火柴。"}
		"PortalToBlizzard":
			return {"title":"风柱", "tip":"沿坡往右，找到暗道右边的风袋。松开刹车起跳，上到营地。"}
		"PortalToIceCave":
			return {"title":"深井冰窟", "tip":"向右跳过坡脚的障碍，去下层卷扬房找铜轮。"}
		"VaultMouth":
			return {"title":"岚爪", "tip":"等它扑空，趁它转身时出剑。"}
		"VaultReturn":
			return {"title":"斜井出口", "tip":"沿左边落下，踩住中间的台阶，再折回井底木门。"}
		"HaulGallery/SledHatchReturn":
			return {"title":"折风高脊", "tip":"向右滑过第二道门，穿过尽头的石拱。"}
		"CourtMouth":
			return {"title":"赫尔岑", "tip":"等冰杖落地，避开冲击后再贴身挥剑。"}
		"CourtReturn":
			return {"title":"守风台", "tip":"向左回到雪台另一端，走木门出谷。"}
		"RunFinish":
			return {"title":"深井冰窟", "tip":"营地在左边。准备好后向右滑出山口。"}
		"RunBypass":
			return {"title":"守风台", "tip":"向右走，尽头的石门通往风眼礼堂。"}
		"EastCirque/SoundingBalloon":
			return _landing(step.get("up", true))
		"SledHatch":
			if Link.needs_pass("RimeWorks"):
				return {"title":"融雪尾渠", "tip":"向右走。冰桥边的红绸门通往冰堰分流塔。"}
			if _has("haul_brake_released"):
				return {"title":"升降台", "tip":"沿谷底到最右边乘吊篮。升到顶再折回左上层。"}
			return {"title":"绞盘", "tip":"沿井底向右。把绞盘销装进去，松闸就能搭升降台。"}
		"RunMouth":
			if Link.needs_pass("WindAbbey"):
				return {"title":"双向风塔", "tip":"向右找第一道红绸门。进塔后先看看风轮缺了什么。"}
			return {"title":"回风旗谷", "tip":"从青旗向右长跳，落地就刹车。灯亮后失足可以回到灯边。"}
		"east":
			if chapter_id == 1 and not _has("cirque_matches") and not _has("cirque_burner_lit"):
				return {"title":"红帐篷", "tip":"沿谷底向右滑，在红帐篷前的箱子里取火柴。"}
			if chapter_id == 2 and not _has("boss1_defeated"):
				return {"title":"运药斜井", "tip":"回到东风鞍口，进刚才的井口。这次它会通向运药斜井。"}
			if chapter_id == 3 and not _has("boss2_defeated"):
				return {"title":"回风旗谷", "tip":"在折风岬再进同一座旗门。这次它会通向回风旗谷。"}
	return {}


static func current(world, here: Vector2, room: String) -> Dictionary:
	if not is_instance_valid(world) or _has("descent_homecoming_complete"):
		return {}
	if world.has_method("survey_routes"):
		return Guide.ridge(world, here, true)
	if room in ["rescue_crown_run", "rescue_crown_roost"]:
		return _peak(world, here, room)
	if room.begins_with("rescue_") and not room.begins_with("rescue_haul_") and not room.begins_with("rescue_flag_"):
		return _way_out(world, here, room)
	match world.scene_file_path.get_file().get_basename():
		"IntroCabin":
			return _site(world, "DoorPortal", "出门", "从炉火旁出发，滑过小屋最右边的门。")
		"EndingVillage":
			return _site(world, "ReturnToPass", "北岭山口", "穿过村庄，顺着雪路滑出村口。")
		"PackTraverse", "NorthTraverse":
			return preload("res://scripts/systems/TraverseGuide.gd").back(world, here)
		"TestMap":
			return _foothills(world, here)
		"GlacierMaze":
			return _cirque(world, here, room)
		"BlizzardHighlands":
			return _wind(world, here, room)
		"IceCave":
			return _cave(world, here, room)
		"SnowyPeak":
			return _peak(world, here, room)
	return {}


# On the first descent the mountain pass is over a dozen screens away.
# Use the next fire to frame the local slope. Never send an upper-deck
# skier underneath the bridge or turn anyone back for an optional stop.
static func _foothills(world, here: Vector2) -> Dictionary:
	var camp: Node2D = world.get_node("SavePoint1")
	var shelter: Node2D = world.get_node("SavePointBellShelter")
	var post: Node2D = world.get_node("PostHouseRest")
	if here.x < camp.position.x + 129 and not (GameManager.respawn_scene == world.scene_file_path \
			and GameManager.respawn_position.x >= camp.position.x - 2):
		return _site(world, "SavePoint1", "铃下营地", "滑过红围巾下的火盆就能存档。停在铃柱旁可以休息。", "savepoint")
	if here.x < shelter.position.x - 142:
		var hint := "贴地穿过木棚。屋顶也能走，两条路在坡底的铜铃汇合。"
		if here.x >= 2150:
			hint = "过铜铃往右，下坡遇到巡兵。跳过他，或刹住挥剑。营火就在坡后。"
		elif here.x >= 1100 and here.y < 390:
			hint = "从木台右边落回屋顶，再滑下坡，去找铜铃。"
		elif here.x >= 1100 and here.y < 592:
			hint = "越过屋脊，往右滑到铜铃。滑进棚里也能到。"
		elif here.x >= 1100:
			hint = "从灯下向右出棚。想上屋脊，在两盏灯之间沿木台往上跳。"
		return _site(world, "SavePointBellShelter", "风铃雪棚", hint, "savepoint")
	var walk := _post_walk(world.get_node("PostViaduct"), here + Vector2.DOWN * 24)
	if not walk.is_empty(): return walk
	if here.x < post.position.x - 142 and (here.x < 5500 or here.y > 616):
		var hint := "向右滑，过吊台找亮着灯的邮局。屋前有营火。"
		if here.x < 4240:
			hint = "在下个坡顶向右起跳，落上石梁。走谷底，记得跳过冰刺。"
		elif here.x < 4990:
			hint = "在石梁尽头向右长跳，上木栈道。下坡也能走，记得跳过冰炮。"
			if here.x > 4780:
				hint = "沿石梁向右下坡，在冰炮前起跳。滑过木架就到邮局。"
			if here.y > 665:
				hint = "在冰刺前起跳。到了风袋旁，松方向，借风回到右坡。"
				if here.x > 4830:
					hint = "沿右坡滑上去。前面守着一座冰炮，在它跟前起跳。"
				elif here.x > 4675:
					hint = "风袋旁松方向，借风落到右边的石梁。也能沿右坡滑出山谷。"
		elif here.x < 5130:
			hint = "在冰炮前起跳，沿右坡滑过木架，邮局就在桥下。"
		return _site(world, "PostHouseRest", "桥下值班房", hint, "savepoint")
	var name_ := "雪松邮路" if Link.needs_pass("ForestPost") else "星霜冰川"
	var tip := "沿右坡滑过带栅栏的木屋，穿过最右边的山门。"
	if here.y < 602 and here.x < 7480:
		tip = "沿上层往右，滑下木引桥就到山门。掉到桥下也能到。"
	elif here.x >= 6440 and here.x < 7240 and world.has_node("PostRoadPatrol"):
		tip = "在上坡遇到松塔兽。跳过它，或停下来挥剑。翻过坡就是山门。"
	if here.x >= 7540: tip = "滑进山门，沿右边的雪道接着走。"
	return _site(world, "PortalToGlacier", name_, tip)


# Stay on the rider's deck. The yellow lamp and the safe landing under
# the arch remain optional, with a way out even after a missed jump.
static func _post_walk(post, foot: Vector2) -> Dictionary:
	if post.on_brace(foot) or (post.on_walk(foot) and foot.x > post.TAKEOFF.x + 116):
		var note := "到弧形木梁最高处，长按跳跃回桥面。顺右坡滑下也能走。"
		if absf(foot.x - post.CROWN.x) < 98:
			note = "在灯旁刹稳，松刹车，原地长跳上桥。往右滑下去也能走。"
		var back := Guide.point(post.CROWN, "梁顶邮灯", note, "post_jump", "ViaductBrace")
		back.beyond = {"title":"回到邮桥", "tip":"木牌通向驮道。沿桥往右，跳过吊台的缺口能取末班邮袋。"}
		back.action = "jump"
		return back
	if post.on_walk(foot) or (foot.x >= 4234 and foot.x < 4740 and foot.y < 408):
		var line := "沿木栈道往右，在邮灯旁长按跳跃，上悬空运邮桥。"
		var leap := Guide.point(post.TAKEOFF, "栈道邮灯", line, "post_jump", "LookoutWalk")
		leap.action = "jump"
		leap.beyond = {"title":"跳短了", "tip":"沿桥下的木梁往右。滑到最高处的灯下，再长跳一次。"}
		return leap
	return {}


# In the valleys several galleries overlap the main slope by thousands of
# metres of map space. Follow a real door on this floor before tracking the
# story outside. The numbered runs through the shafts have their own goals.
static func _way_out(world, here: Vector2, room: String) -> Dictionary:
	var rooms := {}
	for node: MapRoom in world._rooms:
		rooms[node.room_id] = node
	if not rooms.has(room):
		return {}
	var paths := [room]
	var drop := false
	var return_hall := false
	match room:
		"rescue_post_desk", "rescue_post_sort", "rescue_post_basin":
			paths = ["rescue_post_desk", "rescue_post_basin"]
		"rescue_post_rail", "rescue_post_haul", "rescue_post_clock":
			paths = ["rescue_post_clock"]
		"rescue_post_roof", "rescue_post_balcony":
			if _has("story_entry_plate_post"):
				paths = ["rescue_post_balcony"]
			else:
				paths = ["rescue_post_clock"]
				drop = true
		"rescue_sails_vale", "rescue_sails_gallery", "rescue_sails_loft":
			paths = ["rescue_sails_vale"]
			drop = room != "rescue_sails_vale"
		"rescue_vane_pass", "rescue_vane_works":
			paths = ["rescue_vane_pass"]
		"rescue_vane_1":
			paths = ["rescue_vane_0"]
			drop = true
		_:
			if room.ends_with("_back") or room.ends_with("_back_ledge"):
				paths = [room.trim_suffix("_ledge")]
				drop = room.ends_with("_ledge")
				return_hall = true
			elif room.ends_with("_loft"):
				paths = [room.trim_suffix("_loft") + "_hall"]
				drop = true
	var nearest := INF
	var result := {}
	for name_: String in paths:
		if not rooms.has(name_):
			continue
		for exit: Dictionary in rooms[name_].exits:
			if not exit.has("passage_peer") or not rooms.has(exit.target_room) or exit.get("hidden", false):
				continue
			var next: MapRoom = rooms[exit.target_room]
			if next.side_trail and not (return_hall and next.room_id.ends_with("_hall")):
				continue
			var lock: String = exit.get("unlock_flag", "")
			if not lock.is_empty() and not _has(lock):
				continue
			var at: Vector2 = exit.position
			if here.distance_to(at) >= nearest:
				continue
			nearest = here.distance_to(at)
			var tip := "走这扇门，回到" + next.display_name + "。"
			if exit.id.ends_with("_hall_east") and not _has(rooms[name_].challenge_flag):
				tip = "从里面抬闩，开一条回" + next.display_name + "的近路。"
			if drop:
				tip = "先落到下层。" + tip
			result = Guide.point(at, "回" + next.display_name, tip, "cave", exit.id)
			result.target = next.room_id
	return result


static func _landing(up: bool) -> Dictionary:
	if not up and not _has("cirque_haul_pin"):
		return {"title":"测风气球", "tip":"绞盘销还在云上。再登一次气球，落地后向右找红绳。"}
	if up and not _has("cirque_haul_pin"):
		return {"title":"绞盘销", "tip":"向右滑到红绳旁，取下绞盘销，再回左边搭气球。"}
	if up:
		return {"title":"返航", "tip":"绞盘销已在身上。回到气球旁，下山去找井口。"}
	var tower := Link.needs_pass("RimeWorks")
	return {"title":"冰川引水" if tower else "运药斜井", "tip":"向右滑下高台。穿过井口，先到分流塔放水。" if tower else "向右滑下高台，走进井口，去井底松闸。"}


static func _flight(basket) -> Dictionary:
	var route: PackedVector2Array = basket.remaining_path()
	var up: bool = basket.dock == 0
	var landing := _landing(up)
	var label := "云上测风所" if up else "探空台"
	var tip := "落地后向右找红绳。"
	if _has("cirque_haul_pin"):
		tip = "绞盘销已在身上，落地后可以原路返航。" if up else "落地后向右滑下高台，去找井口。"
	elif not up:
		tip = "绞盘销还在云上，落地后可以再登篮。"
	var flight := Guide.point(route[-1], label, "按住可加速。" + tip, "balloon")
	flight.beyond = landing
	flight.flight = route
	return flight


static func _cirque(world, here: Vector2, room: String) -> Dictionary:
	var basket = world.get_node_or_null("EastCirque/SoundingBalloon")
	if basket and basket.elapsed >= 0: return _flight(basket)
	var won := _has("boss1_defeated")
	if room == "star_vault":
		if won:
			return _site(world, "VaultReturn", "回到斜井", "从来时的门回去，向左落到井底。")
		return _site(world, "IceLynxBoss", "岚爪", "等它扑空再靠近，挥剑打碎颈环上的冰。", "boss")
	if room.begins_with("rescue_haul_"):
		if won:
			return _site(world, "HaulGallery/SledHatchReturn", "斜井出口", "沿左边的台阶落到井底，回东风鞍口。")
		return Cirque.winch(world, here)
	if room == "cirque_cloud":
		if not _has("cirque_haul_pin"):
			return _site(world, "EastCirque/HaulPin", "绞盘销", "找雪地里的红绳，取下绞盘销。回左边乘气球下山。", "work")
		var ride := _site(world, "EastCirque/SoundingBalloon", "返回探空台", "乘气球返航，途中按住交互可以加速。落地后向右滑到井口。", "balloon")
		ride.up = false
		return ride
	if won:
		return _site(world, "PortalToBlizzard", "折风高脊", "往右滑过亮灯的石拱，去折风高脊。")
	if not world.has_node("SledHatch"):
		return {}
	if world.get_node("SledHatch").locked():
		var ice: Node2D = world.get_node("EastCirque")
		var foot := ice.to_local(here) + Vector2.DOWN * 24
		if not _has("cirque_burner_lit") and not _has("cirque_matches"):
			var step := Cirque.tent(ice, foot)
			if step.key == "EastCirque/PatrolChest" and here.x < 2870:
				Cirque.moraine(world, here + Vector2.DOWN * 24, step)
			return step
		if Cirque.level(ice, foot) != Cirque.RIDGE:
			return Cirque.updraft(ice, foot)
		var tip := "登篮到云上测风所找绞盘销。途中按住交互可以加速。"
		if not _has("cirque_burner_lit"):
			tip = "先点火，再登上气球，去云上找绞盘销。"
		return _site(world, "EastCirque/SoundingBalloon", "测风气球", tip, "balloon")
	if Link.needs_pass("RimeWorks"):
		return _site(world, "SledHatch", "冰川引水", "带着绞盘销走进井口，先去分流塔放水。")
	return _site(world, "SledHatch", "运药斜井", "走进井口，去井底找绞盘。")


static func _wind(world, here: Vector2, room: String) -> Dictionary:
	var won := _has("boss2_defeated")
	match room:
		"wind_chapel":
			if won:
				return _site(world, "CourtReturn", "风门出口", "原路退回守风台，找左边写着「出谷」的木门。")
			return _site(world, "FrozenGuardBoss", "赫尔岑", "等冰杖落下，避开冲击再出剑。", "boss")
		"rescue_flag_run":
			return _pennant(world.get_node("FlagRun"), here)
		"rescue_flag_roost":
			if won:
				return _site(world, "RunFinish", "返回风门", "从左边的木门出谷，回到营地后向右走。")
			return _site(world, "CourtMouth", "风门巫师", "木门通向营地。进最右边的石门去找巫师。途中可以取罗盘。")
		"wind_spur":
			if Link.needs_pass("WindAbbey"):
				return _site(world, "RunMouth", "风轮修院", "进旗门，去双向风塔查看风轮。")
			return _site(world, "RunMouth", "回风旗谷", "进旗门，沿青旗向右长跳。灯架旁的线轴能搭纸龙。")
	var foot := here + Vector2.DOWN * 24
	var crossed := _has("rescue_flag_run_crossed")
	var crest := Highlands.above(world, foot)
	if not crest and (won or crossed or foot.x < 3260):
		return Highlands.launch(world, foot, true)
	if won:
		var cue := "向右滑过匠棚，穿过灯柱旁的冰洞。"
		if here.x > world.get_node("PortalToIceCave").position.x:
			cue = "沿上层向左，穿过灯柱旁的冰洞。"
		return _site(world, "PortalToIceCave", "深井冰窟", cue)
	if crossed:
		return _site(world, "RunBypass", "回风旗谷近路", "从营地旁的木门入谷。回到山顶，向右去找巫师。")
	return Highlands.launch(world, foot, false)


static func _pennant(run, here: Vector2) -> Dictionary:
	if not is_instance_valid(run):
		return {}
	if run.way:
		return run.way.course_goal(run, here)
	var i := 0
	for n in run.course.size():
		if here.x >= run.global_position.x + run.course[n].x - 12:
			i = n
		else:
			break
	var flags: Array = run.course
	var next: Vector3 = flags[mini(i + 1, flags.size() - 1)]
	var hint := "在旗边向右起跳。落上下一座雪台后刹车，稳住再跳。"
	if run.advanced and flags[i].y - next.y > 120:
		hint = "从双旗旁向右跳。升到高处，松开跳跃键再按一次。"
	return Guide.point(run.global_position + Vector2(next.x + 65, next.y), "下一面旗", hint, "flag")


# The west hoist rejoins the bridge above the lower trail. Keep its riders
# on the upper route even while the other hoist is still locked.
static func _cave(world, here: Vector2, room: String) -> Dictionary:
	var won := _has("boss3_defeated")
	if room == "chain_crucible":
		if won:
			return _site(world, "CourtReturn", "回重链锁室", "原路出厅，沿右坡去雪冠绝顶。")
		return _site(world, "AvalancheGiantBoss", "雪崩巨人", "等重锤落地，躲过冲击再近身挥剑。", "boss")
	var lower := here.y >= 1090 or here.x < 1900
	if not _has("ice_cave_drum_coupled"):
		if lower:
			return _site(world, "UnderIceWorks/DrumClutch", "东井卷扬机", "沿下层到东井，找到升斗旁的铜轮合闸。", "work")
	else:
		var lift = world.get_node("UnderIceWorks/EastSkip")
		var ends: PackedVector2Array = lift.survey_track()
		var rising := absf(here.x - ends[0].x) < 60 and here.y < ends[0].y - 60 and here.y > ends[1].y
		if lower or rising:
			var title := "白夜井口" if rising else "东井升斗"
			var tip := "等升斗到顶，再向右滑。" if rising else "在铜轮右边等升斗。站稳，升到井口后往右滑。"
			var step := Guide.point(ends[1 if rising else 0], title, tip, "lift", "UnderIceWorks/EastSkip")
			step.action = ""
			return step
	if won:
		return _site(world, "PortalToPeak", "雪冠绝顶", "沿上层向右，滑过最右边的山门。")
	if Link.needs_pass("ChimeFault"):
		return _site(world, "CourtMouth", "井下钟班", "从重链锁室的石门进去，先去井下接班。")
	return _site(world, "CourtMouth", "铸锁炉心", "再进这扇石门，迎战雪崩巨人。")


static func _peak(world, here: Vector2, room: String) -> Dictionary:
	var won := _has("final_boss_defeated")
	match room:
		"crown_sanctum":
			if won:
				return _site(world, "CourtReturn", "回王冠尽头", "原路出厅，找左边的下山木门。")
			return _site(world, "SnowKingBoss", "雪王", "避开冰刃，在他收招时靠近。", "boss")
		"rescue_crown_run":
			return _pennant(world.get_node("FlagRun"), here)
		"rescue_crown_roost":
			if won:
				return _site(world, "RunFinish", "下山", "从木门回到雪冠山门，向右滑下山。")
			return _site(world, "CourtMouth", "无冠圣堂", "从木门旁向右，到尽头的石门前入厅。")
	if won:
		return _site(world, "PortalExit", "山脚村庄", "沿雪道一直向右滑，穿过山门回家。")
	if _has("rescue_crown_run_crossed"):
		return _site(world, "RunBypass", "王冠近路", "从上山木门直达王冠尽头，再向右进圣堂。")
	if Link.needs_pass("MoonTraverse"):
		return _site(world, "RunMouth", "弦月台", "在雪冠山门入谷，先走弦月台。")
	return _site(world, "RunMouth", "悬星旗脊", "沿旗向右跳。遇到双旗，在空中再跳一次。")

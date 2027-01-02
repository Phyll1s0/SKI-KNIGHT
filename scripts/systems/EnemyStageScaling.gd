extends RefCounted

# Health and damage rise separately; the later regions retain their supply economy.
# A skier leaving the post has both departure goggles and a speed cut.
# The glacier patrol can weather that pass without hitting any harder.
const HEALTH := [1.0, 1.14, 1.18, 1.32, 1.48]
const DAMAGE := [1.0, 1.0, 1.10, 1.18, 1.28]

static func apply(enemy: Node, attacks: Array[StringName]) -> Node:
	var map := enemy.get_parent()
	while map != null and not "encounter_chapter" in map:
		map = map.get_parent()
	if map == null:
		return null
	var i := clampi(int(map.get("encounter_chapter")) - 1, 0, HEALTH.size() - 1)
	if not enemy.is_in_group("air_patrol"):
		preload("res://scripts/effects/EnemyLivery.gd").apply(enemy,i+1)
	enemy.set("max_hp", roundi(float(enemy.get("max_hp")) * float(HEALTH[i])))
	for attack in attacks:
		enemy.set(attack, roundi(float(enemy.get(attack)) * float(DAMAGE[i])))
	if i < 2:
		# Early patrols return small change. The first helmet is a detour, not a free stop.
		for reward in [&"gold_min", &"gold_max"]:
			enemy.set(reward, ceili(float(enemy.get(reward)) * (0.25 if i == 0 else 0.4)))
	else:
		for reward in [&"exp_reward", &"gold_min", &"gold_max"]:
			enemy.set(reward, int(enemy.get(reward)) * 2)
	return map

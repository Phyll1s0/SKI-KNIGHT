extends "res://tests/RidgeRide.gd"

const Slot := EquipmentManager.Slot
const Relic := preload("res://scripts/systems/Heirloom.gd")
const Reels := preload("res://scripts/systems/TrailRelics.gd")
const Reveal := preload("res://scripts/ui/GearReveal.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("GlacierMaze")
	var merchant = _map.get_node("ShopMerchant")
	var workshop = _map.get_node("ShopMerchantRight")
	for key in ["forest_post_passed", "boss1_defeated", "boss2_defeated"] + Reels.FABRIC:
		GameManager.set_story_flag(key)
	GameManager.has_suit_fragment = true
	GameManager.has_goggles_part = true
	GameManager.gold = 1800
	workshop._toggle_shop()
	_expect(SaveSystem.save() and get_tree().paused, "pause at the workshop")
	var initial := SaveSystem.capture_progress().duplicate(true)
	var disk := SaveSystem.read_slot(1)
	var path := SaveSystem.SAVE_PATH + ".pending"
	_expect(DirAccess.make_dir_absolute(path) == OK, "block only the isolated slot")
	var events := []
	var listen := func(name, _value = false): events.append(name)
	EquipmentManager.equipment_changed.connect(listen)
	GameManager.gold_changed.connect(listen)
	GameManager.story_flag_changed.connect(listen)
	SnowOathManager.oath_unlocked.connect(listen)
	var lens: Button = workshop.shop_panel.rows[workshop._shelf.find(Slot.GOGGLES)].buy
	lens.pressed.emit()
	_expect(workshop.shop_panel.greeting.visible and "未能存档" in workshop.shop_panel.greeting.text
			and lens.visible and not lens.disabled and not Reveal.active(get_tree()), "keep the lens on offer")
	for part in [Slot.SUIT, Slot.HELMET, Slot.SNOWBOARD]:
		_expect(not workshop._purchase(part), "no equipment awarded")
	_expect(not merchant._purchase(merchant.OATH) and not merchant._purchase(merchant.IRON),
			"neither an oath nor a bar may be traded")
	workshop._open_bench()
	var bench = workshop.bench
	bench.commission.pressed.emit()
	bench.confirm.pressed.emit()
	_expect(bench.fitting.visible and "未能存档" in bench.voice.text and bench.confirm.has_focus(),
			"commission remains selected")
	bench.back()
	bench.choices[Slot.SWORD].pressed.emit()
	bench.confirm.pressed.emit()
	_expect(bench.fitting.visible and "未能存档" in bench.voice.text and bench.confirm.has_focus(),
			"keep the temper ready to retry")
	_expect(SaveSystem.capture_progress() == initial and disk == SaveSystem.read_slot(1)
			and events.is_empty() and SaveSystem._pending.is_empty(), "no partial trades or success feedback")
	EquipmentManager.equipment_changed.disconnect(listen)
	GameManager.gold_changed.disconnect(listen)
	GameManager.story_flag_changed.disconnect(listen)
	SnowOathManager.oath_unlocked.disconnect(listen)
	# A decline must not replace a camp write already waiting on the same disk.
	GameManager.add_gold(7)
	_expect(not SaveSystem.save(), "camp temporarily unwritable")
	var camp := SaveSystem._pending.duplicate()
	GameManager.add_gold(5)
	bench.confirm.pressed.emit()
	_expect(SaveSystem._pending == camp and not camp.is_empty() and GameManager.gold == 1812,
			"pending camp and current purse survive a refusal")
	_expect(DirAccess.remove_absolute(path) == OK and SaveSystem.flush_pending(), "recover the earlier camp")
	_expect(SaveSystem.read_slot(1).gold == 1807, "camp snapshot predates the last five coins")
	bench.confirm.pressed.emit()
	bench.confirm.pressed.emit()
	_expect(Reveal.active(get_tree()) and EquipmentManager.refit_rank(Slot.SWORD) == 1
			and GameManager.gold == 1752 and GameManager.has_story_flag("spent_steel_1"),
			"one temper on a repeated confirmation")
	await _frames(230)
	bench.commission.pressed.emit()
	bench.confirm.pressed.emit()
	bench.confirm.pressed.emit()
	_expect(Relic.next_bell() == Relic.BELLS[1] and GameManager.gold == 1572, "one bell on a retry")
	workshop._leave_bench()
	lens.pressed.emit()
	_expect(GameManager.gold == 1522 and not GameManager.has_goggles_part and EquipmentManager.has_lighting(),
			"one new lens, one consumed part")
	await _frames(230)
	workshop._toggle_shop()
	_expect(workshop._purchase(Slot.SUIT) and not GameManager.has_suit_fragment, "trade the pattern")
	_expect(merchant._purchase(merchant.OATH) and merchant._purchase(merchant.IRON), "buy an oath and a bar")
	var saved := SaveSystem.read_slot(1)
	_expect(saved.gold == 1062 and saved.equipment.suit == 1 and saved.equipment_progress.goggles == 2
			and "ice_pulse_blade" in saved.snow_oaths.unlocked, "confirm price and unlocks in the slot")
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	_expect(GameManager.gold == 1062 and EquipmentManager.refit_rank(Slot.SWORD) == 1
			and SnowOathManager.is_unlocked("ice_pulse_blade") and EquipmentManager.has_lighting()
			and EquipmentManager.is_cold_proof() and Relic.next_bell() == Relic.BELLS[1]
			and GameManager.has_story_flag("glacier_steel_bought"), "reopen confirmed trades")
	for error in failures:
		push_error(error)
	if failures.is_empty():
		print("CAMP_TRADE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))

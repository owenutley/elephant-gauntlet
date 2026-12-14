extends Node
## Autoload "Game": persistent progression (elephant level/XP, currency, unlocked objectives,
## shop ownership, equipped loadout, defense upgrades), settings, and scene transitions.

signal progression_changed
signal settings_changed
signal touch_mode_changed(enabled: bool)

const MENU_SCENE := "res://scenes/menu.tscn"
const GAME_SCENE := "res://scenes/ship_game.tscn"
const SAVE_PATH := "user://elephant_gauntlet.cfg"

const Objectives := preload("res://scripts/objectives.gd")

## Persistent progression (XP is kept even on defeat).
var elephant_level: int = 0
var elephant_xp: int = 0
var currency: int = 0
var unlocked_objective: int = 0  # 0-based index (0..9)
var current_objective: int = 0
var game_mode: String = "valuables"  # "valuables", "endless", "power"
var best_endless_wave: int = 0

## Shop & Loadout
var owned_items: Array[String] = ["water_gun", "invuln_dash"]
var equipped_primary: String = "water_gun"
var equipped_dash: String = "invuln_dash"
var equipped_gear: Dictionary = {"head": "", "body": "", "trunk": ""}
var defense_levels: Dictionary = {"reinforced_crates": 0, "spiked_barricade": 0, "deck_swabbers": 0}

## Settings
var master_volume: float = 0.8
var sfx_volume: float = 0.8
var fullscreen: bool = false
var touch_override: int = -1  # -1 = auto, 0 = off, 1 = on

## Runtime flags
var saving_enabled: bool = true
var is_touch_device: bool = false

var _fade: ColorRect
var _switching: bool = false
var _queued_scene: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	is_touch_device = DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") \
		or OS.has_feature("web_android") \
		or OS.has_feature("web_ios")
	_load()
	_apply_settings()

	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.05, 0.09, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func _input(event: InputEvent) -> void:
	if touch_override == -1 and not is_touch_device and event is InputEventScreenTouch and event.pressed:
		is_touch_device = true
		touch_mode_changed.emit(true)


func use_touch_controls() -> bool:
	if touch_override == 1:
		return true
	if touch_override == 0:
		return false
	return is_touch_device


func xp_for_next_level(level: int = -1) -> int:
	var lv := maxi(0, elephant_level if level < 0 else level)
	return int(100.0 * pow(1.2, lv))


func _gear_stat_sum(key: String) -> float:
	var total := 0.0
	for slot in equipped_gear.keys():
		var item_id: String = String(equipped_gear[slot])
		if item_id != "" and ShopCatalog.EQUIPMENT.has(item_id):
			total += float(ShopCatalog.EQUIPMENT[item_id].get(key, 0.0))
	return total


func get_elephant_max_hp() -> int:
	return int(100.0 * pow(1.1, elephant_level)) + int(_gear_stat_sum("hp"))


func get_elephant_speed() -> float:
	return 215.0 * (1.0 + _gear_stat_sum("speed_mult"))


func get_water_damage() -> int:
	var base := int(10.0 * pow(1.1, elephant_level)) + int(_gear_stat_sum("damage"))
	var atk: Dictionary = get_primary_attack()
	return maxi(1, roundi(float(base) * float(atk["damage_mult"])))


func get_water_regen() -> float:
	return 26.0 * (1.0 + _gear_stat_sum("regen_mult"))


func get_dash_cooldown() -> float:
	var base := maxf(0.55, 1.25 - 0.05 * float(int(elephant_level / 5)))
	var dash_mult: float = float(get_dash_ability()["cd_mult"])
	var gear_mult: float = maxf(0.5, 1.0 + _gear_stat_sum("cd_mult"))
	return maxf(0.35, base * dash_mult * gear_mult)


func get_primary_attack() -> Dictionary:
	return ShopCatalog.PRIMARY_ATTACKS.get(equipped_primary, ShopCatalog.PRIMARY_ATTACKS["water_gun"])


func get_dash_ability() -> Dictionary:
	return ShopCatalog.DASH_ABILITIES.get(equipped_dash, ShopCatalog.DASH_ABILITIES["invuln_dash"])


func get_order_bonus_hp() -> int:
	return int(defense_levels.get("reinforced_crates", 0)) * 35


func get_order_damage_reduction() -> float:
	return minf(0.60, float(defense_levels.get("spiked_barricade", 0)) * 0.15)


func get_order_thorns() -> int:
	return int(defense_levels.get("spiked_barricade", 0)) * 6


func get_wave_repair() -> int:
	return int(defense_levels.get("deck_swabbers", 0)) * 15


func is_owned(id: String) -> bool:
	return owned_items.has(id)


func is_equipped(id: String) -> bool:
	if equipped_primary == id or equipped_dash == id:
		return true
	for slot in equipped_gear.keys():
		if String(equipped_gear[slot]) == id:
			return true
	return false


func buy_item(id: String) -> bool:
	if is_owned(id):
		return false
	var cost := -1
	if ShopCatalog.PRIMARY_ATTACKS.has(id):
		cost = int(ShopCatalog.PRIMARY_ATTACKS[id]["cost"])
	elif ShopCatalog.DASH_ABILITIES.has(id):
		cost = int(ShopCatalog.DASH_ABILITIES[id]["cost"])
	elif ShopCatalog.EQUIPMENT.has(id):
		cost = int(ShopCatalog.EQUIPMENT[id]["cost"])
	if cost < 0 or currency < cost:
		return false
	currency -= cost
	owned_items.append(id)
	equip_item(id)
	return true


func equip_item(id: String) -> bool:
	if not is_owned(id):
		return false
	if ShopCatalog.PRIMARY_ATTACKS.has(id):
		equipped_primary = id
	elif ShopCatalog.DASH_ABILITIES.has(id):
		equipped_dash = id
	elif ShopCatalog.EQUIPMENT.has(id):
		var slot: String = String(ShopCatalog.EQUIPMENT[id]["slot"])
		equipped_gear[slot] = id
	else:
		return false
	_save()
	progression_changed.emit()
	return true


func unequip_gear(slot: String) -> void:
	if equipped_gear.has(slot) and String(equipped_gear[slot]) != "":
		equipped_gear[slot] = ""
		_save()
		progression_changed.emit()


func get_defense_tier(id: String) -> int:
	return int(defense_levels.get(id, 0))


func buy_defense(id: String) -> bool:
	if not ShopCatalog.DEFENSES.has(id):
		return false
	var def: Dictionary = ShopCatalog.DEFENSES[id]
	var tier := get_defense_tier(id)
	if tier >= int(def["max_tier"]):
		return false
	var costs: Array = def["costs"]
	var cost := int(costs[tier])
	if currency < cost:
		return false
	currency -= cost
	defense_levels[id] = tier + 1
	_save()
	progression_changed.emit()
	return true


## Grants permanent XP (kept even on loss). Returns true if the elephant leveled up.
func add_xp(amount: int) -> bool:
	if amount <= 0:
		return false
	elephant_xp += amount
	var leveled := false
	while elephant_xp >= xp_for_next_level(elephant_level):
		elephant_xp -= xp_for_next_level(elephant_level)
		elephant_level += 1
		leveled = true
	_save()
	progression_changed.emit()
	return leveled


func add_currency(amount: int) -> void:
	if amount <= 0:
		return
	currency += amount
	_save()
	progression_changed.emit()


func complete_objective(index: int) -> void:
	if index >= unlocked_objective and unlocked_objective < Objectives.LIST.size() - 1:
		unlocked_objective = index + 1
	_save()
	progression_changed.emit()


func start_objective(index: int) -> void:
	game_mode = "valuables"
	current_objective = clampi(index, 0, Objectives.LIST.size() - 1)
	get_tree().paused = false
	_switch_scene(GAME_SCENE, Color(0.04, 0.11, 0.19))


func start_endless() -> void:
	game_mode = "endless"
	current_objective = 0
	get_tree().paused = false
	_switch_scene(GAME_SCENE, Color(0.04, 0.11, 0.19))


func start_power_search(index: int = 0) -> void:
	game_mode = "power"
	current_objective = clampi(index, 0, Objectives.POWER_TRIALS.size() - 1)
	get_tree().paused = false
	_switch_scene(GAME_SCENE, Color(0.04, 0.11, 0.19))


func record_endless_wave(wave_num: int) -> void:
	if wave_num > best_endless_wave:
		best_endless_wave = wave_num
		_save()
		progression_changed.emit()


func go_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_switch_scene(MENU_SCENE, Color(0.03, 0.08, 0.15))


func update_settings(new_master: float, new_sfx: float, new_fullscreen: bool, new_touch_override: int) -> void:
	master_volume = clampf(new_master, 0.0, 1.0)
	sfx_volume = clampf(new_sfx, 0.0, 1.0)
	fullscreen = new_fullscreen
	touch_override = new_touch_override
	_apply_settings()
	_save()
	settings_changed.emit()
	touch_mode_changed.emit(use_touch_controls())


func reset_save_data() -> void:
	elephant_level = 0
	elephant_xp = 0
	currency = 0
	unlocked_objective = 0
	current_objective = 0
	best_endless_wave = 0
	owned_items = ["water_gun", "invuln_dash"]
	equipped_primary = "water_gun"
	equipped_dash = "invuln_dash"
	equipped_gear = {"head": "", "body": "", "trunk": ""}
	defense_levels = {"reinforced_crates": 0, "spiked_barricade": 0, "deck_swabbers": 0}
	_save()
	progression_changed.emit()


func _apply_settings() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(master_volume, 0.001)))
		AudioServer.set_bus_mute(master_idx, master_volume <= 0.001)
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)


func _save() -> void:
	if not saving_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progression", "elephant_level", elephant_level)
	cfg.set_value("progression", "elephant_xp", elephant_xp)
	cfg.set_value("progression", "currency", currency)
	cfg.set_value("progression", "unlocked_objective", unlocked_objective)
	cfg.set_value("progression", "best_endless_wave", best_endless_wave)
	cfg.set_value("shop", "owned_items", owned_items)
	cfg.set_value("shop", "equipped_primary", equipped_primary)
	cfg.set_value("shop", "equipped_dash", equipped_dash)
	cfg.set_value("shop", "equipped_gear", equipped_gear)
	cfg.set_value("shop", "defense_levels", defense_levels)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "touch_override", touch_override)
	cfg.save(SAVE_PATH)


func _load() -> void:
	if not saving_enabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	elephant_level = maxi(0, int(cfg.get_value("progression", "elephant_level", 0)))
	elephant_xp = maxi(0, int(cfg.get_value("progression", "elephant_xp", 0)))
	currency = maxi(0, int(cfg.get_value("progression", "currency", 0)))
	unlocked_objective = clampi(int(cfg.get_value("progression", "unlocked_objective", 0)), 0, Objectives.LIST.size() - 1)
	best_endless_wave = maxi(0, int(cfg.get_value("progression", "best_endless_wave", 0)))

	var loaded_owned: Variant = cfg.get_value("shop", "owned_items", ["water_gun", "invuln_dash"])
	owned_items = ["water_gun", "invuln_dash"]
	if loaded_owned is Array:
		for item in loaded_owned:
			var s := String(item)
			if not owned_items.has(s):
				owned_items.append(s)
	equipped_primary = String(cfg.get_value("shop", "equipped_primary", "water_gun"))
	if not owned_items.has(equipped_primary):
		equipped_primary = "water_gun"
	equipped_dash = String(cfg.get_value("shop", "equipped_dash", "invuln_dash"))
	if not owned_items.has(equipped_dash):
		equipped_dash = "invuln_dash"
	var loaded_gear: Variant = cfg.get_value("shop", "equipped_gear", {})
	if loaded_gear is Dictionary:
		for slot in ["head", "body", "trunk"]:
			var g := String(loaded_gear.get(slot, ""))
			equipped_gear[slot] = g if (g != "" and owned_items.has(g)) else ""
	var loaded_def: Variant = cfg.get_value("shop", "defense_levels", {})
	if loaded_def is Dictionary:
		for k in ["reinforced_crates", "spiked_barricade", "deck_swabbers"]:
			defense_levels[k] = clampi(int(loaded_def.get(k, 0)), 0, 3)

	master_volume = clampf(float(cfg.get_value("settings", "master_volume", 0.8)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("settings", "sfx_volume", 0.8)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	touch_override = int(cfg.get_value("settings", "touch_override", -1))


func _switch_scene(path: String, color: Color) -> void:
	if _switching:
		_queued_scene = [path, color]
		return
	_switching = true
	_fade.color = Color(color.r, color.g, color.b, 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.16)
	await tw.finished
	get_tree().change_scene_to_file(path)
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.16)
	await tw2.finished
	_switching = false
	if not _queued_scene.is_empty():
		var next: Array = _queued_scene
		_queued_scene = []
		_switch_scene(next[0], next[1])

extends RefCounted
## Defines the 10 progressive Shipping Objectives (voyages).
## Objectives grow longer (more waves, more boarders) and introduce tougher animal combinations.

const LIST: Array[Dictionary] = [
	{
		"name": "Calm Harbor Run",
		"desc": "Short coastal delivery. Fend off melee deck rushers.",
		"waves": 2,
		"base_enemies": 4,
		"enemies_per_wave": 2,
		"spawn_interval": 1.65,
		"order_hp": 120,
		"reward_coins": 40,
		"reward_xp": 35,
		"weights": {"rusher": 70, "brawler": 30, "bombardier": 0, "skirmisher": 0},
	},
	{
		"name": "Spice Route",
		"desc": "Brawlers join the boarding parties to pressure you.",
		"waves": 3,
		"base_enemies": 5,
		"enemies_per_wave": 2,
		"spawn_interval": 1.50,
		"order_hp": 120,
		"reward_coins": 65,
		"reward_xp": 50,
		"weights": {"rusher": 50, "brawler": 50, "bombardier": 0, "skirmisher": 0},
	},
	{
		"name": "Pelican Straits",
		"stage": "res://stages/stage_2.json",
		"desc": "Ranged bombardiers lob shots at the shipping order.",
		"waves": 3,
		"base_enemies": 6,
		"enemies_per_wave": 2,
		"spawn_interval": 1.40,
		"order_hp": 130,
		"reward_coins": 90,
		"reward_xp": 65,
		"weights": {"rusher": 40, "brawler": 30, "bombardier": 30, "skirmisher": 0},
	},
	{
		"name": "Cobra Reef",
		"desc": "Skirmishers flank you while rushers swarm the cargo.",
		"waves": 3,
		"base_enemies": 7,
		"enemies_per_wave": 3,
		"spawn_interval": 1.32,
		"order_hp": 130,
		"reward_coins": 120,
		"reward_xp": 85,
		"weights": {"rusher": 35, "brawler": 25, "bombardier": 15, "skirmisher": 25},
	},
	{
		"name": "Merchant's Crossing",
		"desc": "A longer mid-ocean haul with balanced boarding squads.",
		"waves": 4,
		"base_enemies": 7,
		"enemies_per_wave": 3,
		"spawn_interval": 1.25,
		"order_hp": 140,
		"reward_coins": 160,
		"reward_xp": 110,
		"weights": {"rusher": 30, "brawler": 25, "bombardier": 25, "skirmisher": 20},
	},
	{
		"name": "Gale Force",
		"stage": "res://stages/stage_2.json",
		"desc": "Heavy ranged pressure on both you and the cargo.",
		"waves": 4,
		"base_enemies": 8,
		"enemies_per_wave": 3,
		"spawn_interval": 1.15,
		"order_hp": 140,
		"reward_coins": 200,
		"reward_xp": 135,
		"weights": {"rusher": 20, "brawler": 20, "bombardier": 25, "skirmisher": 20, "elite_rusher": 10, "elite_brawler": 5},
	},
	{
		"name": "Corsair Channel",
		"stage": "res://stages/stage_3.json",
		"desc": "Relentless melee brawlers and fast boarding waves.",
		"waves": 5,
		"base_enemies": 8,
		"enemies_per_wave": 3,
		"spawn_interval": 1.08,
		"order_hp": 150,
		"reward_coins": 250,
		"reward_xp": 165,
		"weights": {"rusher": 22, "brawler": 25, "bombardier": 15, "skirmisher": 18, "elite_rusher": 10, "elite_brawler": 10},
	},
	{
		"name": "Sunken Atoll",
		"desc": "Long voyage under constant crossfire.",
		"waves": 5,
		"base_enemies": 9,
		"enemies_per_wave": 3,
		"spawn_interval": 1.00,
		"order_hp": 150,
		"reward_coins": 310,
		"reward_xp": 200,
		"weights": {"rusher": 18, "brawler": 18, "bombardier": 18, "skirmisher": 18, "elite_rusher": 7, "elite_brawler": 7, "elite_bombardier": 7, "elite_skirmisher": 7},
	},
	{
		"name": "Tempest Run",
		"desc": "High-speed raids targeting the shipping order.",
		"waves": 6,
		"base_enemies": 10,
		"enemies_per_wave": 3,
		"spawn_interval": 0.92,
		"order_hp": 160,
		"reward_coins": 380,
		"reward_xp": 240,
		"weights": {"rusher": 20, "brawler": 15, "bombardier": 20, "skirmisher": 15, "elite_rusher": 10, "elite_brawler": 5, "elite_bombardier": 10, "elite_skirmisher": 5},
	},
	{
		"name": "Royal Charter",
		"stage": "res://stages/stage_3.json",
		"desc": "The ultimate gauntlet. Protect the grand shipment at all costs.",
		"waves": 6,
		"base_enemies": 12,
		"enemies_per_wave": 4,
		"spawn_interval": 0.85,
		"order_hp": 180,
		"reward_coins": 500,
		"reward_xp": 320,
		"weights": {"rusher": 15, "brawler": 15, "bombardier": 15, "skirmisher": 15, "elite_rusher": 10, "elite_brawler": 10, "elite_bombardier": 10, "elite_skirmisher": 10},
	},
]


static func get_objective(index: int) -> Dictionary:
	return LIST[clampi(index, 0, LIST.size() - 1)]


static func get_stage_path(obj: Dictionary) -> String:
	return String(obj.get("stage", "res://stages/stage_1.json"))


static func wave_enemy_count(obj: Dictionary, wave_index: int) -> int:
	return int(obj["base_enemies"]) + wave_index * int(obj["enemies_per_wave"])


const POWER_TRIALS: Array[Dictionary] = [
	{
		"name": "Tidal Awakening",
		"desc": "Fast 2-wave clash with 2x Elephant XP per enemy.",
		"waves": 2,
		"base_enemies": 6,
		"enemies_per_wave": 3,
		"spawn_interval": 1.25,
		"order_hp": 140,
		"reward_coins": 30,
		"reward_xp": 140,
		"xp_mult": 2.0,
		"weights": {"rusher": 30, "brawler": 40, "bombardier": 10, "skirmisher": 20},
	},
	{
		"name": "Stormbreaker Gauntlet",
		"desc": "3 intense waves of brawlers & skirmishers for heavy XP.",
		"waves": 3,
		"base_enemies": 8,
		"enemies_per_wave": 3,
		"spawn_interval": 1.05,
		"order_hp": 150,
		"reward_coins": 55,
		"reward_xp": 260,
		"xp_mult": 2.0,
		"weights": {"rusher": 15, "brawler": 25, "bombardier": 15, "skirmisher": 25, "elite_brawler": 10, "elite_skirmisher": 10},
	},
	{
		"name": "Abyssal Mastery",
		"desc": "4-wave crucible for maximum Elephant XP growth.",
		"waves": 4,
		"base_enemies": 10,
		"enemies_per_wave": 4,
		"spawn_interval": 0.90,
		"order_hp": 160,
		"reward_coins": 90,
		"reward_xp": 420,
		"xp_mult": 2.5,
		"weights": {"rusher": 15, "brawler": 15, "bombardier": 15, "skirmisher": 15, "elite_rusher": 10, "elite_brawler": 10, "elite_bombardier": 10, "elite_skirmisher": 10},
	},
]


static func get_power_trial(index: int) -> Dictionary:
	return POWER_TRIALS[clampi(index, 0, POWER_TRIALS.size() - 1)]


static func get_endless_wave(wave_index: int) -> Dictionary:
	var count := 5 + wave_index * 2
	var interval := maxf(0.65, 1.55 - float(wave_index) * 0.06)
	var r_w := 40
	var b_w := 30 + mini(20, wave_index * 2)
	var bm_w := 0 if wave_index < 1 else mini(25, 10 + wave_index * 3)
	var sk_w := 0 if wave_index < 2 else mini(25, 8 + wave_index * 3)
	var er_w := 0 if wave_index < 3 else mini(15, (wave_index - 2) * 4)
	var eb_w := 0 if wave_index < 3 else mini(15, (wave_index - 2) * 4)
	var ebm_w := 0 if wave_index < 4 else mini(15, (wave_index - 3) * 4)
	var esk_w := 0 if wave_index < 5 else mini(15, (wave_index - 4) * 4)
	return {
		"count": count,
		"spawn_interval": interval,
		"weights": {
			"rusher": r_w, "brawler": b_w, "bombardier": bm_w, "skirmisher": sk_w,
			"elite_rusher": er_w, "elite_brawler": eb_w, "elite_bombardier": ebm_w, "elite_skirmisher": esk_w,
		},
	}

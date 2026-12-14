extends SceneTree
## Headless smoke test for Elephant Gauntlet.
## Run: godot --headless --path . -s res://tests/smoke_test.gd

const Objectives := preload("res://scripts/objectives.gd")


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("SMOKE TEST FAILED: " + msg)
	quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _run() -> void:
	var game_node := root.get_node_or_null("Game")
	_assert(game_node != null, "Game autoload missing")
	game_node.saving_enabled = false
	game_node.reset_save_data()

	# 1. Verify 10 progressive shipping objectives
	_assert(Objectives.LIST.size() == 10, "Expected 10 shipping objectives")
	_assert(int(Objectives.LIST[9]["reward_coins"]) > int(Objectives.LIST[0]["reward_coins"]), "Rewards should scale up")

	# 2. Load menu scene & test Settings update
	var err := change_scene_to_file("res://scenes/menu.tscn")
	_assert(err == OK, "Failed to load menu.tscn")
	await process_frame
	await process_frame
	game_node.update_settings(0.6, 0.7, false, 0)
	_assert(is_equal_approx(game_node.master_volume, 0.6), "Settings master_volume did not update")

	# 3. Start Voyage 1
	game_node.start_objective(0)
	await create_timer(0.45).timeout
	var ship := current_scene
	_assert(ship != null and ship.name == "ShipGame", "ShipGame scene did not load")
	_assert(ship.grid_cols == 24 and ship.grid_rows == 12, "Expected 24x12 grid stage")
	_assert(ship.cargo_cells.size() == 4 and ship.spawner_positions.size() > 0, "Stage JSON should load cargo and spawners")
	var nav_pt: Vector2 = ship._next_path_target(ship.grid_to_world(16, 5), ship.grid_to_world(5, 5), 15.0, true)
	_assert(absf(nav_pt.y - ship.grid_to_world(16, 5).y) > 1.0, "Enemy pathfinding should steer around wall obstacles")

	# 4. Test Water Attack
	ship.elephant_aim = Vector2.RIGHT
	var fired: bool = ship.fire_water_bolt()
	_assert(fired and ship.water_bolts.size() == 1, "Water attack should spawn a bolt")

	# 5. Test Invulnerable Dash ignores projectile damage
	var hp_before: int = ship.elephant_hp
	var dashed: bool = ship.try_dash(Vector2.UP)
	_assert(dashed and ship.is_elephant_invulnerable(), "Dash should grant invulnerability")
	ship.enemy_projectiles.append({
		"pos": ship.elephant_pos,
		"vel": Vector2.LEFT * 100.0,
		"damage": 25,
		"target_ship": false,
		"color": Color.RED,
		"life": 1.0,
	})
	await process_frame
	_assert(ship.elephant_hp == hp_before, "Invulnerable dash should prevent projectile damage")

	# 6. Test all 4 animal archetypes & permanent XP/currency on defeat
	ship.enemies.clear()
	ship._to_spawn.clear()
	ship.spawn_enemy("rusher", Vector2(520, 360))
	ship.spawn_enemy("brawler", Vector2(560, 360))
	ship.spawn_enemy("bombardier", Vector2(600, 360))
	ship.spawn_enemy("skirmisher", Vector2(640, 360))
	_assert(ship.enemies.size() == 4, "Should spawn all 4 animal archetypes")

	var e_rush: Dictionary = ship.spawn_enemy("elite_rusher", Vector2(680, 360))
	_assert(bool(e_rush["elite"]) and int(e_rush["hp"]) == 100 and int(e_rush["damage"]) == 30 and is_equal_approx(float(e_rush["speed"]), 100.0), "Elite Rusher should have 2x HP/damage and same speed")
	ship.enemies.remove_at(4)

	# Kill one enemy and verify XP + coins are recorded immediately
	ship._kill_enemy(0)
	_assert(game_node.elephant_xp > 0 or game_node.elephant_level > 0, "Killing enemy should grant permanent XP")
	_assert(game_node.currency > 0, "Killing enemy should grant coins")
	var xp_after_kill: int = game_node.elephant_xp
	var coins_after_kill: int = game_node.currency

	# Trigger defeat and verify XP & coins are kept
	ship._damage_order(9999)
	_assert(ship.state == ship.State.DEFEAT, "Destroying shipping order should trigger defeat")
	_assert(game_node.elephant_xp == xp_after_kill, "XP must be kept on defeat")
	_assert(game_node.currency == coins_after_kill, "Coins must be kept on defeat")

	# 7. Test Shop, Replacement Attacks, Equipment & Shipping Defenses
	game_node.add_currency(600)
	var base_hp: int = game_node.get_elephant_max_hp()
	_assert(game_node.buy_item("sailor_cap") and game_node.is_equipped("sailor_cap"), "Should buy and equip Sailor Cap")
	_assert(game_node.get_elephant_max_hp() > base_hp, "Sailor Cap should boost Max HP")
	_assert(game_node.buy_item("tidal_spread") and game_node.equipped_primary == "tidal_spread", "Should buy and equip Tidal Spread")
	_assert(game_node.buy_item("splash_slam") and game_node.equipped_dash == "splash_slam", "Should buy and equip Splash Slam Dash")
	_assert(game_node.buy_defense("reinforced_crates") and game_node.get_order_bonus_hp() == 35, "Should upgrade Reinforced Crates")
	_assert(game_node.buy_defense("spiked_barricade") and game_node.get_order_thorns() > 0, "Should upgrade Spiked Barricade")
	_assert(game_node.buy_defense("deck_swabbers") and game_node.get_wave_repair() > 0, "Should upgrade Deck Swabbers")

	game_node.start_objective(0)
	await create_timer(0.45).timeout
	ship = current_scene
	ship.water_bolts.clear()
	_assert(ship.fire_water_bolt() and ship.water_bolts.size() == 3, "Tidal Spread should fire 3 water bolts")
	_assert(ship.order_max_hp == int(Objectives.LIST[0]["order_hp"]) + 35, "Order Max HP should include Reinforced Crates bonus")

	# 8. Test Victory unlocks next objective and awards completion payout
	ship.enemies.clear()
	ship._to_spawn.clear()
	ship._on_victory()
	_assert(ship.state == ship.State.VICTORY, "Should enter VICTORY state")
	_assert(game_node.unlocked_objective == 1, "Completing objective 0 should unlock objective 1")
	_assert(game_node.currency >= int(Objectives.LIST[0]["reward_coins"]), "Victory should award objective coins")

	# 9. Test Unequipping Gear, Endless Practice, and Search for Power
	game_node.unequip_gear("head")
	_assert(String(game_node.equipped_gear["head"]) == "", "Should unequip head gear")

	game_node.start_endless()
	await create_timer(0.45).timeout
	ship = current_scene
	_assert(ship.game_mode == "endless" and game_node.best_endless_wave >= 1, "Endless Practice should start and record wave 1")

	game_node.start_power_search(0)
	await create_timer(0.45).timeout
	ship = current_scene
	_assert(ship.game_mode == "power", "Search for Power should start in power mode")

	print("ALL ELEPHANT GAUNTLET SMOKE TESTS PASSED!")
	quit(0)

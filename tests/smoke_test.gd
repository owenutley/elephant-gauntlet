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

	# Kill one enemy and verify XP + coins are recorded immediately
	ship._kill_enemy(0)
	_assert(game_node.elephant_xp > 0 or game_node.elephant_level > 1, "Killing enemy should grant permanent XP")
	_assert(game_node.currency > 0, "Killing enemy should grant coins")
	var xp_after_kill: int = game_node.elephant_xp
	var coins_after_kill: int = game_node.currency

	# Trigger defeat and verify XP & coins are kept
	ship._damage_order(9999)
	_assert(ship.state == ship.State.DEFEAT, "Destroying shipping order should trigger defeat")
	_assert(game_node.elephant_xp == xp_after_kill, "XP must be kept on defeat")
	_assert(game_node.currency == coins_after_kill, "Coins must be kept on defeat")

	# 7. Test Victory unlocks next objective and awards completion payout
	game_node.start_objective(0)
	await create_timer(0.45).timeout
	ship = current_scene
	ship.enemies.clear()
	ship._to_spawn.clear()
	ship._on_victory()
	_assert(ship.state == ship.State.VICTORY, "Should enter VICTORY state")
	_assert(game_node.unlocked_objective == 1, "Completing objective 0 should unlock objective 1")
	_assert(game_node.currency >= coins_after_kill + int(Objectives.LIST[0]["reward_coins"]), "Victory should award objective coins")

	print("ALL ELEPHANT GAUNTLET SMOKE TESTS PASSED!")
	quit(0)

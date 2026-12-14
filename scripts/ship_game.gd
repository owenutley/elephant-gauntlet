class_name ShipGame
extends Node2D
## Main gameplay scene for Elephant Gauntlet:
## Sailing ship deck, Shipping Order defense, Elephant (Water Attack + Invulnerable Dash),
## 4 Animal Opponent archetypes (Melee/Projectile x Target Ship/Player), and wave loop.

const Objectives := preload("res://scripts/objectives.gd")

const WORLD_SIZE := Vector2(1280.0, 720.0)
const DECK_TOP_Y := 130.0

const ELEPHANT_RADIUS := 20.0
const ELEPHANT_SPEED := 215.0
const WATER_MAX := 100.0
const WATER_COST := 7.5
const WATER_REGEN := 26.0
const SHOT_INTERVAL := 0.14
const WATER_BOLT_SPEED := 580.0
const WATER_BOLT_RADIUS := 7.0
const WATER_KNOCKBACK := 175.0

const DASH_DURATION := 0.25
const DASH_SPEED := 600.0

enum State { PLAYING, VICTORY, DEFEAT }

var state: State = State.PLAYING
var game_mode: String = "valuables"
var objective_index: int = 0
var objective_data: Dictionary = {}
var _xp_mult: float = 1.0
var _wave_spawn_interval: float = 1.4

var wave_index: int = 0
var total_waves: int = 1
var _to_spawn: Array[String] = []
var _spawn_timer: float = 0.0
var _wave_pause_timer: float = 0.0

## Grid Deck & Shipping Order
var grid_cols: int = 24
var grid_rows: int = 12
var cell_size: float = 40.0
var deck_rect: Rect2 = Rect2(160.0, DECK_TOP_Y, 960.0, 480.0)
var cargo_cells: Array[Rect2] = []
var wall_cells: Array[Rect2] = []
var block_cells: Array[Dictionary] = []
var spawner_positions: Array[Vector2] = []
var order_center: Vector2 = Vector2(400.0, 370.0)
var order_max_hp: int = 120
var order_hp: int = 120
var _ocean_scroll: float = 0.0

## Elephant
var elephant_pos: Vector2 = Vector2(490.0, 360.0)
var elephant_aim: Vector2 = Vector2.RIGHT
var elephant_max_hp: int = 100
var elephant_hp: int = 100
var water_pressure: float = WATER_MAX
var _shot_cd: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_speed: float = DASH_SPEED
var _hit_flash: float = 0.0
var _dash_afterimages: Array[Dictionary] = []

## Entities
var _next_enemy_id: int = 1
var enemies: Array[Dictionary] = []
var water_bolts: Array[Dictionary] = []
var enemy_projectiles: Array[Dictionary] = []
var splashes: Array[Dictionary] = []

## Run stats (for HUD & summary)
var run_xp: int = 0
var run_coins: int = 0
var run_kills: int = 0
var run_leveled_up: bool = false

## Input state (supports both real input and headless test overrides)
var _mouse_firing: bool = false
var _hud: CanvasLayer


func _ready() -> void:
	game_mode = Game.game_mode
	objective_index = Game.current_objective
	if game_mode == "endless":
		objective_data = {
			"name": "Endless Practice",
			"waves": 999,
			"order_hp": 140,
			"reward_coins": 0,
			"reward_xp": 0,
		}
		total_waves = 999
		_xp_mult = 1.0
	elif game_mode == "power":
		objective_data = Objectives.get_power_trial(objective_index)
		total_waves = int(objective_data["waves"])
		_xp_mult = float(objective_data.get("xp_mult", 2.0))
	else:
		objective_data = Objectives.get_objective(objective_index)
		total_waves = int(objective_data["waves"])
		_xp_mult = 1.0
	order_max_hp = int(objective_data["order_hp"]) + Game.get_order_bonus_hp()
	order_hp = order_max_hp

	elephant_max_hp = Game.get_elephant_max_hp()
	elephant_hp = elephant_max_hp
	load_stage(Objectives.get_stage_path(objective_data))

	var hud_script := load("res://scripts/ship_hud.gd")
	if hud_script:
		_hud = hud_script.new()
		add_child(_hud)
		_hud.setup(self)

	_start_wave(0)


func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_firing = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			try_dash()
	elif event.is_action_pressed("dash"):
		try_dash()


func _process(delta: float) -> void:
	_ocean_scroll = fmod(_ocean_scroll + delta * 110.0, 140.0)
	_update_splashes(delta)

	if state != State.PLAYING:
		queue_redraw()
		return

	_update_elephant(delta)
	_update_spawning(delta)
	_update_water_bolts(delta)
	_update_enemies(delta)
	_update_enemy_projectiles(delta)

	if _hud and _hud.has_method("refresh"):
		_hud.refresh()
	queue_redraw()


func is_elephant_invulnerable() -> bool:
	return _dash_timer > 0.0


func get_dash_cooldown_ratio() -> float:
	var cd := Game.get_dash_cooldown()
	return clampf(1.0 - (_dash_cd_timer / maxf(cd, 0.01)), 0.0, 1.0)


func try_dash(custom_dir: Vector2 = Vector2.ZERO) -> bool:
	if state != State.PLAYING or _dash_timer > 0.0 or _dash_cd_timer > 0.0:
		return false
	var dir := custom_dir
	if dir.length_squared() < 0.01:
		dir = _get_move_vector()
	if dir.length_squared() < 0.01:
		dir = elephant_aim
	var dash_data: Dictionary = Game.get_dash_ability()
	_dash_dir = dir.normalized()
	_dash_speed = float(dash_data["speed"])
	_dash_timer = float(dash_data["duration"])
	_dash_cd_timer = Game.get_dash_cooldown()
	return true


func fire_water_bolt() -> bool:
	var atk: Dictionary = Game.get_primary_attack()
	var w_cost: float = float(atk["water_cost"])
	if state != State.PLAYING or _shot_cd > 0.0 or water_pressure < w_cost:
		return false
	water_pressure = maxf(0.0, water_pressure - w_cost)
	_shot_cd = float(atk["shot_interval"])
	var count := int(atk["count"])
	var spread_rad := deg_to_rad(float(atk["spread_deg"]))
	var base_angle := elephant_aim.angle()
	var dmg := Game.get_water_damage()
	var b_speed := float(atk["bolt_speed"])
	var b_rad := float(atk["bolt_radius"])
	var b_kb := float(atk["knockback"])
	var b_pierce := int(atk["pierce"])
	for i in range(count):
		var offset := 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5) * spread_rad
		var dir := Vector2.from_angle(base_angle + offset)
		var muzzle := elephant_pos + dir * (ELEPHANT_RADIUS + 10.0)
		water_bolts.append({
			"pos": muzzle,
			"vel": dir * b_speed,
			"damage": dmg,
			"radius": b_rad,
			"knockback": b_kb,
			"pierce": b_pierce,
			"hit_ids": [],
			"life": 1.35,
		})
	return true


func _get_move_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _hud and _hud.has_method("get_move_stick_axis"):
		var stick: Vector2 = _hud.get_move_stick_axis()
		if stick.length_squared() > 0.04:
			v = stick
	return v.normalized() if v.length() > 1.0 else v


func _update_elephant(delta: float) -> void:
	_shot_cd = maxf(0.0, _shot_cd - delta)
	_dash_cd_timer = maxf(0.0, _dash_cd_timer - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)

	# Aiming
	var touch_aim := Vector2.ZERO
	if _hud and _hud.has_method("get_aim_stick_axis"):
		touch_aim = _hud.get_aim_stick_axis()
	if touch_aim.length_squared() > 0.05:
		elephant_aim = touch_aim.normalized()
	elif not Game.use_touch_controls():
		var to_mouse := get_global_mouse_position() - elephant_pos
		if to_mouse.length_squared() > 4.0:
			elephant_aim = to_mouse.normalized()

	# Movement or Dash
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		elephant_pos += _dash_dir * _dash_speed * delta
		_dash_afterimages.append({"pos": elephant_pos, "alpha": 0.55})
		if _dash_timer <= 0.0:
			var dash_data: Dictionary = Game.get_dash_ability()
			if float(dash_data["splash_radius"]) > 0.0:
				_trigger_dash_splash(
					float(dash_data["splash_radius"]),
					int(dash_data["splash_damage"]),
					float(dash_data["splash_knockback"])
				)
	else:
		var move := _get_move_vector()
		elephant_pos += move * Game.get_elephant_speed() * delta

	for i in range(_dash_afterimages.size() - 1, -1, -1):
		var alpha: float = float(_dash_afterimages[i]["alpha"]) - delta * 3.0
		_dash_afterimages[i]["alpha"] = alpha
		if alpha <= 0.0:
			_dash_afterimages.remove_at(i)

	elephant_pos = _resolve_solid_collisions(elephant_pos, ELEPHANT_RADIUS)

	# Water pressure regen & firing
	var firing := _mouse_firing or Input.is_action_pressed("shoot") or touch_aim.length_squared() > 0.25
	if firing:
		fire_water_bolt()
	else:
		water_pressure = minf(WATER_MAX, water_pressure + Game.get_water_regen() * delta)


func _start_wave(idx: int) -> void:
	wave_index = idx
	if idx > 0 and Game.get_wave_repair() > 0:
		order_hp = mini(order_max_hp, order_hp + Game.get_wave_repair())
	_to_spawn.clear()
	if game_mode == "endless":
		Game.record_endless_wave(idx + 1)
		var cfg := Objectives.get_endless_wave(idx)
		_wave_spawn_interval = float(cfg["spawn_interval"])
		for _i in range(int(cfg["count"])):
			_to_spawn.append(_pick_enemy_type(cfg["weights"]))
		if _hud and _hud.has_method("show_banner"):
			_hud.show_banner("ENDLESS WAVE %d" % (wave_index + 1))
	else:
		_wave_spawn_interval = float(objective_data["spawn_interval"])
		var count := Objectives.wave_enemy_count(objective_data, idx)
		for _i in range(count):
			_to_spawn.append(_pick_enemy_type(objective_data["weights"]))
		if _hud and _hud.has_method("show_banner"):
			_hud.show_banner("WAVE %d / %d" % [wave_index + 1, total_waves])
	_spawn_timer = 0.6


func _pick_enemy_type(weights: Dictionary) -> String:
	var total := 0
	for k in weights.keys():
		total += int(weights[k])
	if total <= 0:
		return "rusher"
	var roll := randi() % total
	var acc := 0
	for k in weights.keys():
		acc += int(weights[k])
		if roll < acc:
			return String(k)
	return "rusher"


func _update_spawning(delta: float) -> void:
	if not _to_spawn.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var kind: String = _to_spawn.pop_front()
			spawn_enemy(kind)
			_spawn_timer = _wave_spawn_interval
	elif enemies.is_empty():
		_wave_pause_timer += delta
		if _wave_pause_timer >= 1.2:
			_wave_pause_timer = 0.0
			if game_mode == "endless" or wave_index + 1 < total_waves:
				_start_wave(wave_index + 1)
			else:
				_on_victory()


func spawn_enemy(kind: String, custom_pos: Vector2 = Vector2(-1, -1)) -> Dictionary:
	var pos := custom_pos
	if pos.x < 0.0:
		if not spawner_positions.is_empty():
			pos = spawner_positions[randi() % spawner_positions.size()]
		else:
			pos = Vector2(deck_rect.end.x - 16.0, randf_range(deck_rect.position.y + 40.0, deck_rect.end.y - 40.0))

	var is_elite := kind.begins_with("elite_")
	var base_kind := kind.substr(6) if is_elite else kind

	var e := {
		"id": _next_enemy_id,
		"kind": kind,
		"elite": is_elite,
		"pos": pos,
		"vel": Vector2.ZERO,
		"knockback": Vector2.ZERO,
		"radius": 15.0,
		"hp": 30,
		"max_hp": 30,
		"speed": 95.0,
		"ranged": false,
		"target_ship": false,
		"attack_cd": randf_range(0.3, 0.8),
		"attack_rate": 1.2,
		"damage": 10,
		"coins": 3,
		"xp": 10,
		"color": Color(0.85, 0.50, 0.22),
	}

	match base_kind:
		"rusher":
			e["hp"] = 28
			e["max_hp"] = 28
			e["speed"] = 115.0
			e["target_ship"] = true
			e["ranged"] = false
			e["attack_rate"] = 1.0
			e["damage"] = 10
			e["coins"] = 3
			e["xp"] = 10
			e["color"] = Color(0.88, 0.54, 0.20)
		"brawler":
			e["hp"] = 45
			e["max_hp"] = 45
			e["speed"] = 95.0
			e["radius"] = 17.0
			e["target_ship"] = false
			e["ranged"] = false
			e["attack_rate"] = 1.1
			e["damage"] = 14
			e["coins"] = 4
			e["xp"] = 12
			e["color"] = Color(0.86, 0.28, 0.30)
		"bombardier":
			e["hp"] = 32
			e["max_hp"] = 32
			e["speed"] = 80.0
			e["target_ship"] = true
			e["ranged"] = true
			e["attack_rate"] = 2.0
			e["damage"] = 10
			e["coins"] = 5
			e["xp"] = 15
			e["color"] = Color(0.24, 0.78, 0.68)
		"skirmisher":
			e["hp"] = 34
			e["max_hp"] = 34
			e["speed"] = 105.0
			e["target_ship"] = false
			e["ranged"] = true
			e["attack_rate"] = 1.75
			e["damage"] = 12
			e["coins"] = 5
			e["xp"] = 15
			e["color"] = Color(0.72, 0.40, 0.90)

	if is_elite:
		e["hp"] = int(e["hp"]) * 2
		e["max_hp"] = int(e["hp"])
		e["damage"] = int(e["damage"]) * 2

	_next_enemy_id += 1
	enemies.append(e)
	return e


func _update_water_bolts(delta: float) -> void:
	for i in range(water_bolts.size() - 1, -1, -1):
		var b := water_bolts[i]
		b["pos"] += b["vel"] * delta
		b["life"] -= delta

		var b_rad := float(b.get("radius", WATER_BOLT_RADIUS))
		var remove: bool = float(b["life"]) <= 0.0 or not deck_rect.grow(24.0).has_point(b["pos"])
		if not remove and _hits_wall_or_block(b["pos"], b_rad, int(b["damage"]), GameTheme.COLOR_WATER):
			remove = true

		if not remove:
			var hit_ids: Array = b["hit_ids"]
			for j in range(enemies.size() - 1, -1, -1):
				var e := enemies[j]
				var eid := int(e["id"])
				if hit_ids.has(eid):
					continue
				if b["pos"].distance_to(e["pos"]) < float(e["radius"]) + b_rad:
					hit_ids.append(eid)
					e["hp"] -= int(b["damage"])
					e["knockback"] += b["vel"].normalized() * float(b.get("knockback", WATER_KNOCKBACK))
					_add_splash(b["pos"], GameTheme.COLOR_WATER, 16.0)
					if e["hp"] <= 0:
						_kill_enemy(j)
					if int(b["pierce"]) > 0:
						b["pierce"] = int(b["pierce"]) - 1
					else:
						remove = true
						break

		if remove:
			water_bolts.remove_at(i)


func _update_enemies(delta: float) -> void:
	for idx in range(enemies.size() - 1, -1, -1):
		var e := enemies[idx]
		e["attack_cd"] = maxf(0.0, float(e["attack_cd"]) - delta)
		var target_pos := elephant_pos
		var melee_dist := 0.0
		if bool(e["target_ship"]):
			var c_rect := _nearest_cargo_rect(Vector2(e["pos"]))
			var closest := Vector2(
				clampf(Vector2(e["pos"]).x, c_rect.position.x, c_rect.end.x),
				clampf(Vector2(e["pos"]).y, c_rect.position.y, c_rect.end.y)
			)
			target_pos = c_rect.get_center()
			melee_dist = Vector2(e["pos"]).distance_to(closest)
		else:
			melee_dist = Vector2(e["pos"]).distance_to(elephant_pos) - ELEPHANT_RADIUS
		var to_target: Vector2 = target_pos - Vector2(e["pos"])
		var dist := to_target.length()
		var dir := to_target.normalized() if dist > 0.01 else Vector2.RIGHT
		var nav_target := _next_path_target(Vector2(e["pos"]), target_pos, float(e["radius"]), bool(e["target_ship"]))
		var nav_delta: Vector2 = nav_target - Vector2(e["pos"])
		var nav_dir := nav_delta.normalized() if nav_delta.length() > 0.01 else dir

		var move_dir := Vector2.ZERO
		if bool(e["ranged"]):
			var desired_min := 210.0 if not bool(e["target_ship"]) else 230.0
			var desired_max := 290.0 if not bool(e["target_ship"]) else 320.0
			if dist > desired_max:
				move_dir = nav_dir
			elif dist < desired_min:
				move_dir = -dir
			else:
				# Strafe gently
				move_dir = Vector2(-dir.y, dir.x) * 0.55

			if dist < 380.0 and float(e["attack_cd"]) <= 0.0:
				e["attack_cd"] = float(e["attack_rate"])
				enemy_projectiles.append({
					"pos": e["pos"] + dir * (float(e["radius"]) + 6.0),
					"vel": dir * 270.0,
					"damage": int(e["damage"]),
					"target_ship": bool(e["target_ship"]),
					"color": e["color"],
					"life": 2.4,
				})
		else:
			var melee_range := float(e["radius"]) + 8.0
			if melee_dist > melee_range:
				move_dir = nav_dir
			elif float(e["attack_cd"]) <= 0.0:
				e["attack_cd"] = float(e["attack_rate"])
				if bool(e["target_ship"]):
					_damage_order(int(e["damage"]), idx)
				else:
					_damage_elephant(int(e["damage"]))

		if idx >= enemies.size() or enemies[idx] != e:
			continue
		e["pos"] += (move_dir * float(e["speed"]) + e["knockback"]) * delta
		e["knockback"] = e["knockback"].move_toward(Vector2.ZERO, 420.0 * delta)
		e["pos"] = _resolve_solid_collisions(e["pos"], float(e["radius"]))


func _update_enemy_projectiles(delta: float) -> void:
	for i in range(enemy_projectiles.size() - 1, -1, -1):
		var p := enemy_projectiles[i]
		p["pos"] += p["vel"] * delta
		p["life"] -= delta

		var remove: bool = float(p["life"]) <= 0.0 or not deck_rect.grow(24.0).has_point(p["pos"])
		if not remove and _hits_wall_or_block(p["pos"], 5.5, int(p["damage"]), p["color"]):
			remove = true

		# Hit Shipping Order
		if not remove:
			for c_rect in cargo_cells:
				if _circle_hits_rect(p["pos"], 5.5, c_rect):
					_damage_order(int(p["damage"]))
					_add_splash(p["pos"], GameTheme.COLOR_ORDER, 14.0)
					remove = true
					break

		# Hit Elephant (ignored while dashing / invulnerable!)
		if not remove and p["pos"].distance_to(elephant_pos) < ELEPHANT_RADIUS + 5.0:
			if not is_elephant_invulnerable():
				_damage_elephant(int(p["damage"]))
				_add_splash(p["pos"], GameTheme.COLOR_DANGER, 14.0)
				remove = true

		if remove:
			enemy_projectiles.remove_at(i)


func _kill_enemy(idx: int) -> void:
	var e := enemies[idx]
	var xp := roundi(float(e["xp"]) * _xp_mult)
	var coins := int(e["coins"])
	run_xp += xp
	run_coins += coins
	run_kills += 1
	if Game.add_xp(xp):
		run_leveled_up = true
	Game.add_currency(coins)
	_add_splash(e["pos"], e["color"], 22.0)
	enemies.remove_at(idx)


func _damage_elephant(amount: int) -> void:
	if is_elephant_invulnerable() or state != State.PLAYING:
		return
	elephant_hp = maxi(0, elephant_hp - amount)
	_hit_flash = 0.18
	if elephant_hp <= 0:
		_on_defeat("The elephant was overwhelmed!")


func _damage_order(amount: int, melee_attacker_idx: int = -1) -> void:
	if state != State.PLAYING:
		return
	var reduced := maxi(1, roundi(float(amount) * (1.0 - Game.get_order_damage_reduction())))
	order_hp = maxi(0, order_hp - reduced)
	if melee_attacker_idx >= 0 and melee_attacker_idx < enemies.size():
		var thorns := Game.get_order_thorns()
		if thorns > 0:
			var attacker := enemies[melee_attacker_idx]
			attacker["hp"] -= thorns
			_add_splash(attacker["pos"], GameTheme.COLOR_ORDER, 12.0)
			if int(attacker["hp"]) <= 0:
				_kill_enemy(melee_attacker_idx)
	if order_hp <= 0:
		_on_defeat("The shipping order was destroyed!")


func _trigger_dash_splash(radius: float, dmg: int, knockback: float) -> void:
	_add_splash(elephant_pos, GameTheme.COLOR_WATER, radius)
	for j in range(enemies.size() - 1, -1, -1):
		var e := enemies[j]
		var delta := Vector2(e["pos"]) - elephant_pos
		if delta.length() <= radius + float(e["radius"]):
			var dir := delta.normalized() if delta.length() > 0.01 else Vector2.RIGHT
			e["hp"] -= dmg
			e["knockback"] += dir * knockback
			if int(e["hp"]) <= 0:
				_kill_enemy(j)


func _on_victory() -> void:
	state = State.VICTORY
	var reward_coins := int(objective_data["reward_coins"])
	var reward_xp := int(objective_data["reward_xp"])
	run_coins += reward_coins
	run_xp += reward_xp
	if Game.add_xp(reward_xp):
		run_leveled_up = true
	Game.add_currency(reward_coins)
	if game_mode == "valuables":
		Game.complete_objective(objective_index)
	if _hud and _hud.has_method("show_end_screen"):
		var msg := "Power Trial Complete!" if game_mode == "power" else "Shipping Order Delivered!"
		_hud.show_end_screen(true, msg)


func _on_defeat(reason: String) -> void:
	state = State.DEFEAT
	if _hud and _hud.has_method("show_end_screen"):
		_hud.show_end_screen(false, reason)


func _add_splash(pos: Vector2, color: Color, radius: float) -> void:
	splashes.append({"pos": pos, "color": color, "radius": radius, "life": 0.22, "max_life": 0.22})


func _update_splashes(delta: float) -> void:
	for i in range(splashes.size() - 1, -1, -1):
		splashes[i]["life"] -= delta
		if splashes[i]["life"] <= 0.0:
			splashes.remove_at(i)


func load_stage(path: String) -> void:
	wall_cells.clear()
	block_cells.clear()
	cargo_cells.clear()
	spawner_positions.clear()

	var data: Dictionary = {}
	if FileAccess.file_exists(path):
		var raw := FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			data = parsed

	grid_cols = maxi(8, int(data.get("width", 24)))
	grid_rows = maxi(6, int(data.get("height", 12)))
	cell_size = maxf(24.0, float(data.get("cellSize", 40.0)))
	var total_w := float(grid_cols) * cell_size
	var total_h := float(grid_rows) * cell_size
	deck_rect = Rect2((WORLD_SIZE.x - total_w) * 0.5, DECK_TOP_Y, total_w, total_h)

	var p_data: Variant = data.get("player", {"x": 8, "y": 6})
	if p_data is Dictionary:
		elephant_pos = grid_to_world(int(p_data.get("x", 8)), int(p_data.get("y", 6)))

	var walls_arr: Variant = data.get("walls", [])
	if walls_arr is Array:
		for w in walls_arr:
			if w is Dictionary:
				wall_cells.append(_cell_rect(int(w.get("x", 0)), int(w.get("y", 0))))

	var blocks_arr: Variant = data.get("blocks", [])
	if blocks_arr is Array:
		for b in blocks_arr:
			if b is Dictionary:
				var hp := int(b.get("hp", 30))
				block_cells.append({
					"rect": _cell_rect(int(b.get("x", 0)), int(b.get("y", 0))),
					"hp": hp,
					"max_hp": hp,
				})

	var cargo_arr: Variant = data.get("cargo", data.get("targets", []))
	if cargo_arr is Array:
		for c in cargo_arr:
			if c is Dictionary:
				cargo_cells.append(_cell_rect(int(c.get("x", 5)), int(c.get("y", 5))))
	if cargo_cells.is_empty():
		for cx in [5, 6]:
			for cy in [5, 6]:
				cargo_cells.append(_cell_rect(cx, cy))

	var sum_pos := Vector2.ZERO
	for r in cargo_cells:
		sum_pos += r.get_center()
	order_center = sum_pos / float(cargo_cells.size())

	var sp_arr: Variant = data.get("spawners", data.get("portals", []))
	if sp_arr is Array:
		for sp in sp_arr:
			if sp is Dictionary:
				spawner_positions.append(grid_to_world(int(sp.get("x", 0)), int(sp.get("y", 0))))


func grid_to_world(gx: int, gy: int) -> Vector2:
	return deck_rect.position + Vector2(float(gx) + 0.5, float(gy) + 0.5) * cell_size


func _world_to_grid(pos: Vector2) -> Vector2i:
	var local := pos - deck_rect.position
	return Vector2i(
		clampi(int(floor(local.x / cell_size)), 0, grid_cols - 1),
		clampi(int(floor(local.y / cell_size)), 0, grid_rows - 1)
	)


func _is_cell_blocked(gx: int, gy: int) -> bool:
	if gx < 0 or gx >= grid_cols or gy < 0 or gy >= grid_rows:
		return true
	var center := grid_to_world(gx, gy)
	for w in wall_cells:
		if w.has_point(center):
			return true
	for blk in block_cells:
		if Rect2(blk["rect"]).has_point(center):
			return true
	for c in cargo_cells:
		if c.has_point(center):
			return true
	return false


func _has_clear_path(from_pos: Vector2, to_pos: Vector2, rad: float, target_is_cargo: bool) -> bool:
	var dist := from_pos.distance_to(to_pos)
	var steps := maxi(2, int(ceil(dist / (cell_size * 0.4))))
	var check_rad := maxf(4.0, rad * 0.75)
	for i in range(1, steps):
		var pt := from_pos.lerp(to_pos, float(i) / float(steps))
		for w in wall_cells:
			if _circle_hits_rect(pt, check_rad, w):
				return false
		for blk in block_cells:
			if _circle_hits_rect(pt, check_rad, blk["rect"]):
				return false
		if not target_is_cargo:
			for c in cargo_cells:
				if _circle_hits_rect(pt, check_rad, c):
					return false
	return true


func _next_path_target(from_pos: Vector2, to_pos: Vector2, rad: float, target_is_cargo: bool) -> Vector2:
	if _has_clear_path(from_pos, to_pos, rad, target_is_cargo):
		return to_pos

	var start := _world_to_grid(from_pos)
	var goal := _world_to_grid(to_pos)
	if start == goal:
		return to_pos

	var queue: Array[Vector2i] = [start]
	var parent: Dictionary = {start: start}
	var head := 0
	var found := false
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]

	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == goal:
			found = true
			break
		for d in dirs:
			var nxt := cur + d
			if parent.has(nxt):
				continue
			if nxt.x < 0 or nxt.x >= grid_cols or nxt.y < 0 or nxt.y >= grid_rows:
				continue
			if nxt != goal and _is_cell_blocked(nxt.x, nxt.y):
				continue
			# Prevent corner clipping on diagonal steps
			if d.x != 0 and d.y != 0:
				if _is_cell_blocked(cur.x + d.x, cur.y) or _is_cell_blocked(cur.x, cur.y + d.y):
					continue
			parent[nxt] = cur
			queue.append(nxt)

	if not found:
		return to_pos

	var step := goal
	while parent[step] != start:
		step = parent[step]
	return grid_to_world(step.x, step.y)


func _cell_rect(gx: int, gy: int) -> Rect2:
	var gx_c := clampi(gx, 0, grid_cols - 1)
	var gy_c := clampi(gy, 0, grid_rows - 1)
	return Rect2(deck_rect.position + Vector2(float(gx_c), float(gy_c)) * cell_size, Vector2(cell_size, cell_size))


func _nearest_cargo_rect(pos: Vector2) -> Rect2:
	if cargo_cells.is_empty():
		return Rect2(order_center - Vector2(20, 20), Vector2(40, 40))
	var best := cargo_cells[0]
	var best_d := pos.distance_squared_to(best.get_center())
	for i in range(1, cargo_cells.size()):
		var d := pos.distance_squared_to(cargo_cells[i].get_center())
		if d < best_d:
			best_d = d
			best = cargo_cells[i]
	return best


func _resolve_solid_collisions(pos: Vector2, rad: float) -> Vector2:
	var out := Vector2(
		clampf(pos.x, deck_rect.position.x + rad, deck_rect.end.x - rad),
		clampf(pos.y, deck_rect.position.y + rad, deck_rect.end.y - rad)
	)
	for w in wall_cells:
		out = _push_out_of_rect(out, rad, w)
	for blk in block_cells:
		out = _push_out_of_rect(out, rad, blk["rect"])
	for c in cargo_cells:
		out = _push_out_of_rect(out, rad, c)
	return out


func _push_out_of_rect(pos: Vector2, rad: float, rect: Rect2) -> Vector2:
	var closest := Vector2(
		clampf(pos.x, rect.position.x, rect.end.x),
		clampf(pos.y, rect.position.y, rect.end.y)
	)
	var delta := pos - closest
	var d_sq := delta.length_squared()
	if d_sq == 0.0:
		var center := rect.get_center()
		var to_pos := pos - center
		if absf(to_pos.x) > absf(to_pos.y):
			var sx := -1.0 if to_pos.x < 0.0 else 1.0
			return Vector2(rect.position.x - rad if sx < 0.0 else rect.end.x + rad, pos.y)
		var sy := -1.0 if to_pos.y < 0.0 else 1.0
		return Vector2(pos.x, rect.position.y - rad if sy < 0.0 else rect.end.y + rad)
	if d_sq < rad * rad:
		return closest + delta.normalized() * rad
	return pos


func _circle_hits_rect(pos: Vector2, rad: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(pos.x, rect.position.x, rect.end.x),
		clampf(pos.y, rect.position.y, rect.end.y)
	)
	return pos.distance_squared_to(closest) <= rad * rad


func _hits_wall_or_block(pos: Vector2, rad: float, dmg: int, splash_col: Color) -> bool:
	for w in wall_cells:
		if _circle_hits_rect(pos, rad, w):
			_add_splash(pos, splash_col, 12.0)
			return true
	for i in range(block_cells.size() - 1, -1, -1):
		var blk := block_cells[i]
		if _circle_hits_rect(pos, rad, blk["rect"]):
			blk["hp"] = int(blk["hp"]) - dmg
			_add_splash(pos, Color(0.76, 0.52, 0.24), 14.0)
			if int(blk["hp"]) <= 0:
				block_cells.remove_at(i)
			return true
	return false


func _draw() -> void:
	# 1. Ocean backdrop & scrolling wakes
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), GameTheme.COLOR_OCEAN_DARK)
	for row in range(20, int(WORLD_SIZE.y), 44):
		var y := float(row)
		for col in range(-140, int(WORLD_SIZE.x) + 140, 140):
			var x := float(col) - _ocean_scroll + (row % 88) * 0.35
			draw_line(Vector2(x, y), Vector2(x + 48.0, y), Color(0.14, 0.34, 0.50, 0.5), 2.0)

	# 2. Ship Hull, Deck & Subtle 24x12 Grid
	var bow_tip_x := deck_rect.end.x + 110.0
	var hull_poly := PackedVector2Array([
		Vector2(deck_rect.position.x - 24, deck_rect.position.y - 12),
		Vector2(deck_rect.end.x + 12, deck_rect.position.y - 12),
		Vector2(bow_tip_x, deck_rect.position.y + deck_rect.size.y * 0.5),
		Vector2(deck_rect.end.x + 12, deck_rect.end.y + 12),
		Vector2(deck_rect.position.x - 24, deck_rect.end.y + 12),
	])
	draw_colored_polygon(hull_poly, Color(0.28, 0.17, 0.09))
	draw_rect(deck_rect, Color(0.42, 0.27, 0.14))

	# Deck planks & subtle grid lines
	for gx in range(1, grid_cols):
		var lx := deck_rect.position.x + float(gx) * cell_size
		draw_line(Vector2(lx, deck_rect.position.y), Vector2(lx, deck_rect.end.y), Color(0.30, 0.19, 0.09, 0.35), 1.0)
	for gy in range(1, grid_rows):
		var ly := deck_rect.position.y + float(gy) * cell_size
		draw_line(Vector2(deck_rect.position.x, ly), Vector2(deck_rect.end.x, ly), Color(0.32, 0.20, 0.10, 0.55), 1.5)
	draw_rect(deck_rect, GameTheme.COLOR_BORDER, false, 4.0)

	# Boarding spawner markers
	for sp in spawner_positions:
		draw_circle(sp, 6.0, Color(0.92, 0.35, 0.25, 0.45))

	# 3. Shipping Order (Cargo cells)
	for c_rect in cargo_cells:
		var inner := c_rect.grow(-4.0)
		draw_rect(inner, Color(0.78, 0.54, 0.24))
		draw_rect(inner, GameTheme.COLOR_GOLD, false, 2.0)
		draw_line(inner.position, inner.end, Color(0.55, 0.36, 0.14), 2.0)

	# 4. Solid Walls (Masts / Ship Fixtures) & Destructible Blocks
	for w_rect in wall_cells:
		var inner := w_rect.grow(-3.0)
		draw_rect(inner, Color(0.22, 0.14, 0.08))
		draw_rect(inner, GameTheme.COLOR_BORDER, false, 2.5)
	for blk in block_cells:
		var b_rect: Rect2 = blk["rect"]
		var ratio := float(blk["hp"]) / maxf(1.0, float(blk["max_hp"]))
		var inner := b_rect.grow(-5.0)
		draw_rect(inner, Color(0.58 * ratio + 0.2, 0.38 * ratio + 0.1, 0.18))
		draw_rect(inner, Color(0.35, 0.22, 0.10), false, 2.0)

	# 5. Dash afterimages
	for img in _dash_afterimages:
		draw_circle(Vector2(img["pos"]), ELEPHANT_RADIUS, Color(0.45, 0.85, 1.0, float(img["alpha"])))

	# 6. Enemies
	for e in enemies:
		var ep: Vector2 = e["pos"]
		var er: float = e["radius"]
		draw_circle(ep, er, e["color"])
		draw_arc(ep, er, 0.0, TAU, 20, Color(0.1, 0.1, 0.12, 0.7), 2.0)
		if bool(e.get("elite", false)):
			draw_arc(ep, er + 3.0, 0.0, TAU, 24, Color.BLACK, 3.0)
		# Small role indicator: ring if ranged, dot if targets ship
		if bool(e["ranged"]):
			draw_arc(ep, er * 0.55, 0.0, TAU, 14, Color.WHITE, 1.5)
		if bool(e["target_ship"]):
			draw_circle(ep, 4.0, GameTheme.COLOR_ORDER)

	# 7. Elephant
	var el_col := Color(0.58, 0.66, 0.78)
	if is_elephant_invulnerable():
		el_col = Color(0.45, 0.88, 1.0, 0.8)
	elif _hit_flash > 0.0:
		el_col = GameTheme.COLOR_DANGER
	var side := Vector2(-elephant_aim.y, elephant_aim.x)
	draw_circle(elephant_pos + side * 16.0, 10.0, Color(0.46, 0.53, 0.65))
	draw_circle(elephant_pos - side * 16.0, 10.0, Color(0.46, 0.53, 0.65))
	draw_circle(elephant_pos, ELEPHANT_RADIUS, el_col)
	var body_id := String(Game.equipped_gear.get("body", ""))
	if body_id != "" and ShopCatalog.EQUIPMENT.has(body_id):
		var b_col: Color = ShopCatalog.EQUIPMENT[body_id]["color"]
		draw_arc(elephant_pos, ELEPHANT_RADIUS - 3.0, 0.0, TAU, 22, b_col, 5.0)

	var trunk_tip := elephant_pos + elephant_aim * (ELEPHANT_RADIUS + 14.0)
	draw_line(elephant_pos, trunk_tip, el_col, 9.0, true)
	var trunk_id := String(Game.equipped_gear.get("trunk", ""))
	if trunk_id != "" and ShopCatalog.EQUIPMENT.has(trunk_id):
		var t_col: Color = ShopCatalog.EQUIPMENT[trunk_id]["color"]
		draw_circle(trunk_tip - elephant_aim * 4.0, 6.0, t_col)
	draw_circle(trunk_tip, 4.5, GameTheme.COLOR_WATER)

	var head_id := String(Game.equipped_gear.get("head", ""))
	if head_id != "" and ShopCatalog.EQUIPMENT.has(head_id):
		var h_col: Color = ShopCatalog.EQUIPMENT[head_id]["color"]
		draw_circle(elephant_pos + elephant_aim * 4.0, 10.0, h_col)
		draw_arc(elephant_pos + elephant_aim * 4.0, 10.0, 0.0, TAU, 16, GameTheme.COLOR_GOLD, 1.5)

	# 8. Projectiles & Splashes
	for b in water_bolts:
		var b_rad := float(b.get("radius", WATER_BOLT_RADIUS))
		draw_circle(b["pos"], b_rad, GameTheme.COLOR_WATER)
		draw_circle(b["pos"], b_rad * 0.5, Color.WHITE)

	for p in enemy_projectiles:
		draw_circle(p["pos"], 5.5, p["color"])
		draw_arc(p["pos"], 5.5, 0.0, TAU, 12, Color.WHITE, 1.2)

	for s in splashes:
		var t := float(s["life"]) / float(s["max_life"])
		var c: Color = s["color"]
		draw_arc(s["pos"], float(s["radius"]) * (1.2 - t * 0.5), 0.0, TAU, 18, Color(c.r, c.g, c.b, t), 2.5)

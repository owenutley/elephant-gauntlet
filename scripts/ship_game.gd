class_name ShipGame
extends Node2D
## Main gameplay scene for Elephant Gauntlet:
## Sailing ship deck, Shipping Order defense, Elephant (Water Attack + Invulnerable Dash),
## 4 Animal Opponent archetypes (Melee/Projectile x Target Ship/Player), and wave loop.

const Objectives := preload("res://scripts/objectives.gd")

const WORLD_SIZE := Vector2(1280.0, 720.0)
const DECK_RECT := Rect2(170.0, 125.0, 920.0, 470.0)
const BOW_TIP_X := 1190.0

const ORDER_POS := Vector2(370.0, 360.0)
const ORDER_RADIUS := 36.0
const MAST_POS := Vector2(730.0, 360.0)
const MAST_RADIUS := 24.0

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

## Ship & Shipping Order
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
	elephant_pos = Vector2(490.0, 360.0)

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

	elephant_pos = _clamp_to_deck(elephant_pos, ELEPHANT_RADIUS)
	elephant_pos = _push_out_of_circle(elephant_pos, ELEPHANT_RADIUS, MAST_POS, MAST_RADIUS)
	elephant_pos = _push_out_of_circle(elephant_pos, ELEPHANT_RADIUS, ORDER_POS, ORDER_RADIUS)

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
		var edge := randi() % 3
		if edge == 0:  # Top (port) railing
			pos = Vector2(randf_range(DECK_RECT.position.x + 80.0, DECK_RECT.end.x - 40.0), DECK_RECT.position.y + 12.0)
		elif edge == 1:  # Bottom (starboard) railing
			pos = Vector2(randf_range(DECK_RECT.position.x + 80.0, DECK_RECT.end.x - 40.0), DECK_RECT.end.y - 12.0)
		else:  # Right (bow) railing
			pos = Vector2(DECK_RECT.end.x - 16.0, randf_range(DECK_RECT.position.y + 60.0, DECK_RECT.end.y - 60.0))

	var e := {
		"id": _next_enemy_id,
		"kind": kind,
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

	match kind:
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

	_next_enemy_id += 1
	enemies.append(e)
	return e


func _update_water_bolts(delta: float) -> void:
	for i in range(water_bolts.size() - 1, -1, -1):
		var b := water_bolts[i]
		b["pos"] += b["vel"] * delta
		b["life"] -= delta

		var b_rad := float(b.get("radius", WATER_BOLT_RADIUS))
		var remove: bool = float(b["life"]) <= 0.0 or not DECK_RECT.grow(24.0).has_point(b["pos"])
		if not remove and b["pos"].distance_to(MAST_POS) < MAST_RADIUS + b_rad:
			_add_splash(b["pos"], GameTheme.COLOR_WATER, 12.0)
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
		var target_pos := ORDER_POS if bool(e["target_ship"]) else elephant_pos
		var target_rad := ORDER_RADIUS if bool(e["target_ship"]) else ELEPHANT_RADIUS
		var to_target: Vector2 = target_pos - Vector2(e["pos"])
		var dist := to_target.length()
		var dir := to_target.normalized() if dist > 0.01 else Vector2.RIGHT

		var move_dir := Vector2.ZERO
		if bool(e["ranged"]):
			var desired_min := 210.0 if not bool(e["target_ship"]) else 230.0
			var desired_max := 290.0 if not bool(e["target_ship"]) else 320.0
			if dist > desired_max:
				move_dir = dir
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
			var melee_range := target_rad + float(e["radius"]) + 6.0
			if dist > melee_range:
				move_dir = dir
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
		e["pos"] = _clamp_to_deck(e["pos"], float(e["radius"]))
		e["pos"] = _push_out_of_circle(e["pos"], float(e["radius"]), MAST_POS, MAST_RADIUS)
		e["pos"] = _push_out_of_circle(e["pos"], float(e["radius"]), ORDER_POS, ORDER_RADIUS)


func _update_enemy_projectiles(delta: float) -> void:
	for i in range(enemy_projectiles.size() - 1, -1, -1):
		var p := enemy_projectiles[i]
		p["pos"] += p["vel"] * delta
		p["life"] -= delta

		var remove: bool = float(p["life"]) <= 0.0 or not DECK_RECT.grow(24.0).has_point(p["pos"])
		if not remove and p["pos"].distance_to(MAST_POS) < MAST_RADIUS + 5.0:
			_add_splash(p["pos"], p["color"], 10.0)
			remove = true

		# Hit Shipping Order
		if not remove and p["pos"].distance_to(ORDER_POS) < ORDER_RADIUS + 5.0:
			_damage_order(int(p["damage"]))
			_add_splash(p["pos"], GameTheme.COLOR_ORDER, 14.0)
			remove = true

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


func _clamp_to_deck(pos: Vector2, rad: float) -> Vector2:
	return Vector2(
		clampf(pos.x, DECK_RECT.position.x + rad, DECK_RECT.end.x - rad),
		clampf(pos.y, DECK_RECT.position.y + rad, DECK_RECT.end.y - rad)
	)


func _push_out_of_circle(pos: Vector2, rad: float, center: Vector2, c_rad: float) -> Vector2:
	var delta := pos - center
	var min_d := rad + c_rad
	var d := delta.length()
	if d < min_d:
		var n := delta / d if d > 0.001 else Vector2.RIGHT
		return center + n * min_d
	return pos


func _draw() -> void:
	# 1. Ocean backdrop & scrolling wakes
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), GameTheme.COLOR_OCEAN_DARK)
	for row in range(20, int(WORLD_SIZE.y), 44):
		var y := float(row)
		for col in range(-140, int(WORLD_SIZE.x) + 140, 140):
			var x := float(col) - _ocean_scroll + (row % 88) * 0.35
			draw_line(Vector2(x, y), Vector2(x + 48.0, y), Color(0.14, 0.34, 0.50, 0.5), 2.0)

	# 2. Ship Hull & Deck
	var hull_poly := PackedVector2Array([
		Vector2(DECK_RECT.position.x - 24, DECK_RECT.position.y - 12),
		Vector2(DECK_RECT.end.x + 12, DECK_RECT.position.y - 12),
		Vector2(BOW_TIP_X + 20, DECK_RECT.position.y + DECK_RECT.size.y * 0.5),
		Vector2(DECK_RECT.end.x + 12, DECK_RECT.end.y + 12),
		Vector2(DECK_RECT.position.x - 24, DECK_RECT.end.y + 12),
	])
	draw_colored_polygon(hull_poly, Color(0.28, 0.17, 0.09))
	draw_rect(DECK_RECT, Color(0.42, 0.27, 0.14))

	# Deck planks
	for py in range(int(DECK_RECT.position.y) + 28, int(DECK_RECT.end.y), 28):
		draw_line(
			Vector2(DECK_RECT.position.x, float(py)),
			Vector2(DECK_RECT.end.x, float(py)),
			Color(0.32, 0.20, 0.10, 0.7),
			1.5
		)
	draw_rect(DECK_RECT, GameTheme.COLOR_BORDER, false, 4.0)

	# 3. Shipping Order (Cargo pile)
	draw_circle(ORDER_POS, ORDER_RADIUS + 4.0, Color(0.12, 0.08, 0.04, 0.55))
	draw_rect(Rect2(ORDER_POS - Vector2(26, 24), Vector2(24, 22)), Color(0.76, 0.52, 0.24))
	draw_rect(Rect2(ORDER_POS - Vector2(26, 24), Vector2(24, 22)), GameTheme.COLOR_GOLD, false, 2.0)
	draw_rect(Rect2(ORDER_POS + Vector2(2, -20), Vector2(24, 24)), Color(0.68, 0.45, 0.20))
	draw_rect(Rect2(ORDER_POS + Vector2(2, -20), Vector2(24, 24)), GameTheme.COLOR_GOLD, false, 2.0)
	draw_rect(Rect2(ORDER_POS + Vector2(-14, 2), Vector2(30, 22)), Color(0.82, 0.58, 0.26))
	draw_rect(Rect2(ORDER_POS + Vector2(-14, 2), Vector2(30, 22)), GameTheme.COLOR_GOLD, false, 2.0)

	# 4. Mast
	draw_circle(MAST_POS, MAST_RADIUS, Color(0.24, 0.14, 0.08))
	draw_arc(MAST_POS, MAST_RADIUS, 0.0, TAU, 24, GameTheme.COLOR_BORDER, 2.5)

	# 5. Dash afterimages
	for img in _dash_afterimages:
		draw_circle(Vector2(img["pos"]), ELEPHANT_RADIUS, Color(0.45, 0.85, 1.0, float(img["alpha"])))

	# 6. Enemies
	for e in enemies:
		var ep: Vector2 = e["pos"]
		var er: float = e["radius"]
		draw_circle(ep, er, e["color"])
		draw_arc(ep, er, 0.0, TAU, 20, Color(0.1, 0.1, 0.12, 0.7), 2.0)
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

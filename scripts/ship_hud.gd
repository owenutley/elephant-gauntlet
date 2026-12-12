extends CanvasLayer
## In-game HUD, Pause Menu (with Settings), End-of-Round Summary, and Touch Controls.

const TouchJoystick := preload("res://scripts/ui/virtual_joystick.gd")
const Objectives := preload("res://scripts/objectives.gd")

var _game: ShipGame

var _order_bar: ProgressBar
var _order_lbl: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _water_bar: ProgressBar
var _dash_bar: ProgressBar
var _voyage_lbl: Label
var _prog_lbl: Label
var _pause_btn: Button

var _banner_lbl: Label
var _banner_timer: float = 0.0

var _pause_panel: PanelContainer
var _settings_panel: SettingsPanel
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _next_btn: Button

var _move_stick: Control
var _aim_stick: Control
var _dash_touch_btn: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(game_node: ShipGame) -> void:
	_game = game_node
	_build_ui()
	Game.touch_mode_changed.connect(_update_touch_visibility)
	_update_touch_visibility(Game.use_touch_controls())
	refresh()


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		_banner_lbl.modulate.a = clampf(_banner_timer, 0.0, 1.0)
		if _banner_timer <= 0.0:
			_banner_lbl.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back") and _game and _game.state == _game.State.PLAYING:
		if _settings_panel.visible:
			_settings_panel.visible = false
			_pause_panel.visible = true
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top HUD bar
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 16
	top_panel.offset_right = -16
	top_panel.offset_top = 10
	top_panel.offset_bottom = 86
	GameTheme.style_panel(top_panel, true)
	root.add_child(top_panel)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	top_panel.add_child(top_row)

	# Left: Bars
	var bars := GridContainer.new()
	bars.columns = 2
	bars.add_theme_constant_override("h_separation", 14)
	bars.add_theme_constant_override("v_separation", 6)
	top_row.add_child(bars)

	var o_pack := _make_bar("Order", GameTheme.COLOR_ORDER)
	_order_bar = o_pack["bar"]
	_order_lbl = o_pack["lbl"]
	bars.add_child(o_pack["box"])

	var h_pack := _make_bar("Elephant", GameTheme.COLOR_HP)
	_hp_bar = h_pack["bar"]
	_hp_lbl = h_pack["lbl"]
	bars.add_child(h_pack["box"])

	var w_pack := _make_bar("Water", GameTheme.COLOR_WATER)
	_water_bar = w_pack["bar"]
	bars.add_child(w_pack["box"])

	var d_pack := _make_bar("Dash", GameTheme.COLOR_GOLD)
	_dash_bar = d_pack["bar"]
	bars.add_child(d_pack["box"])

	# Center: Voyage & Wave
	_voyage_lbl = Label.new()
	_voyage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voyage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(_voyage_lbl, 17, GameTheme.COLOR_GOLD)
	top_row.add_child(_voyage_lbl)

	# Right: Level, Coins, Pause
	_prog_lbl = Label.new()
	_prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GameTheme.style_label(_prog_lbl, 15, GameTheme.COLOR_TEXT)
	top_row.add_child(_prog_lbl)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(44, 40)
	GameTheme.style_button(_pause_btn, false, 16)
	_pause_btn.pressed.connect(_toggle_pause)
	top_row.add_child(_pause_btn)

	# Wave Banner
	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_top = 104
	_banner_lbl.offset_left = -220
	_banner_lbl.offset_right = 220
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.visible = false
	GameTheme.style_label(_banner_lbl, 28, GameTheme.COLOR_GOLD)
	root.add_child(_banner_lbl)

	# Touch controls
	_move_stick = TouchJoystick.new()
	_move_stick.zone_width = 0.45
	_move_stick.zone_on_right = false
	root.add_child(_move_stick)

	_aim_stick = TouchJoystick.new()
	_aim_stick.zone_width = 0.45
	_aim_stick.zone_on_right = true
	_aim_stick.accent_color = GameTheme.COLOR_GOLD
	root.add_child(_aim_stick)

	_dash_touch_btn = Button.new()
	_dash_touch_btn.text = "DASH"
	_dash_touch_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dash_touch_btn.offset_left = -124
	_dash_touch_btn.offset_top = -92
	_dash_touch_btn.offset_right = -24
	_dash_touch_btn.offset_bottom = -28
	GameTheme.style_button(_dash_touch_btn, true, 16)
	_dash_touch_btn.pressed.connect(func(): _game.try_dash())
	root.add_child(_dash_touch_btn)
	_aim_stick.ignore_controls = [_pause_btn, _dash_touch_btn]
	_move_stick.ignore_controls = [_pause_btn]

	# Modal Center Container
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	# Pause Panel
	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(360, 0)
	_pause_panel.visible = false
	GameTheme.style_panel(_pause_panel)
	center.add_child(_pause_panel)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(p_title, 24, GameTheme.COLOR_GOLD)
	p_vbox.add_child(p_title)

	var resume_btn := Button.new()
	resume_btn.text = "Resume"
	GameTheme.style_button(resume_btn, true, 18)
	resume_btn.pressed.connect(_toggle_pause)
	p_vbox.add_child(resume_btn)

	var p_settings_btn := Button.new()
	p_settings_btn.text = "Settings"
	GameTheme.style_button(p_settings_btn, false, 17)
	p_settings_btn.pressed.connect(func():
		_pause_panel.visible = false
		_settings_panel.refresh_from_game()
		_settings_panel.visible = true
	)
	p_vbox.add_child(p_settings_btn)

	var p_retry_btn := Button.new()
	p_retry_btn.text = "Restart"
	GameTheme.style_button(p_retry_btn, false, 17)
	p_retry_btn.pressed.connect(func(): _restart_current())
	p_vbox.add_child(p_retry_btn)

	var p_menu_btn := Button.new()
	p_menu_btn.text = "Main Menu"
	GameTheme.style_button(p_menu_btn, false, 17)
	p_menu_btn.pressed.connect(func(): Game.go_to_menu())
	p_vbox.add_child(p_menu_btn)

	# Pause Settings Panel
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.closed.connect(func():
		_settings_panel.visible = false
		_pause_panel.visible = true
	)
	center.add_child(_settings_panel)

	# End-of-round Summary Panel
	_end_panel = PanelContainer.new()
	_end_panel.custom_minimum_size = Vector2(440, 0)
	_end_panel.visible = false
	GameTheme.style_panel(_end_panel)
	center.add_child(_end_panel)

	var e_vbox := VBoxContainer.new()
	e_vbox.add_theme_constant_override("separation", 12)
	_end_panel.add_child(e_vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(_end_title, 26, GameTheme.COLOR_GOLD)
	e_vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(_end_stats, 16, GameTheme.COLOR_TEXT)
	e_vbox.add_child(_end_stats)

	_next_btn = Button.new()
	_next_btn.text = "Next Voyage"
	GameTheme.style_button(_next_btn, true, 18)
	_next_btn.pressed.connect(func():
		if _game.game_mode == "power":
			Game.start_power_search(_game.objective_index + 1)
		else:
			Game.start_objective(_game.objective_index + 1)
	)
	e_vbox.add_child(_next_btn)

	var e_retry := Button.new()
	e_retry.text = "Retry"
	GameTheme.style_button(e_retry, false, 17)
	e_retry.pressed.connect(func(): _restart_current())
	e_vbox.add_child(e_retry)

	var e_menu := Button.new()
	e_menu.text = "Main Menu"
	GameTheme.style_button(e_menu, false, 17)
	e_menu.pressed.connect(func(): Game.go_to_menu())
	e_vbox.add_child(e_menu)


func _make_bar(title_text: String, fill_color: Color) -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = title_text
	lbl.custom_minimum_size = Vector2(68, 0)
	GameTheme.style_label(lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	box.add_child(lbl)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110, 14)
	bar.show_percentage = false
	GameTheme.style_progress_bar(bar, fill_color)
	box.add_child(bar)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(42, 0)
	GameTheme.style_label(val_lbl, 12, GameTheme.COLOR_TEXT)
	box.add_child(val_lbl)
	return {"box": box, "bar": bar, "lbl": val_lbl}


func refresh() -> void:
	if not _game:
		return
	_order_bar.max_value = _game.order_max_hp
	_order_bar.value = _game.order_hp
	_order_lbl.text = "%d" % _game.order_hp

	_hp_bar.max_value = _game.elephant_max_hp
	_hp_bar.value = _game.elephant_hp
	_hp_lbl.text = "%d" % _game.elephant_hp

	_water_bar.max_value = _game.WATER_MAX
	_water_bar.value = _game.water_pressure

	_dash_bar.max_value = 1.0
	_dash_bar.value = _game.get_dash_cooldown_ratio()

	if _game.game_mode == "endless":
		_voyage_lbl.text = "Endless Practice  |  Wave %d (Best: %d)" % [_game.wave_index + 1, Game.best_endless_wave]
	elif _game.game_mode == "power":
		_voyage_lbl.text = "Search for Power: %s  |  Wave %d / %d" % [
			_game.objective_data.get("name", ""),
			_game.wave_index + 1,
			_game.total_waves,
		]
	else:
		_voyage_lbl.text = "Valuables %d: %s  |  Wave %d / %d" % [
			_game.objective_index + 1,
			_game.objective_data.get("name", ""),
			_game.wave_index + 1,
			_game.total_waves,
		]
	_prog_lbl.text = "Lv.%d  |  %d Coins" % [Game.elephant_level, Game.currency]


func show_banner(text: String) -> void:
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_banner_lbl.modulate.a = 1.0
	_banner_timer = 1.8


func show_end_screen(victory: bool, reason: String) -> void:
	_pause_panel.visible = false
	_settings_panel.visible = false
	_end_panel.visible = true
	_end_title.text = "VOYAGE COMPLETE!" if victory else "VOYAGE FAILED"
	GameTheme.style_label(_end_title, 26, GameTheme.COLOR_GOLD if victory else GameTheme.COLOR_DANGER)

	var lv_note := "\nLEVEL UP! Elephant is now Lv.%d!" % Game.elephant_level if _game.run_leveled_up else ""
	var keep_note := "\n(All XP & Coins earned were kept!)" if not victory else ""
	_end_stats.text = "%s\n\nEnemies Defeated: %d\nXP Earned: +%d%s\nCoins Earned: +%d%s" % [
		reason, _game.run_kills, _game.run_xp, lv_note, _game.run_coins, keep_note
	]
	if _game.game_mode == "power":
		_next_btn.visible = victory and _game.objective_index + 1 < Objectives.POWER_TRIALS.size()
	elif _game.game_mode == "valuables":
		_next_btn.visible = victory and _game.objective_index + 1 < Objectives.LIST.size()
	else:
		_next_btn.visible = false


func _restart_current() -> void:
	if _game.game_mode == "endless":
		Game.start_endless()
	elif _game.game_mode == "power":
		Game.start_power_search(_game.objective_index)
	else:
		Game.start_objective(_game.objective_index)


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	_pause_panel.visible = paused
	if not paused:
		_settings_panel.visible = false


func _update_touch_visibility(enabled: bool) -> void:
	_move_stick.visible = enabled
	_aim_stick.visible = enabled
	_dash_touch_btn.visible = enabled


func get_move_stick_axis() -> Vector2:
	return _move_stick.axis if _move_stick else Vector2.ZERO


func get_aim_stick_axis() -> Vector2:
	return _aim_stick.axis if _aim_stick else Vector2.ZERO

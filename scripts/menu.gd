extends Node2D
## Title menu and 3-tab hub (Battles, Shopping, Loadout) with consistent GameTheme styling,
## Settings page, and persistent Elephant Level / XP / Currency header.

const Objectives := preload("res://scripts/objectives.gd")

enum Page { MAIN, BATTLES, SHOP, LOADOUT, SETTINGS }
enum BattleMode { VALUABLES, ENDLESS, POWER }

var _page: Page = Page.MAIN
var _battle_mode: BattleMode = BattleMode.VALUABLES
var _scroll_offset: float = 0.0

var _main_panel: PanelContainer
var _hub_box: VBoxContainer
var _nav_btns: Dictionary = {}
var _battles_panel: PanelContainer
var _battle_tab_btns: Dictionary = {}
var _valuables_box: Control
var _endless_box: Control
var _endless_best_lbl: Label
var _power_box: Control
var _shop_panel: ShopPanel
var _settings_panel: SettingsPanel

var _level_label: Label
var _xp_bar: ProgressBar
var _xp_text: Label
var _coins_label: Label
var _objective_buttons: Array[Button] = []


func _ready() -> void:
	_build_ui()
	Game.progression_changed.connect(_refresh_header)
	_refresh_header()
	_show_page(Page.MAIN)


func _process(delta: float) -> void:
	_scroll_offset = fmod(_scroll_offset + delta * 55.0, 120.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back") and _page != Page.MAIN:
		_show_page(Page.MAIN)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), GameTheme.COLOR_OCEAN_DARK)

	for row in range(0, int(vp.y), 48):
		var y := float(row)
		for col in range(-120, int(vp.x) + 120, 120):
			var x := float(col) - _scroll_offset + (row % 96) * 0.4
			draw_line(Vector2(x, y), Vector2(x + 42.0, y), Color(0.14, 0.32, 0.48, 0.45), 2.0)

	var cx := vp.x * 0.5
	var cy := vp.y * 0.80
	var hull := PackedVector2Array([
		Vector2(cx - 210, cy - 18),
		Vector2(cx + 170, cy - 18),
		Vector2(cx + 240, cy + 4),
		Vector2(cx + 165, cy + 28),
		Vector2(cx - 195, cy + 28),
	])
	draw_colored_polygon(hull, Color(0.24, 0.15, 0.09, 0.55))
	draw_polyline(hull + PackedVector2Array([hull[0]]), Color(0.84, 0.67, 0.32, 0.35), 2.0)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	# Top persistent progression bar
	var header_panel := PanelContainer.new()
	header_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header_panel.offset_left = 24
	header_panel.offset_right = -24
	header_panel.offset_top = 12
	header_panel.offset_bottom = 70
	GameTheme.style_panel(header_panel, true)
	root.add_child(header_panel)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 20)
	header_panel.add_child(header_row)

	var brand := Label.new()
	brand.text = "ELEPHANT GAUNTLET"
	GameTheme.style_label(brand, 22, GameTheme.COLOR_GOLD)
	header_row.add_child(brand)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	_level_label = Label.new()
	GameTheme.style_label(_level_label, 17, GameTheme.COLOR_WATER)
	header_row.add_child(_level_label)

	var xp_box := VBoxContainer.new()
	xp_box.custom_minimum_size = Vector2(180, 0)
	xp_box.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_child(xp_box)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(180, 14)
	_xp_bar.show_percentage = false
	GameTheme.style_progress_bar(_xp_bar, GameTheme.COLOR_WATER)
	xp_box.add_child(_xp_bar)

	_xp_text = Label.new()
	_xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(_xp_text, 12, GameTheme.COLOR_TEXT_MUTED)
	xp_box.add_child(_xp_text)

	_coins_label = Label.new()
	GameTheme.style_label(_coins_label, 18, GameTheme.COLOR_GOLD)
	header_row.add_child(_coins_label)

	# Center container for pages
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 74
	root.add_child(center)

	# 1. MAIN MENU PANEL
	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(420, 0)
	GameTheme.style_panel(_main_panel)
	center.add_child(_main_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 14)
	_main_panel.add_child(main_vbox)

	var title := Label.new()
	title.text = "PROTECT THE SHIPPING ORDER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(title, 20, GameTheme.COLOR_TEXT)
	main_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Blast boarders with your trunk. Dash through danger.\nLevel up permanently across voyages, trials & endless waves."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(sub, 14, GameTheme.COLOR_TEXT_MUTED)
	main_vbox.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "Play"
	play_btn.custom_minimum_size = Vector2(0, 48)
	GameTheme.style_button(play_btn, true, 20)
	play_btn.pressed.connect(func(): _show_page(Page.BATTLES))
	main_vbox.add_child(play_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(0, 44)
	GameTheme.style_button(settings_btn, false, 18)
	settings_btn.pressed.connect(func(): _show_page(Page.SETTINGS))
	main_vbox.add_child(settings_btn)

	if not OS.has_feature("web"):
		var quit_btn := Button.new()
		quit_btn.text = "Quit"
		quit_btn.custom_minimum_size = Vector2(0, 42)
		GameTheme.style_button(quit_btn, false, 17)
		quit_btn.pressed.connect(func(): get_tree().quit())
		main_vbox.add_child(quit_btn)

	# 2. HUB CONTAINER (Top 3-item Nav Bar + Battles / Shopping / Loadout)
	_hub_box = VBoxContainer.new()
	_hub_box.add_theme_constant_override("separation", 10)
	center.add_child(_hub_box)

	var nav_panel := PanelContainer.new()
	GameTheme.style_panel(nav_panel, true)
	_hub_box.add_child(nav_panel)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 12)
	nav_panel.add_child(nav_row)

	for pair in [[Page.BATTLES, "Battles"], [Page.SHOP, "Shopping"], [Page.LOADOUT, "Loadout"]]:
		var p: Page = pair[0]
		var btn := Button.new()
		btn.text = pair[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(180, 42)
		btn.pressed.connect(func(): _show_page(p))
		nav_row.add_child(btn)
		_nav_btns[p] = btn

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.custom_minimum_size = Vector2(130, 42)
	GameTheme.style_button(menu_btn, false, 15)
	menu_btn.pressed.connect(func(): _show_page(Page.MAIN))
	nav_row.add_child(menu_btn)

	# 2a. BATTLES PANEL (Endless Practice | Shipping Valuables | Search for Power)
	_battles_panel = PanelContainer.new()
	_battles_panel.custom_minimum_size = Vector2(980, 500)
	GameTheme.style_panel(_battles_panel)
	_hub_box.add_child(_battles_panel)

	var bat_vbox := VBoxContainer.new()
	bat_vbox.add_theme_constant_override("separation", 12)
	_battles_panel.add_child(bat_vbox)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	bat_vbox.add_child(mode_row)

	for pair in [
		[BattleMode.VALUABLES, "Shipping Valuables (10)"],
		[BattleMode.ENDLESS, "Endless Practice"],
		[BattleMode.POWER, "Search for Power"],
	]:
		var m: BattleMode = pair[0]
		var mbtn := Button.new()
		mbtn.text = pair[1]
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.custom_minimum_size = Vector2(0, 38)
		mbtn.pressed.connect(func(): _show_battle_mode(m))
		mode_row.add_child(mbtn)
		_battle_tab_btns[m] = mbtn

	# Valuables (10 levels)
	_valuables_box = VBoxContainer.new()
	_valuables_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bat_vbox.add_child(_valuables_box)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	_valuables_box.add_child(grid)

	_objective_buttons.clear()
	for i in range(Objectives.LIST.size()):
		var obj := Objectives.LIST[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(440, 66)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%d. %s\n%d Waves  |  Reward: %d Coins  |  +%d XP" % [
			i + 1, obj["name"], obj["waves"], obj["reward_coins"], obj["reward_xp"]
		]
		GameTheme.style_button(btn, false, 14)
		var idx := i
		btn.pressed.connect(func(): Game.start_objective(idx))
		grid.add_child(btn)
		_objective_buttons.append(btn)

	# Endless Practice
	var endless_panel := PanelContainer.new()
	endless_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	GameTheme.style_panel(endless_panel, true)
	_endless_box = endless_panel
	bat_vbox.add_child(endless_panel)

	var end_vbox := VBoxContainer.new()
	end_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vbox.add_theme_constant_override("separation", 16)
	endless_panel.add_child(end_vbox)

	var end_title := Label.new()
	end_title.text = "ENDLESS PRACTICE"
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(end_title, 26, GameTheme.COLOR_GOLD)
	end_vbox.add_child(end_title)

	var end_desc := Label.new()
	end_desc.text = "Survive wave after wave of escalating animal boarders.\nGreat for practicing water knockback, dash timing, and farming coins & XP!"
	end_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(end_desc, 16, GameTheme.COLOR_TEXT_MUTED)
	end_vbox.add_child(end_desc)

	_endless_best_lbl = Label.new()
	_endless_best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(_endless_best_lbl, 20, GameTheme.COLOR_WATER)
	end_vbox.add_child(_endless_best_lbl)

	var end_start := Button.new()
	end_start.text = "Start Endless Practice"
	end_start.custom_minimum_size = Vector2(260, 50)
	end_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	GameTheme.style_button(end_start, true, 18)
	end_start.pressed.connect(func(): Game.start_endless())
	end_vbox.add_child(end_start)

	# Search for Power (XP Trials)
	var power_vbox := VBoxContainer.new()
	power_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	power_vbox.add_theme_constant_override("separation", 12)
	_power_box = power_vbox
	bat_vbox.add_child(power_vbox)

	var p_hdr := Label.new()
	p_hdr.text = "SEARCH FOR POWER — High-XP Trials to Level Up Your Elephant"
	p_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(p_hdr, 17, GameTheme.COLOR_WATER)
	power_vbox.add_child(p_hdr)

	for i in range(Objectives.POWER_TRIALS.size()):
		var trial := Objectives.POWER_TRIALS[i]
		var t_panel := PanelContainer.new()
		GameTheme.style_panel(t_panel, true)
		power_vbox.add_child(t_panel)

		var t_row := HBoxContainer.new()
		t_row.add_theme_constant_override("separation", 14)
		t_panel.add_child(t_row)

		var t_info := VBoxContainer.new()
		t_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_row.add_child(t_info)

		var t_name := Label.new()
		t_name.text = "%s  (%.1fx XP)" % [String(trial["name"]), float(trial["xp_mult"])]
		GameTheme.style_label(t_name, 18, GameTheme.COLOR_GOLD)
		t_info.add_child(t_name)

		var t_desc := Label.new()
		t_desc.text = "%s\n%d Waves  |  Completion: +%d XP, +%d Coins" % [
			String(trial["desc"]), int(trial["waves"]), int(trial["reward_xp"]), int(trial["reward_coins"])
		]
		GameTheme.style_label(t_desc, 13, GameTheme.COLOR_TEXT_MUTED)
		t_info.add_child(t_desc)

		var t_btn := Button.new()
		t_btn.text = "Enter Trial"
		t_btn.custom_minimum_size = Vector2(150, 44)
		GameTheme.style_button(t_btn, true, 16)
		var tidx := i
		t_btn.pressed.connect(func(): Game.start_power_search(tidx))
		t_row.add_child(t_btn)

	# 2b. SHOPPING & LOADOUT PANEL (switched between Mode.SHOP and Mode.LOADOUT)
	_shop_panel = ShopPanel.new()
	_hub_box.add_child(_shop_panel)

	# 3. SETTINGS PANEL
	_settings_panel = SettingsPanel.new()
	_settings_panel.closed.connect(func(): _show_page(Page.MAIN))
	center.add_child(_settings_panel)

	_show_battle_mode(BattleMode.VALUABLES)


func _show_page(p: Page) -> void:
	_page = p
	var in_hub := (p == Page.BATTLES or p == Page.SHOP or p == Page.LOADOUT)
	_main_panel.visible = (p == Page.MAIN)
	_hub_box.visible = in_hub
	_settings_panel.visible = (p == Page.SETTINGS)

	if in_hub:
		for nav_p in _nav_btns.keys():
			GameTheme.style_button(_nav_btns[nav_p], nav_p == p, 17)
		_battles_panel.visible = (p == Page.BATTLES)
		_shop_panel.visible = (p == Page.SHOP or p == Page.LOADOUT)
		if p == Page.SHOP:
			_shop_panel.set_mode(ShopPanel.Mode.SHOP)
		elif p == Page.LOADOUT:
			_shop_panel.set_mode(ShopPanel.Mode.LOADOUT)
		elif p == Page.BATTLES:
			_refresh_objectives()

	if p == Page.SETTINGS:
		_settings_panel.refresh_from_game()


func _show_battle_mode(m: BattleMode) -> void:
	_battle_mode = m
	for bm in _battle_tab_btns.keys():
		GameTheme.style_button(_battle_tab_btns[bm], bm == m, 15)
	_valuables_box.visible = (m == BattleMode.VALUABLES)
	_endless_box.visible = (m == BattleMode.ENDLESS)
	_power_box.visible = (m == BattleMode.POWER)
	_endless_best_lbl.text = "Best Endless Wave: %d" % Game.best_endless_wave


func _refresh_header() -> void:
	var need := Game.xp_for_next_level()
	_level_label.text = "Elephant Lv.%d" % Game.elephant_level
	_xp_bar.max_value = need
	_xp_bar.value = Game.elephant_xp
	_xp_text.text = "XP %d / %d" % [Game.elephant_xp, need]
	_coins_label.text = "Coins: %d" % Game.currency
	_endless_best_lbl.text = "Best Endless Wave: %d" % Game.best_endless_wave
	_refresh_objectives()


func _refresh_objectives() -> void:
	for i in range(_objective_buttons.size()):
		var unlocked := i <= Game.unlocked_objective
		_objective_buttons[i].disabled = not unlocked

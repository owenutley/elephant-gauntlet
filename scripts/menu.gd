extends Node2D
## Title menu with consistent GameTheme styling, Settings page, 10 Shipping Objectives selector,
## and persistent Elephant Level / XP / Currency header.

const Objectives := preload("res://scripts/objectives.gd")

enum Page { MAIN, OBJECTIVES, SHOP, SETTINGS }

var _page: Page = Page.MAIN
var _scroll_offset: float = 0.0

var _main_panel: PanelContainer
var _objectives_panel: PanelContainer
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
		_show_page(Page.OBJECTIVES if _page == Page.SHOP else Page.MAIN)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), GameTheme.COLOR_OCEAN_DARK)

	# Scrolling ocean wave streaks
	for row in range(0, int(vp.y), 48):
		var y := float(row)
		for col in range(-120, int(vp.x) + 120, 120):
			var x := float(col) - _scroll_offset + (row % 96) * 0.4
			draw_line(Vector2(x, y), Vector2(x + 42.0, y), Color(0.14, 0.32, 0.48, 0.45), 2.0)

	# Stylized ship silhouette sailing in the lower background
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
	header_panel.offset_top = 16
	header_panel.offset_bottom = 78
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
	center.offset_top = 86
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
	sub.text = "Blast boarders with your trunk. Dash through danger.\nLevel up permanently across 10 voyages."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(sub, 14, GameTheme.COLOR_TEXT_MUTED)
	main_vbox.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "Play Voyages"
	play_btn.custom_minimum_size = Vector2(0, 48)
	GameTheme.style_button(play_btn, true, 20)
	play_btn.pressed.connect(func(): _show_page(Page.OBJECTIVES))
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

	# 2. OBJECTIVES SELECT PANEL (10 Shipping Objectives)
	_objectives_panel = PanelContainer.new()
	_objectives_panel.custom_minimum_size = Vector2(820, 0)
	GameTheme.style_panel(_objectives_panel)
	center.add_child(_objectives_panel)

	var obj_vbox := VBoxContainer.new()
	obj_vbox.add_theme_constant_override("separation", 12)
	_objectives_panel.add_child(obj_vbox)

	var obj_title := Label.new()
	obj_title.text = "SHIPPING OBJECTIVES"
	obj_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(obj_title, 24, GameTheme.COLOR_GOLD)
	obj_vbox.add_child(obj_title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	obj_vbox.add_child(grid)

	_objective_buttons.clear()
	for i in range(Objectives.LIST.size()):
		var obj := Objectives.LIST[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(380, 68)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%d. %s\n%d Waves  |  Reward: %d Coins  |  +%d XP" % [
			i + 1, obj["name"], obj["waves"], obj["reward_coins"], obj["reward_xp"]
		]
		GameTheme.style_button(btn, false, 14)
		var idx := i
		btn.pressed.connect(func(): Game.start_objective(idx))
		grid.add_child(btn)
		_objective_buttons.append(btn)

	var obj_actions := HBoxContainer.new()
	obj_actions.add_theme_constant_override("separation", 14)
	obj_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	obj_vbox.add_child(obj_actions)

	var obj_back := Button.new()
	obj_back.text = "Back"
	obj_back.custom_minimum_size = Vector2(180, 42)
	GameTheme.style_button(obj_back, false, 16)
	obj_back.pressed.connect(func(): _show_page(Page.MAIN))
	obj_actions.add_child(obj_back)

	var shop_btn := Button.new()
	shop_btn.text = "Shop & Loadout"
	shop_btn.custom_minimum_size = Vector2(200, 42)
	GameTheme.style_button(shop_btn, true, 16)
	shop_btn.pressed.connect(func(): _show_page(Page.SHOP))
	obj_actions.add_child(shop_btn)

	# 3. SHOP & LOADOUT PANEL
	_shop_panel = ShopPanel.new()
	_shop_panel.closed.connect(func(): _show_page(Page.OBJECTIVES))
	center.add_child(_shop_panel)

	# 4. SETTINGS PANEL
	_settings_panel = SettingsPanel.new()
	_settings_panel.closed.connect(func(): _show_page(Page.MAIN))
	center.add_child(_settings_panel)


func _show_page(p: Page) -> void:
	_page = p
	_main_panel.visible = (p == Page.MAIN)
	_objectives_panel.visible = (p == Page.OBJECTIVES)
	_shop_panel.visible = (p == Page.SHOP)
	_settings_panel.visible = (p == Page.SETTINGS)
	if p == Page.SETTINGS:
		_settings_panel.refresh_from_game()
	elif p == Page.OBJECTIVES:
		_refresh_objectives()
	elif p == Page.SHOP:
		_shop_panel.refresh()


func _refresh_header() -> void:
	var need := Game.xp_for_next_level()
	_level_label.text = "Elephant Lv.%d" % Game.elephant_level
	_xp_bar.max_value = need
	_xp_bar.value = Game.elephant_xp
	_xp_text.text = "XP %d / %d" % [Game.elephant_xp, need]
	_coins_label.text = "Coins: %d" % Game.currency
	_refresh_objectives()


func _refresh_objectives() -> void:
	for i in range(_objective_buttons.size()):
		var unlocked := i <= Game.unlocked_objective
		_objective_buttons[i].disabled = not unlocked

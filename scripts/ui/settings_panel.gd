class_name SettingsPanel
extends PanelContainer
## Reusable Settings page styled with GameTheme, used in both Main Menu and Pause Menu.

signal closed

var _master_slider: HSlider
var _master_val: Label
var _sfx_slider: HSlider
var _sfx_val: Label
var _fullscreen_check: CheckButton
var _touch_btn: Button
var _touch_mode: int = -1
var _reset_btn: Button
var _confirm_reset: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(540, 0)
	GameTheme.style_panel(self)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(title, 26, GameTheme.COLOR_GOLD)
	root.add_child(title)

	# Master Volume
	var m_row := _make_slider_row("Master Volume", Game.master_volume)
	_master_slider = m_row["slider"]
	_master_val = m_row["val"]
	_master_slider.value_changed.connect(_on_master_changed)
	root.add_child(m_row["box"])

	# SFX Volume
	var s_row := _make_slider_row("SFX Volume", Game.sfx_volume)
	_sfx_slider = s_row["slider"]
	_sfx_val = s_row["val"]
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	root.add_child(s_row["box"])

	# Fullscreen
	var fs_row := HBoxContainer.new()
	var fs_lbl := Label.new()
	fs_lbl.text = "Fullscreen"
	fs_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameTheme.style_label(fs_lbl, 16)
	fs_row.add_child(fs_lbl)
	_fullscreen_check = CheckButton.new()
	_fullscreen_check.button_pressed = Game.fullscreen
	_fullscreen_check.disabled = OS.has_feature("web")
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	fs_row.add_child(_fullscreen_check)
	root.add_child(fs_row)

	# Touch controls override
	var t_row := HBoxContainer.new()
	var t_lbl := Label.new()
	t_lbl.text = "Touch Controls"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameTheme.style_label(t_lbl, 16)
	t_row.add_child(t_lbl)
	_touch_mode = Game.touch_override
	_touch_btn = Button.new()
	_touch_btn.custom_minimum_size = Vector2(140, 36)
	GameTheme.style_button(_touch_btn, false, 15)
	_touch_btn.pressed.connect(_on_touch_cycle)
	t_row.add_child(_touch_btn)
	root.add_child(t_row)

	# Controls reference
	var controls_panel := PanelContainer.new()
	GameTheme.style_panel(controls_panel, true)
	var c_lbl := Label.new()
	c_lbl.text = "Controls: WASD / Arrows to Move  |  Mouse to Aim\nLeft Click / J: Water Attack  |  Right Click / Space / Shift: Invulnerable Dash  |  Esc: Pause"
	c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(c_lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	controls_panel.add_child(c_lbl)
	root.add_child(controls_panel)

	# Bottom buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(btn_row)

	_reset_btn = Button.new()
	_reset_btn.text = "Reset Save"
	_reset_btn.custom_minimum_size = Vector2(150, 42)
	GameTheme.style_button(_reset_btn, false, 16)
	_reset_btn.pressed.connect(_on_reset_pressed)
	btn_row.add_child(_reset_btn)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(150, 42)
	GameTheme.style_button(back_btn, true, 16)
	back_btn.pressed.connect(func(): closed.emit())
	btn_row.add_child(back_btn)

	refresh_from_game()


func refresh_from_game() -> void:
	_master_slider.set_value_no_signal(Game.master_volume)
	_master_val.text = "%d%%" % roundi(Game.master_volume * 100.0)
	_sfx_slider.set_value_no_signal(Game.sfx_volume)
	_sfx_val.text = "%d%%" % roundi(Game.sfx_volume * 100.0)
	_fullscreen_check.set_pressed_no_signal(Game.fullscreen)
	_touch_mode = Game.touch_override
	_update_touch_label()
	_confirm_reset = false
	_reset_btn.text = "Reset Save"


func _make_slider_row(label_text: String, initial: float) -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(150, 0)
	GameTheme.style_label(lbl, 16)
	box.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(slider)

	var val := Label.new()
	val.text = "%d%%" % roundi(initial * 100.0)
	val.custom_minimum_size = Vector2(48, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GameTheme.style_label(val, 15, GameTheme.COLOR_TEXT_MUTED)
	box.add_child(val)
	return {"box": box, "slider": slider, "val": val}


func _on_master_changed(val: float) -> void:
	_master_val.text = "%d%%" % roundi(val * 100.0)
	Game.update_settings(val, _sfx_slider.value, _fullscreen_check.button_pressed, _touch_mode)


func _on_sfx_changed(val: float) -> void:
	_sfx_val.text = "%d%%" % roundi(val * 100.0)
	Game.update_settings(_master_slider.value, val, _fullscreen_check.button_pressed, _touch_mode)


func _on_fullscreen_toggled(pressed: bool) -> void:
	Game.update_settings(_master_slider.value, _sfx_slider.value, pressed, _touch_mode)


func _on_touch_cycle() -> void:
	if _touch_mode == -1:
		_touch_mode = 1
	elif _touch_mode == 1:
		_touch_mode = 0
	else:
		_touch_mode = -1
	_update_touch_label()
	Game.update_settings(_master_slider.value, _sfx_slider.value, _fullscreen_check.button_pressed, _touch_mode)


func _update_touch_label() -> void:
	match _touch_mode:
		1:
			_touch_btn.text = "Always On"
		0:
			_touch_btn.text = "Always Off"
		_:
			_touch_btn.text = "Auto"


func _on_reset_pressed() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_reset_btn.text = "Confirm Reset?"
		return
	Game.reset_save_data()
	_confirm_reset = false
	_reset_btn.text = "Save Reset!"

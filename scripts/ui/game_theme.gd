class_name GameTheme
extends RefCounted
## Centralized nautical UI theme and style helpers for Elephant Gauntlet.
## Keeps the Main Menu, Settings, Objective Select, HUD, Pause, and Results visually consistent.

const COLOR_OCEAN_DARK := Color(0.04, 0.11, 0.19, 1.0)
const COLOR_PANEL_BG := Color(0.07, 0.15, 0.25, 0.94)
const COLOR_PANEL_ALT := Color(0.10, 0.20, 0.32, 0.96)
const COLOR_BORDER := Color(0.84, 0.67, 0.32, 0.9)
const COLOR_BORDER_MUTED := Color(0.32, 0.48, 0.64, 0.75)

const COLOR_TEXT := Color(0.94, 0.96, 0.98, 1.0)
const COLOR_TEXT_MUTED := Color(0.68, 0.78, 0.88, 1.0)
const COLOR_GOLD := Color(0.95, 0.78, 0.32, 1.0)
const COLOR_WATER := Color(0.28, 0.82, 1.0, 1.0)
const COLOR_HP := Color(0.25, 0.82, 0.45, 1.0)
const COLOR_ORDER := Color(0.94, 0.62, 0.22, 1.0)
const COLOR_DANGER := Color(0.92, 0.30, 0.30, 1.0)

const COLOR_BTN_NORMAL := Color(0.12, 0.25, 0.38, 1.0)
const COLOR_BTN_HOVER := Color(0.18, 0.34, 0.50, 1.0)
const COLOR_BTN_PRESSED := Color(0.09, 0.19, 0.30, 1.0)
const COLOR_BTN_DISABLED := Color(0.09, 0.14, 0.21, 0.7)

const COLOR_PRIMARY_NORMAL := Color(0.76, 0.54, 0.18, 1.0)
const COLOR_PRIMARY_HOVER := Color(0.88, 0.64, 0.24, 1.0)
const COLOR_PRIMARY_PRESSED := Color(0.60, 0.42, 0.13, 1.0)


static func make_panel_style(bg: Color = COLOR_PANEL_BG, border: Color = COLOR_BORDER, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func make_button_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func style_panel(panel: PanelContainer, alt: bool = false) -> void:
	var bg := COLOR_PANEL_ALT if alt else COLOR_PANEL_BG
	var border := COLOR_BORDER_MUTED if alt else COLOR_BORDER
	panel.add_theme_stylebox_override("panel", make_panel_style(bg, border))


static func style_button(btn: Button, primary: bool = false, font_size: int = 18) -> void:
	var n := COLOR_PRIMARY_NORMAL if primary else COLOR_BTN_NORMAL
	var h := COLOR_PRIMARY_HOVER if primary else COLOR_BTN_HOVER
	var p := COLOR_PRIMARY_PRESSED if primary else COLOR_BTN_PRESSED
	var b := COLOR_GOLD if primary else COLOR_BORDER_MUTED
	btn.add_theme_stylebox_override("normal", make_button_style(n, b))
	btn.add_theme_stylebox_override("hover", make_button_style(h, COLOR_GOLD))
	btn.add_theme_stylebox_override("pressed", make_button_style(p, COLOR_GOLD))
	btn.add_theme_stylebox_override("focus", make_button_style(h, COLOR_GOLD))
	btn.add_theme_stylebox_override("disabled", make_button_style(COLOR_BTN_DISABLED, COLOR_BORDER_MUTED))
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.56, 0.62, 0.7))
	btn.add_theme_font_size_override("font_size", font_size)


static func style_label(lbl: Label, font_size: int = 16, color: Color = COLOR_TEXT) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)


static func style_progress_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.08, 0.14, 0.9)
	bg.border_color = COLOR_BORDER_MUTED
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)

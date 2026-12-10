class_name VirtualJoystick
extends Control
## Multi-touch virtual analog joystick for mobile/touch play.

@export var radius: float = 54.0
@export var knob_radius: float = 22.0
@export var deadzone: float = 0.15
@export var accent_color: Color = Color(0.28, 0.82, 1.0)
@export var zone_width: float = 0.45
@export var zone_on_right: bool = false

var ignore_controls: Array = []

signal released(last_axis: Vector2)

var axis: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _last_msec: int = 0
const SAME_FINGER := 130.0


func _ready() -> void:
	custom_minimum_size = Vector2(radius * 2.0 + 16.0, radius * 2.0 + 16.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var free := _touch_index == -1 or Time.get_ticks_msec() - _last_msec > 600
			if free and _in_zone(touch.position):
				_touch_index = touch.index
				global_position = touch.position - size * 0.5
				_follow(touch.position)
				_update_stick(touch.position)
		elif _touch_index != -1 and touch.position.distance_to(_last) < SAME_FINGER:
			var last_axis := axis
			_reset_stick()
			released.emit(last_axis)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _touch_index != -1 and drag.position.distance_to(_last) < SAME_FINGER:
			_touch_index = drag.index
			_follow(drag.position)
			_update_stick(drag.position)


func _in_zone(p: Vector2) -> bool:
	for c in ignore_controls:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return false
	var w := get_viewport_rect().size.x
	if zone_on_right:
		return p.x > w * (1.0 - zone_width)
	return p.x < w * zone_width


func _follow(p: Vector2) -> void:
	_last = p
	_last_msec = Time.get_ticks_msec()


func _update_stick(global_pos: Vector2) -> void:
	var center := get_global_rect().get_center()
	var delta := global_pos - center
	if delta.length() > radius:
		delta = delta.normalized() * radius
	_knob_offset = delta

	var normalized := delta / maxf(radius, 1.0)
	axis = Vector2.ZERO if normalized.length() < deadzone else normalized
	queue_redraw()


func _reset_stick() -> void:
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	axis = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if _touch_index == -1:
		return
	var center := size * 0.5
	draw_circle(center, radius, Color(0.06, 0.12, 0.20, 0.45))
	draw_arc(center, radius, 0.0, TAU, 32, Color(accent_color.r, accent_color.g, accent_color.b, 0.65), 2.5)
	draw_circle(center + _knob_offset, knob_radius, Color(accent_color.r, accent_color.g, accent_color.b, 0.85))
	draw_arc(center + _knob_offset, knob_radius, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.7), 2.0)

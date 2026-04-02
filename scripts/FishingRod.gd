extends Node2D

## Manages the fishing rod, line, and hook visuals and casting logic.
## All rendering is done in _draw() — no sprites required.

@onready var fishing_line: Line2D = $Line

var hook_x: float        = -5.0   # Horizontal offset of hook from rod tip (local)
var current_hook_y: float = 0.0   # Current hook Y in local space
var target_hook_y: float  = 0.0   # Depth target after cast (local)
var is_cast: bool          = false
var is_in_water: bool      = false # True after cast animation completes
var bob_time: float        = 0.0

signal hook_cast()
signal hook_retrieved()

# ── Public API ────────────────────────────────────────────────────────────────

func cast_line(water_surface_y_global: float, depth: float) -> void:
	is_cast      = true
	is_in_water  = false
	bob_time     = 0.0
	var local_wy := to_local(Vector2(0.0, water_surface_y_global)).y
	target_hook_y = local_wy + depth

	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_set_hook_y, 0.0, target_hook_y, 0.78)
	tween.tween_callback(_on_cast_complete)

func reel_in() -> void:
	is_in_water = false
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_method(_set_hook_y, current_hook_y, 0.0, 0.5)
	tween.tween_callback(_on_reel_complete)

func get_hook_global_position() -> Vector2:
	return to_global(Vector2(hook_x, current_hook_y))

# ── Internals ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	_update_line()

func _process(delta: float) -> void:
	if is_cast and is_in_water:
		bob_time      += delta
		current_hook_y = target_hook_y + sin(bob_time * 2.8) * 3.5
		_update_line()
		queue_redraw()

func _on_cast_complete() -> void:
	is_in_water = true
	hook_cast.emit()

func _on_reel_complete() -> void:
	is_cast        = false
	current_hook_y = 0.0
	_update_line()
	queue_redraw()
	hook_retrieved.emit()

func _set_hook_y(y: float) -> void:
	current_hook_y = y
	_update_line()
	queue_redraw()

func _update_line() -> void:
	if not fishing_line:
		return
	fishing_line.clear_points()
	var tip      := Vector2.ZERO
	var hook_pos := Vector2(hook_x, current_hook_y)
	var ctrl     := (tip + hook_pos) * 0.5 + Vector2(-22.0, 0.0)
	# Quadratic Bézier approximation with 9 points
	for i in 9:
		var t := float(i) / 8.0
		var p := tip.lerp(ctrl, t).lerp(ctrl.lerp(hook_pos, t), t)
		fishing_line.add_point(p)

# ── Drawing ───────────────────────────────────────────────────────────────────

func _draw() -> void:
	# Rod (handle → mid → tip), tapered
	draw_line(Vector2(-20.0, 62.0), Vector2(-11.0, 38.0), Color(0.30, 0.18, 0.07), 12.0)
	draw_line(Vector2(-11.0, 38.0), Vector2(-5.0,  20.0), Color(0.46, 0.30, 0.11),  8.0)
	draw_line(Vector2(-5.0,  20.0), Vector2( 0.0,   0.0), Color(0.62, 0.44, 0.18),  5.0)

	# Rod guides
	draw_circle(Vector2(-13.0, 33.0), 2.8, Color(0.78, 0.78, 0.78))
	draw_circle(Vector2(-6.5,  17.0), 2.2, Color(0.78, 0.78, 0.78))
	draw_circle(Vector2(-2.0,   7.0), 1.6, Color(0.78, 0.78, 0.78))

	# Hook and bait
	if current_hook_y > 1.0:
		var hp := Vector2(hook_x, current_hook_y)
		draw_arc(hp + Vector2(0.0, 7.0), 8.0, deg_to_rad(-30.0), deg_to_rad(210.0),
				 12, Color(0.78, 0.78, 0.86), 2.5)
		draw_circle(hp, 3.0, Color(0.85, 0.85, 0.9))
		draw_circle(hp + Vector2(6.0, 11.0), 4.5, Color(0.80, 0.28, 0.10))  # bait

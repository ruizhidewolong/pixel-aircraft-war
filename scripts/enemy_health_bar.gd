class_name EnemyHealthBar
extends Node2D
## Pixel style health bar shown above tank enemies.

var ratio: float = 1.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
var bar_width: float = 54.0


func _ready() -> void:
	z_index = 5


func _draw() -> void:
	var left := -bar_width * 0.5
	draw_rect(Rect2(left - 2.0, -8.0, bar_width + 4.0, 12.0), Color(0.02, 0.04, 0.09, 0.9))
	draw_rect(Rect2(left, -6.0, bar_width, 8.0), Color(0.13, 0.21, 0.3, 0.95))
	var fill_color := Color("#ffd166").lerp(Color("#ff6b4a"), 1.0 - ratio)
	draw_rect(Rect2(left, -6.0, bar_width * ratio, 8.0), fill_color)
	draw_rect(Rect2(left, -6.0, bar_width, 2.0), Color(1, 1, 1, 0.22))
	# segment ticks
	for i in range(1, 4):
		var x := left + bar_width * float(i) / 4.0
		draw_rect(Rect2(x, -6.0, 1.0, 8.0), Color(0.02, 0.04, 0.09, 0.55))

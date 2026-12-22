class_name TitleShowcase
extends Control
## Animated hero aircraft vignette on the title screen.

const TEX_HERO := preload("res://assets/art/player/ship_0002.png")
const TEX_ENEMY_LEFT := preload("res://assets/art/enemy/ship_0001.png")
const TEX_ENEMY_RIGHT := preload("res://assets/art/enemy/ship_0009.png")
const TEX_GLOW := preload("res://assets/fx/glow.png")
const TEX_SHADOW := preload("res://assets/fx/shadow.png")

var _time: float = 0.0
var _hero: Sprite2D
var _enemy_left: Sprite2D
var _enemy_right: Sprite2D
var _hero_glow: Sprite2D
var _hero_shadow: Sprite2D
var _enemy_glow_left: Sprite2D
var _enemy_glow_right: Sprite2D
var _stars: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size = Vector2(520.0, 236.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in 12:
		_stars.append({
			"pos": Vector2(rng.randf_range(-260.0, 260.0), rng.randf_range(-104.0, 112.0)),
			"phase": rng.randf() * TAU,
			"size": rng.randf_range(2.0, 4.0),
			"color": Color("#9de9ff") if i % 3 != 0 else Color("#ffe799"),
		})

	_hero_glow = _make_glow(Color(0.35, 0.78, 1.0, 0.36), 1.95)
	_hero_glow.position = Vector2(0.0, 108.0)
	add_child(_hero_glow)

	_enemy_glow_left = _make_glow(Color(1.0, 0.5, 0.2, 0.25), 1.25)
	add_child(_enemy_glow_left)
	_enemy_glow_right = _make_glow(Color(1.0, 0.5, 0.2, 0.2), 1.0)
	add_child(_enemy_glow_right)

	_hero_shadow = Sprite2D.new()
	_hero_shadow.texture = TEX_SHADOW
	_hero_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero_shadow.scale = Vector2(2.0, 1.0)
	_hero_shadow.modulate = Color(0.0, 0.02, 0.08, 0.55)
	add_child(_hero_shadow)

	_enemy_left = Sprite2D.new()
	_enemy_left.texture = TEX_ENEMY_LEFT
	_enemy_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_enemy_left.scale = Vector2(2.7, 2.7)
	_enemy_left.rotation = PI
	_enemy_left.modulate = Color(1.0, 0.97, 0.93, 0.95)
	add_child(_enemy_left)

	_enemy_right = Sprite2D.new()
	_enemy_right.texture = TEX_ENEMY_RIGHT
	_enemy_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_enemy_right.scale = Vector2(2.2, 2.2)
	_enemy_right.rotation = PI
	_enemy_right.modulate = Color(1.0, 0.97, 0.93, 0.93)
	add_child(_enemy_right)

	_hero = Sprite2D.new()
	_hero.texture = TEX_HERO
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero.scale = Vector2(4.0, 4.0)
	add_child(_hero)

	set_process(true)


func _make_glow(color: Color, scale_value: float) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.texture = TEX_GLOW
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.modulate = color
	glow.scale = Vector2.ONE * scale_value
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return glow


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_update_actors()
	queue_redraw()


func _update_actors() -> void:
	var center_x := size.x * 0.5
	var hero_pos := Vector2(center_x, 116.0 + sin(_time * 2.1) * 8.0)
	_hero.position = hero_pos
	_hero.rotation = sin(_time * 1.7) * 0.04
	_hero_shadow.position = Vector2(hero_pos.x + 8.0, hero_pos.y + 82.0)
	_hero_shadow.scale = Vector2(2.0 - 0.12 * sin(_time * 2.1), 1.0)
	_hero_glow.position = hero_pos + Vector2(0.0, 8.0)

	var left_pos := Vector2(center_x - 164.0 + sin(_time * 1.25) * 14.0, 80.0 + cos(_time * 1.7) * 9.0)
	_enemy_left.position = left_pos
	_enemy_left.rotation = PI + sin(_time * 2.0) * 0.09
	_enemy_glow_left.position = left_pos

	var right_pos := Vector2(center_x + 164.0 + sin(_time * 1.05 + 1.4) * 12.0, 166.0 + sin(_time * 1.55 + 0.6) * 8.0)
	_enemy_right.position = right_pos
	_enemy_right.rotation = PI + sin(_time * 2.2 + 0.8) * 0.1
	_enemy_glow_right.position = right_pos


func _draw() -> void:
	if size.x <= 0.0:
		return
	var center_x := size.x * 0.5
	# Twinkling pixels.
	for star in _stars:
		var alpha: float = 0.25 + 0.55 * (0.5 + 0.5 * sin(_time * 1.8 + float(star["phase"])))
		var color: Color = star["color"]
		color.a = alpha
		var p: Vector2 = Vector2(center_x, 0.0) + star["pos"]
		var s: float = star["size"]
		draw_rect(Rect2(p.x - s * 0.5, p.y - s * 0.5, s, s), color)
		if s > 3.0:
			draw_rect(Rect2(p.x - s * 0.15, p.y - s * 1.5, s * 0.3, s * 3.0), color)
			draw_rect(Rect2(p.x - s * 1.5, p.y - s * 0.15, s * 3.0, s * 0.3), color)

	# Twin engine flames under the big hero sprite.
	var hero_y := 116.0 + sin(_time * 2.1) * 8.0
	var flicker := 0.75 + 0.25 * sin(_time * 34.0)
	for i in 2:
		var bx := center_x - 39.0 if i == 0 else center_x + 39.0
		var top_y := hero_y + 38.0
		var length := (21.0 + 13.0 * flicker) * (0.85 + 0.15 * sin(_time * 46.0 + float(i) * 1.9))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 11.0, top_y),
			Vector2(bx + 11.0, top_y),
			Vector2(bx + 5.0, top_y + length * 0.55),
			Vector2(bx - 2.0, top_y + length),
		]), Color(1.0, 0.52, 0.17, 0.92))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 4.5, top_y),
			Vector2(bx + 4.5, top_y),
			Vector2(bx + 1.6, top_y + length * 0.45),
			Vector2(bx - 0.8, top_y + length * 0.7),
		]), Color(1.0, 0.9, 0.52, 0.95))

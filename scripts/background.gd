extends Node2D
## Seamless vertical scrolling island map.

const BG_TEXTURE := preload("res://assets/background/map_bg.png")
const COPY_COUNT := 4

var target_speed: float = 46.0
var current_speed: float = 46.0
var _scroll_y: float = 0.0
var _texture_size: Vector2 = Vector2.ZERO
var _sprites: Array[Sprite2D] = []


func _ready() -> void:
	z_index = -30
	_texture_size = BG_TEXTURE.get_size()
	for i in COPY_COUNT:
		var sprite := Sprite2D.new()
		sprite.texture = BG_TEXTURE
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		_sprites.append(sprite)


func set_target_speed(value: float) -> void:
	target_speed = value


func _process(delta: float) -> void:
	if _sprites.is_empty():
		return
	current_speed = lerpf(current_speed, target_speed, 1.0 - exp(-1.6 * delta))
	_scroll_y = fposmod(_scroll_y + current_speed * delta, _texture_size.y)
	var view_size := get_viewport_rect().size
	var x := (view_size.x - _texture_size.x) * 0.5
	for i in _sprites.size():
		_sprites[i].position = Vector2(x, _scroll_y - _texture_size.y + float(i) * _texture_size.y)

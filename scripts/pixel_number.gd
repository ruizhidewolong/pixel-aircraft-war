class_name PixelNumber
extends Control
## Draws a number with the supplied fontclip digit glyphs.

const DIGIT_PATH := "res://assets/ui/digits/%s.png"

var digit_scale: int = 3
var spacing: int = 0
var min_digits: int = 1
var tint: Color = Color.WHITE
var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

var _value: int = 0
var _cache: Dictionary = {}
var _display: String = "0"


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_display = "0"


func configure(p_scale: int, initial_value: int, p_tint: Color = Color.WHITE, p_spacing: int = 0, p_min_digits: int = 1) -> void:
	digit_scale = p_scale
	tint = p_tint
	spacing = p_spacing
	min_digits = p_min_digits
	_value = -1
	set_value(initial_value)
	_refit()


func _ready() -> void:
	_refit()


func set_value(new_value: int) -> void:
	new_value = max(0, new_value)
	if new_value == _value:
		return
	_value = new_value
	var raw := str(new_value)
	if raw.length() < min_digits:
		raw = raw.pad_zeros(min_digits)
	_display = raw
	update_minimum_size()
	_refit()
	queue_redraw()


func get_value() -> int:
	return _value


func _refit() -> void:
	if not is_inside_tree():
		return
	if get_parent() is Container:
		update_minimum_size()
	else:
		size = get_combined_minimum_size()


func _glyph(ch: String) -> Texture2D:
	if not _cache.has(ch):
		_cache[ch] = load(DIGIT_PATH % ch)
	return _cache[ch]


func _get_minimum_size() -> Vector2:
	if not is_inside_tree():
		return Vector2.ZERO
	var total_width := 0.0
	var tallest := 0.0
	for i in _display.length():
		var tex := _glyph(_display[i])
		if tex == null:
			continue
		total_width += tex.get_width() * digit_scale
		if i < _display.length() - 1:
			total_width += spacing
		tallest = maxf(tallest, tex.get_height() * digit_scale)
	return Vector2(total_width, tallest)


func _draw() -> void:
	var content_width := 0.0
	var content_height := 0.0
	for i in _display.length():
		var tex := _glyph(_display[i])
		if tex == null:
			continue
		content_width += tex.get_width() * digit_scale
		if i < _display.length() - 1:
			content_width += spacing
		content_height = maxf(content_height, tex.get_height() * digit_scale)
	var start_x := 0.0
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		start_x = (size.x - content_width) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		start_x = size.x - content_width
	var x := start_x
	for i in _display.length():
		var tex := _glyph(_display[i])
		if tex == null:
			continue
		var w := tex.get_width() * digit_scale
		var h := tex.get_height() * digit_scale
		var dst := Rect2(x, (size.y - h) * 0.5, w, h)
		draw_texture_rect(tex, dst, false, tint)
		x += w + spacing

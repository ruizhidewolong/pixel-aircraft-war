class_name PickupItem
extends Node2D
## A falling pickup: life, shield or bomb.

signal collected(pickup)

const TEX_LIFE := preload("res://assets/art/prop/tile_0024.png")
const TEX_SHIELD := preload("res://assets/art/prop/tile_0026.png")
const TEX_BOMB := preload("res://assets/art/prop/tile_0025.png")
const TEX_GLOW := preload("res://assets/fx/glow.png")
const FONT := preload("res://assets/fonts/NotoSansSC-VF.ttf")

const TEX_MAP := {
	"life": TEX_LIFE,
	"shield": TEX_SHIELD,
	"bomb": TEX_BOMB,
}
const COLOR_MAP := {
	"life": Color("#ff7189"),
	"shield": Color("#55e6ff"),
	"bomb": Color("#ffb347"),
}
const LABEL_MAP := {
	"life": "生命",
	"shield": "护盾",
	"bomb": "炸弹",
}

var kind: String = "life"
var game: Node
var dead: bool = false
var base_x: float = 0.0
var radius: float = 38.0
var age: float = 0.0
var phase: float = 0.0
var fall_speed: float = 86.0
var sway: float = 24.0

var _visual: Node2D
var _glow: Sprite2D
var _icon: Sprite2D
var _tag: Label


func configure(p_kind: String, p_game: Node, p_position: Vector2) -> void:
	kind = p_kind
	game = p_game
	position = p_position
	base_x = p_position.x
	phase = randf() * TAU
	radius = 38.0

	_visual = Node2D.new()
	add_child(_visual)

	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = Sprite2D.new()
	_glow.texture = TEX_GLOW
	_glow.material = glow_material
	_glow.modulate = Color(COLOR_MAP[kind], 0.45)
	_glow.scale = Vector2(0.62, 0.62)
	_visual.add_child(_glow)

	_icon = Sprite2D.new()
	_icon.texture = TEX_MAP[kind]
	_icon.scale = Vector2(3.0, 3.0)
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual.add_child(_icon)

	_tag = Label.new()
	_tag.text = LABEL_MAP[kind]
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag.size = Vector2(80.0, 24.0)
	_tag.position = Vector2(-40.0, -52.0)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_theme_font_override("font", FONT)
	_tag.add_theme_font_size_override("font_size", 14)
	_tag.add_theme_color_override("font_color", COLOR_MAP[kind].lightened(0.45))
	_tag.add_theme_color_override("font_outline_color", Color("#04101d"))
	_tag.add_theme_constant_override("outline_size", 4)
	_visual.add_child(_tag)

	z_index = 5


func _ready() -> void:
	add_to_group("pickups")


func _physics_process(delta: float) -> void:
	if dead:
		return
	age += delta
	position.y += fall_speed * delta
	position.x = base_x + sin(age * 2.1 + phase) * sway
	position.x = clampf(position.x, 32.0, get_viewport_rect().size.x - 32.0)
	if _visual:
		_visual.position.y = sin(age * 3.0 + phase) * 5.0
	if _glow:
		var pulse := 0.62 + sin(age * 4.2 + phase) * 0.05
		_glow.scale = Vector2(pulse, pulse)
	if position.y > get_viewport_rect().size.y + 70.0:
		queue_free()


func collect() -> void:
	if dead:
		return
	dead = true
	remove_from_group("pickups")
	collected.emit(self)
	queue_free()

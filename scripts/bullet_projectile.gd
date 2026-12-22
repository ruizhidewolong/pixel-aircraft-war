class_name BulletProjectile
extends Node2D
## Lightweight bullet with manual (group based) collision handling.

var game: Node
var velocity: Vector2 = Vector2.ZERO
var radius: float = 7.0
var damage: int = 1
var friendly: bool = false
var dead: bool = false
var sprite: Sprite2D
var spin_speed: float = 0.0
var _age: float = 0.0
var _pulse: bool = false
var _base_scale: Vector2 = Vector2.ONE


func configure(
	p_game: Node,
	p_position: Vector2,
	p_velocity: Vector2,
	p_texture: Texture2D,
	p_radius: float,
	p_damage: int,
	p_friendly: bool,
	p_visual_scale: float,
	p_spin: float = 0.0,
	p_pulse: bool = false
) -> void:
	game = p_game
	position = p_position
	velocity = p_velocity
	radius = p_radius
	damage = p_damage
	friendly = p_friendly
	spin_speed = p_spin
	_pulse = p_pulse

	sprite = Sprite2D.new()
	sprite.texture = p_texture
	sprite.scale = Vector2(p_visual_scale, p_visual_scale)
	_base_scale = sprite.scale
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	if friendly:
		add_to_group("player_bullets")
		z_index = 8
	else:
		add_to_group("enemy_bullets")
		z_index = 9


func _physics_process(delta: float) -> void:
	if dead:
		return
	_age += delta
	position += velocity * delta
	if sprite:
		if spin_speed != 0.0:
			sprite.rotation += spin_speed * delta
		if _pulse:
			var s := 1.0 + sin(_age * 14.0) * 0.06
			sprite.scale = _base_scale * s

	var view := get_viewport_rect().size
	if position.y < -70.0 or position.y > view.y + 70.0 or position.x < -70.0 or position.x > view.x + 70.0:
		_remove()


func consume() -> void:
	_remove()


func _remove() -> void:
	if dead:
		return
	dead = true
	remove_from_group("player_bullets")
	remove_from_group("enemy_bullets")
	queue_free()

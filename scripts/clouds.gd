extends Node2D
## Soft pixel clouds drifting over the map for depth.

const CLOUD_TEXTURES := [
	preload("res://assets/fx/cloud_1.png"),
	preload("res://assets/fx/cloud_2.png"),
	preload("res://assets/fx/cloud_3.png"),
]

var speed_multiplier: float = 1.0
var _clouds: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = -15
	_rng.randomize()
	for i in 5:
		_spawn_cloud(true)
	_spawn_timer = _rng.randf_range(1.2, 2.2)


func set_speed_multiplier(value: float) -> void:
	speed_multiplier = value


func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_cloud(false)
		_spawn_timer = _rng.randf_range(1.4, 2.8)

	var view_height := get_viewport_rect().size.y
	for i in range(_clouds.size() - 1, -1, -1):
		var cloud: Dictionary = _clouds[i]
		var sprite: Sprite2D = cloud["sprite"]
		if not is_instance_valid(sprite):
			_clouds.remove_at(i)
			continue
		cloud["age"] += delta
		var age: float = cloud["age"]
		sprite.position.y += float(cloud["speed"]) * speed_multiplier * delta
		sprite.position.x = float(cloud["base_x"]) + sin(age * 0.45 + float(cloud["phase"])) * float(cloud["sway"])
		if sprite.position.y > view_height + 140.0:
			sprite.queue_free()
			_clouds.remove_at(i)


func _spawn_cloud(initial: bool) -> void:
	var view_size := get_viewport_rect().size
	var sprite := Sprite2D.new()
	sprite.texture = CLOUD_TEXTURES[_rng.randi_range(0, CLOUD_TEXTURES.size() - 1)]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * _rng.randf_range(1.1, 2.2)
	var alpha := _rng.randf_range(0.16, 0.36)
	sprite.modulate = Color(0.82, 0.93, 1.0, alpha)
	sprite.rotation = _rng.randf_range(-0.08, 0.08)
	var start_y := _rng.randf_range(0.0, view_size.y) if initial else -_rng.randf_range(70.0, 150.0)
	var base_x := _rng.randf_range(-40.0, view_size.x + 40.0)
	sprite.position = Vector2(base_x, start_y)
	add_child(sprite)
	_clouds.append({
		"sprite": sprite,
		"speed": _rng.randf_range(48.0, 90.0),
		"base_x": base_x,
		"sway": _rng.randf_range(10.0, 30.0),
		"phase": _rng.randf() * TAU,
		"age": _rng.randf() * 5.0,
	})

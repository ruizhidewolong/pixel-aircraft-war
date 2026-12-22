class_name EnemyShip
extends Node2D
## Two enemy families:
##  * planes  - fast, weaving and diving attackers that fire aimed bolts.
##  * tanks   - slow, heavy ground units that fire slow three-way shells.

signal defeated(enemy, points)

const TEX_SCOUT := preload("res://assets/art/enemy/ship_0009.png")
const TEX_STRIKER := preload("res://assets/art/enemy/ship_0005.png")
const TEX_TANK := preload("res://assets/art/enemy/tile_0029.png")
const TEX_SHADOW := preload("res://assets/fx/shadow.png")
const FLASH_SHADER := preload("res://shaders/flash.gdshader")

var kind: String = "scout"
var game: Node
var is_tank: bool = false
var wave: int = 1
var max_hp: int = 2
var hp: int = 2
var points: int = 100
var drop_chance: float = 0.12
var suppress_drop: bool = false
var hit_radius: float = 28.0
var body_radius: float = 26.0
var dead: bool = false
var age: float = 0.0
var fire_interval: float = 1.5
var fire_timer: float = 1.0
var visual_base_scale: Vector2 = Vector2(2.0, 2.0)

var _visual: Node2D
var _sprite: Sprite2D
var _shadow: Sprite2D
var _health_bar: EnemyHealthBar
var _flash_material: ShaderMaterial
var _flash_tween: Tween
var _punch_tween: Tween
var _start_x: float = 0.0
var _phase: float = 0.0
var _speed: float = 110.0
var _strafe_amp: float = 70.0
var _hold_y: float = 260.0
var _hold_time: float = 5.0
var _hold_age: float = 0.0
var _holding: bool = false
var _diving: bool = false
var _target_y: float = 250.0


func configure(p_kind: String, p_game: Node, p_wave: int, spawn_x: float, spawn_y: float = -54.0) -> void:
	kind = p_kind
	game = p_game
	wave = maxi(1, p_wave)
	position = Vector2(spawn_x, spawn_y)
	_start_x = spawn_x
	_phase = randf() * TAU
	age = 0.0
	_holding = false
	_diving = false
	_hold_age = 0.0

	match kind:
		"scout":
			is_tank = false
			max_hp = 2
			points = 100
			drop_chance = 0.12
			hit_radius = 27.0
			body_radius = 24.0
			visual_base_scale = Vector2(2.0, 2.0)
			_speed = 104.0 + minf(float(wave) * 7.0, 70.0)
			_strafe_amp = randf_range(48.0, 86.0)
			fire_interval = maxf(0.82, 1.52 - float(wave) * 0.06)
			fire_timer = randf_range(0.55, 1.0)
		"striker":
			is_tank = false
			max_hp = 4
			points = 180
			drop_chance = 0.18
			hit_radius = 29.0
			body_radius = 27.0
			visual_base_scale = Vector2(2.0, 2.0)
			_speed = 128.0
			_strafe_amp = randf_range(66.0, 108.0)
			_hold_y = randf_range(210.0, 330.0)
			_hold_time = randf_range(4.6, 6.6)
			fire_interval = maxf(0.95, 1.72 - float(wave) * 0.05)
			fire_timer = randf_range(0.8, 1.3)
		_:
			kind = "tank"
			is_tank = true
			max_hp = 6 + (wave - 1) * 2
			points = 350
			drop_chance = 0.65
			hit_radius = 30.0
			body_radius = 34.0
			visual_base_scale = Vector2(4.0, 4.0)
			_speed = 88.0
			_strafe_amp = randf_range(44.0, 72.0)
			_target_y = randf_range(190.0, 300.0)
			fire_interval = maxf(1.65, 2.75 - float(wave) * 0.08)
			fire_timer = 1.35
	hp = max_hp
	_build_visuals()


func _build_visuals() -> void:
	z_index = 2 if is_tank else 3

	_shadow = Sprite2D.new()
	_shadow.texture = TEX_SHADOW
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.position = Vector2(7.0, 31.0) if is_tank else Vector2(5.0, 25.0)
	_shadow.scale = Vector2(1.8, 1.2) if is_tank else Vector2(1.15, 0.92)
	_shadow.modulate = Color(1.0, 1.0, 1.0, 0.72)
	_shadow.z_index = -1
	add_child(_shadow)

	var texture: Texture2D
	if kind == "scout":
		texture = TEX_SCOUT
	elif kind == "striker":
		texture = TEX_STRIKER
	else:
		texture = TEX_TANK

	_visual = Node2D.new()
	_visual.scale = visual_base_scale
	_visual.rotation = PI
	add_child(_visual)

	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	_flash_material.set_shader_parameter("flash", 0.0)
	_flash_material.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0))
	_sprite.material = _flash_material
	_visual.add_child(_sprite)

	if is_tank:
		_health_bar = EnemyHealthBar.new()
		_health_bar.position = Vector2(0.0, -43.0)
		add_child(_health_bar)
		_health_bar.ratio = 1.0


func _ready() -> void:
	add_to_group("enemies")
	if is_tank:
		add_to_group("tanks")


func _physics_process(delta: float) -> void:
	if dead:
		return
	age += delta
	match kind:
		"scout":
			_update_scout(delta)
		"striker":
			_update_striker(delta)
		_:
			_update_tank(delta)

	if _visual:
		_visual.position.y = sin(age * 4.0 + _phase) * 1.3

	fire_timer -= delta
	if fire_timer <= 0.0:
		if _can_fire():
			_fire()
		fire_timer = fire_interval * randf_range(0.9, 1.12)

	_cleanup_offscreen()


func _update_scout(delta: float) -> void:
	position.y += _speed * delta
	var view_width := get_viewport_rect().size.x
	position.x = clampf(_start_x + sin(age * 2.25 + _phase) * _strafe_amp, 28.0, view_width - 28.0)
	_visual.rotation = PI + sin(age * 3.2 + _phase) * 0.085


func _update_striker(delta: float) -> void:
	var view_width := get_viewport_rect().size.x
	if not _holding:
		position.y += _speed * delta
		var desired_x := _start_x + sin(age * 1.1 + _phase) * _strafe_amp * 0.35
		position.x = lerpf(position.x, desired_x, 1.0 - exp(-2.2 * delta))
		_visual.rotation = PI + sin(age * 2.2 + _phase) * 0.06
		if position.y >= _hold_y:
			position.y = _hold_y
			_holding = true
			_hold_age = 0.0
	elif not _diving:
		_hold_age += delta
		position.y = _hold_y + sin(age * 1.35 + _phase) * 12.0
		position.x = clampf(_start_x + sin(age * 0.95 + _phase) * _strafe_amp, 32.0, view_width - 32.0)
		_visual.rotation = PI + sin(age * 2.7 + _phase) * 0.08
		if _hold_age >= _hold_time:
			_diving = true
	else:
		position.y += 232.0 * delta
		position.x = clampf(position.x + sin(age * 5.2 + _phase) * 92.0 * delta, 28.0, view_width - 28.0)
		_visual.rotation = PI + clampf(sin(age * 2.6 + _phase) * 0.12, -0.15, 0.15)


func _update_tank(delta: float) -> void:
	var view_width := get_viewport_rect().size.x
	if position.y < _target_y:
		position.y = minf(_target_y, position.y + _speed * delta)
	else:
		position.y = _target_y + sin(age * 1.2 + _phase) * 3.0
		position.x = clampf(_start_x + sin(age * 0.45 + _phase) * _strafe_amp, 44.0, view_width - 44.0)
	_visual.rotation = PI + sin(age * 0.8 + _phase) * 0.025


func _can_fire() -> bool:
	if dead or game == null or not game.is_playing():
		return false
	var view_height := get_viewport_rect().size.y
	if position.y < 24.0 or position.y > view_height - 80.0:
		return false
	var player: Node = game.player
	return player != null and is_instance_valid(player) and player.active


func _fire() -> void:
	var player: Node = game.player
	if player == null or not is_instance_valid(player):
		return
	var muzzle := position + Vector2(0.0, 31.0)
	var aim: Vector2 = player.position - muzzle
	if aim.length_squared() < 1.0:
		return
	aim = aim.normalized()
	var wave_bonus := minf(float(wave - 1), 8.0)
	if kind == "scout":
		game.spawn_enemy_bullet(muzzle, aim, 205.0 + wave_bonus * 7.0, "star")
	elif kind == "striker":
		game.spawn_enemy_bullet(muzzle, aim.rotated(-0.14), 195.0 + wave_bonus * 7.0, "star")
		game.spawn_enemy_bullet(muzzle, aim.rotated(0.14), 195.0 + wave_bonus * 7.0, "star")
	else:
		game.spawn_enemy_bullet(muzzle, aim.rotated(-0.2), 148.0 + wave_bonus * 4.0, "shell")
		game.spawn_enemy_bullet(muzzle, aim, 148.0 + wave_bonus * 4.0, "shell")
		game.spawn_enemy_bullet(muzzle, aim.rotated(0.2), 148.0 + wave_bonus * 4.0, "shell")


func _cleanup_offscreen() -> void:
	if is_tank:
		return
	var view := get_viewport_rect().size
	if position.y > view.y + 110.0 or position.x < -120.0 or position.x > view.x + 120.0:
		dead = true
		remove_from_group("enemies")
		queue_free()


func take_damage(amount: int, hit_position: Vector2, silent: bool = false) -> void:
	if dead:
		return
	hp -= maxi(1, amount)
	if _health_bar:
		_health_bar.ratio = float(maxi(hp, 0)) / float(maxi(max_hp, 1))
	_flash()
	_punch()
	if not silent and game != null:
		game.on_enemy_hit(self, hit_position)
	if hp <= 0:
		_die()


func _punch() -> void:
	if _punch_tween and _punch_tween.is_valid():
		_punch_tween.kill()
	_visual.scale = visual_base_scale
	_punch_tween = create_tween()
	var squash := 1.12 if not is_tank else 1.08
	_punch_tween.tween_property(_visual, "scale", visual_base_scale * squash, 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_punch_tween.tween_property(_visual, "scale", visual_base_scale, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_material.set_shader_parameter("flash_color", Color(1.0, 0.93, 0.72))
	_flash_material.set_shader_parameter("flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.16)


func _set_flash(value: float) -> void:
	_flash_material.set_shader_parameter("flash", value)


func _die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	remove_from_group("tanks")
	set_physics_process(false)
	if _health_bar:
		_health_bar.visible = false
	defeated.emit(self, points)
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if _punch_tween and _punch_tween.is_valid():
		_punch_tween.kill()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_visual, "scale", visual_base_scale * 1.32, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)

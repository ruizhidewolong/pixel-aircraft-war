class_name PlayerShip
extends Node2D
## The player's pixel interceptor. Auto-fires, follows touch/mouse drags,
## supports keyboard movement and tracks shield / post-hit invulnerability.

signal fired

const SHIP_TEXTURE := preload("res://assets/art/player/ship_0002.png")
const SHIELD_TEXTURE := preload("res://assets/fx/shield.png")
const GLOW_TEXTURE := preload("res://assets/fx/glow.png")
const FLASH_SHADER := preload("res://shaders/flash.gdshader")

const MAX_SHIELD := 3.0
const HIT_INVULNERABILITY := 1.5
const MOVE_SPEED := 540.0
const FIRE_INTERVAL := 0.5
const BULLET_OFFSET_X := 17.0
const MUZZLE_OFFSET_Y := 38.0
const TOP_MARGIN := 166.0
const SIDE_MARGIN := 38.0
const BOTTOM_MARGIN := 82.0

var game: Node
var active: bool = false
var hit_radius: float = 19.0
var shield_time: float = 0.0
var invulnerability_time: float = 0.0
var fire_timer: float = 0.0

var _body: Sprite2D
var _glow: Sprite2D
var _shield_sprite: Sprite2D
var _flash_material: ShaderMaterial
var _flash_tween: Tween
var _shield_tween: Tween
var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO
var _drag_target: Vector2 = Vector2.ZERO
var _flame_time: float = 0.0
var _blink_time: float = 0.0


func _ready() -> void:
	add_to_group("player")
	z_index = 4

	_glow = Sprite2D.new()
	_glow.texture = GLOW_TEXTURE
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = glow_material
	_glow.modulate = Color(0.5, 0.86, 1.0, 0.16)
	_glow.position = Vector2(0.0, 10.0)
	_glow.scale = Vector2(0.95, 0.95)
	add_child(_glow)

	_body = Sprite2D.new()
	_body.texture = SHIP_TEXTURE
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body.scale = Vector2(2.0, 2.0)
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	_flash_material.set_shader_parameter("flash", 0.0)
	_flash_material.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0))
	_body.material = _flash_material
	add_child(_body)

	_shield_sprite = Sprite2D.new()
	_shield_sprite.texture = SHIELD_TEXTURE
	_shield_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shield_sprite.scale = Vector2.ONE
	_shield_sprite.modulate = Color(1.0, 1.0, 1.0, 0.93)
	_shield_sprite.visible = false
	add_child(_shield_sprite)

	visible = false
	set_physics_process(false)
	set_process_unhandled_input(false)


func activate_at(start_position: Vector2) -> void:
	active = true
	visible = true
	set_physics_process(true)
	set_process_unhandled_input(true)
	position = _clamp_position(start_position)
	shield_time = 0.0
	invulnerability_time = 0.0
	fire_timer = 0.08
	_dragging = false
	_blink_time = 0.0
	_shield_sprite.visible = false
	if _shield_tween and _shield_tween.is_valid():
		_shield_tween.kill()
	modulate = Color.WHITE
	visible = true
	queue_redraw()


func deactivate() -> void:
	active = false
	_dragging = false
	shield_time = 0.0
	invulnerability_time = 0.0
	set_physics_process(false)
	set_process_unhandled_input(false)
	visible = false


func kill() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if _shield_tween and _shield_tween.is_valid():
		_shield_tween.kill()
	deactivate()
	remove_from_group("player")


func reset_input() -> void:
	_dragging = false


func is_playing() -> bool:
	return game != null and game.is_playing()


func is_protected() -> bool:
	return (not active) or shield_time > 0.0 or invulnerability_time > 0.0


func has_shield() -> bool:
	return shield_time > 0.0


func apply_hit() -> bool:
	if not active or is_protected():
		return false
	invulnerability_time = HIT_INVULNERABILITY
	_blink_time = 0.0
	_flash_hit()
	return true


func activate_shield() -> void:
	if not active:
		return
	shield_time = MAX_SHIELD
	_shield_sprite.visible = true
	_shield_sprite.rotation = -0.55
	_shield_sprite.scale = Vector2(0.55, 0.55)
	if _shield_tween and _shield_tween.is_valid():
		_shield_tween.kill()
	_shield_tween = create_tween()
	_shield_tween.tween_property(_shield_sprite, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	if not active:
		return
	_update_timers(delta)
	_update_movement(delta)
	_update_fire(delta)
	_update_visuals(delta)
	queue_redraw()


func _update_timers(delta: float) -> void:
	if shield_time > 0.0:
		shield_time = maxf(0.0, shield_time - delta)
		if shield_time == 0.0:
			_shield_sprite.visible = false
	if invulnerability_time > 0.0:
		invulnerability_time = maxf(0.0, invulnerability_time - delta)
		if invulnerability_time == 0.0 and modulate != Color.WHITE:
			modulate = Color.WHITE


func _update_movement(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0

	if direction.length_squared() > 0.0:
		_dragging = false
		direction = direction.normalized()
		position += direction * MOVE_SPEED * delta
	elif _dragging:
		var weight := 1.0 - exp(-26.0 * delta)
		position = position.lerp(_drag_target, weight)
		if position.distance_squared_to(_drag_target) < 0.25:
			position = _drag_target
	position = _clamp_position(position)


func _update_fire(delta: float) -> void:
	fire_timer -= delta
	if fire_timer <= 0.0:
		fire_timer += FIRE_INTERVAL
		if is_playing():
			_fire()
		if fire_timer < 0.0:
			fire_timer = FIRE_INTERVAL


func _fire() -> void:
	if game == null:
		return
	var muzzle := position + Vector2(0.0, -MUZZLE_OFFSET_Y)
	game.spawn_player_bullet(muzzle + Vector2(-BULLET_OFFSET_X, 0.0))
	game.spawn_player_bullet(muzzle + Vector2(BULLET_OFFSET_X, 0.0))
	fired.emit()


func _update_visuals(delta: float) -> void:
	_flame_time += delta
	if shield_time > 0.0:
		_shield_sprite.visible = true
		_shield_sprite.rotation += delta * 0.7
		if not (_shield_tween and _shield_tween.is_valid() and _shield_tween.is_running()):
			var pulse := Vector2.ONE * (1.0 + sin(_flame_time * 7.0) * 0.035)
			_shield_sprite.scale = pulse
	else:
		_shield_sprite.visible = false

	if invulnerability_time > 0.0 and shield_time <= 0.0:
		_blink_time += delta
		var a := 0.45 + 0.55 * (0.5 + 0.5 * sin(_blink_time * 26.0))
		modulate.a = a
	elif modulate.a != 1.0:
		modulate.a = 1.0


func _draw() -> void:
	if not active:
		return
	# Twin engine flames. The sprite itself is scaled x2 by its child node, so
	# these coordinates are in the parent (screen pixel) space.
	for i in 2:
		var base_x := -20.0 if i == 0 else 20.0
		var top_y := 20.0
		var flicker := 0.78 + 0.22 * sin(_flame_time * 41.0 + float(i) * 2.1)
		var length := (13.0 + 8.0 * flicker) * (0.82 + 0.18 * sin(_flame_time * 53.0 + float(i)))
		draw_colored_polygon(PackedVector2Array([
			Vector2(base_x - 6.0, top_y),
			Vector2(base_x + 6.0, top_y),
			Vector2(base_x + 3.0, top_y + length * 0.55),
			Vector2(base_x - 1.0, top_y + length),
		]), Color("#ff8b2e"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(base_x - 2.5, top_y),
			Vector2(base_x + 2.5, top_y),
			Vector2(base_x + 0.8, top_y + length * 0.45),
			Vector2(base_x - 0.4, top_y + length * 0.68),
		]), Color("#ffe681"))


func _unhandled_input(event: InputEvent) -> void:
	if not active or not is_playing():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_end_drag()
	elif event is InputEventScreenDrag:
		if _dragging:
			_set_drag_target(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_end_drag()
	elif event is InputEventMouseMotion:
		if _dragging:
			_set_drag_target(event.position)


func _begin_drag(pointer_position: Vector2) -> void:
	if position.distance_to(pointer_position) <= 118.0:
		_grab_offset = position - pointer_position
	else:
		_grab_offset = Vector2(0.0, -76.0)
	_dragging = true
	_set_drag_target(pointer_position)


func _set_drag_target(pointer_position: Vector2) -> void:
	_drag_target = _clamp_position(pointer_position + _grab_offset)


func _end_drag() -> void:
	_dragging = false


func _clamp_position(p: Vector2) -> Vector2:
	var view_size := get_viewport_rect().size
	return Vector2(
		clampf(p.x, SIDE_MARGIN, view_size.x - SIDE_MARGIN),
		clampf(p.y, TOP_MARGIN, view_size.y - BOTTOM_MARGIN)
	)


func _flash_hit() -> void:
	_flash_material.set_shader_parameter("flash_color", Color(1.0, 0.36, 0.3))
	_flash_material.set_shader_parameter("flash", 1.0)
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, 0.28)
	_flash_tween.tween_callback(_reset_flash_color)


func _set_flash_amount(value: float) -> void:
	_flash_material.set_shader_parameter("flash", value)


func _reset_flash_color() -> void:
	_flash_material.set_shader_parameter("flash", 0.0)
	_flash_material.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0))

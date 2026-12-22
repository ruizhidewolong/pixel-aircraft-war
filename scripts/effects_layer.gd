class_name EffectsLayer
extends Node2D
## Visual feedback: explosions, sparks, particles and floating labels.

const BOOM_SHEET := preload("res://assets/fx/explosion.png")
const HIT_STAR := preload("res://assets/art/bullet/tile_0006.png")
const HIT_DOTS := preload("res://assets/art/bullet/tile_0007.png")
const GLOW := preload("res://assets/fx/glow.png")
const FONT := preload("res://assets/fonts/NotoSansSC-VF.ttf")

const BOOM_FRAMES := 8
const BOOM_FRAME_SIZE := 64.0

var _frames: SpriteFrames
var _square_texture: Texture2D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 20
	_rng.randomize()
	_frames = _build_frames()
	_square_texture = _make_square_texture()


func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("boom")
	frames.set_animation_speed("boom", 22.0)
	frames.set_animation_loop("boom", false)
	for i in BOOM_FRAMES:
		var atlas := AtlasTexture.new()
		atlas.atlas = BOOM_SHEET
		atlas.region = Rect2(float(i) * BOOM_FRAME_SIZE, 0.0, BOOM_FRAME_SIZE, BOOM_FRAME_SIZE)
		frames.add_frame("boom", atlas)
	return frames


func _make_square_texture() -> Texture2D:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func clear() -> void:
	for child in get_children():
		child.queue_free()


func spawn_explosion(position: Vector2, size: float = 1.0, tint: Color = Color.WHITE) -> void:
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = _frames
	anim.animation = "boom"
	anim.position = position
	anim.scale = Vector2.ONE * size
	anim.rotation = _rng.randf_range(-0.4, 0.4)
	anim.modulate = tint
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(anim)
	anim.animation_finished.connect(anim.queue_free)
	anim.play("boom")
	if size >= 1.15:
		var glow := Sprite2D.new()
		glow.texture = GLOW
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat
		glow.position = position
		glow.modulate = Color(1.0, 0.5, 0.18, 0.7)
		glow.scale = Vector2.ONE * (0.35 * size)
		add_child(glow)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(glow, "scale", Vector2.ONE * (1.35 * size), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(glow, "modulate:a", 0.0, 0.4)
		tween.chain().tween_callback(glow.queue_free)
	spawn_particles(position, Color("#ffb347"), int(6.0 + 7.0 * size), 70.0, 260.0, 0.42, 4.0)
	spawn_particles(position, Color("#ffe9a8"), int(3.0 + 4.0 * size), 40.0, 190.0, 0.32, 3.0)


func spawn_hit_spark(position: Vector2, color: Color = Color("#ffe680"), strong: bool = false) -> void:
	var star := Sprite2D.new()
	star.texture = HIT_STAR
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star.position = position
	star.modulate = color
	star.rotation = _rng.randf_range(0.0, TAU)
	star.scale = Vector2.ONE * (1.1 if strong else 0.85)
	add_child(star)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(star, "scale", Vector2.ONE * (2.4 if strong else 1.8), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(star, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(star.queue_free)
	spawn_particles(position, color, 4 if strong else 2, 45.0, 130.0, 0.22, 3.0)


func spawn_shield_spark(position: Vector2) -> void:
	var dot := Sprite2D.new()
	dot.texture = HIT_DOTS
	dot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dot.position = position
	dot.modulate = Color("#9ff2ff")
	dot.rotation = _rng.randf_range(0.0, TAU)
	dot.scale = Vector2.ONE * 0.8
	add_child(dot)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(dot, "scale", Vector2.ONE * 1.7, 0.13)
	tween.tween_property(dot, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(dot.queue_free)
	spawn_particles(position, Color("#8beeff"), 3, 40.0, 120.0, 0.2, 3.0)


func spawn_pickup_burst(position: Vector2, color: Color) -> void:
	spawn_hit_spark(position, color, true)
	spawn_particles(position, color, 18, 90.0, 280.0, 0.55, 4.0)
	spawn_particles(position, Color.WHITE, 6, 60.0, 180.0, 0.4, 3.0)
	var ring := Sprite2D.new()
	ring.texture = GLOW
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = mat
	ring.position = position
	ring.modulate = Color(color.r, color.g, color.b, 0.8)
	ring.scale = Vector2.ONE * 0.35
	add_child(ring)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector2.ONE * 1.1, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.38)
	tween.chain().tween_callback(ring.queue_free)


func spawn_particles(
	position: Vector2,
	color: Color,
	count: int,
	min_speed: float,
	max_speed: float,
	lifetime: float = 0.35,
	size: float = 4.0,
	gravity: float = 180.0
) -> void:
	for i in count:
		var particle := Sprite2D.new()
		particle.texture = _square_texture
		particle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		particle.position = position + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-5.0, 5.0))
		particle.scale = Vector2.ONE * (size / 4.0)
		particle.modulate = color
		add_child(particle)
		var angle := _rng.randf() * TAU
		var speed := _rng.randf_range(min_speed, max_speed)
		var target := position + Vector2(cos(angle), sin(angle)) * speed * lifetime
		target.y += gravity * lifetime * lifetime
		var fade_time := lifetime * _rng.randf_range(0.55, 0.95)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(particle, "position", target, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(particle, "modulate:a", 0.0, fade_time).set_delay(lifetime - fade_time)
		tween.tween_property(particle, "scale", particle.scale * 0.3, lifetime)
		tween.chain().tween_callback(particle.queue_free)


func spawn_floating_text(text: String, position: Vector2, color: Color = Color.WHITE, font_size: int = 22) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(420.0, 44.0)
	label.position = position - Vector2(210.0, 22.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#03101e"))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0.0, -52.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tween.chain().tween_callback(label.queue_free)

extends Node2D
## 像素飞机大战 - game controller
## Owns the state machine (TITLE -> PLAYING -> PAUSED -> GAME OVER), the
## spawning rules, scoring and every collision test.

enum State { TITLE, PLAYING, PAUSED, DYING, GAME_OVER }

const BgScript := preload("res://scripts/background.gd")
const CloudScript := preload("res://scripts/clouds.gd")
const EffectsScript := preload("res://scripts/effects_layer.gd")
const UIScript := preload("res://scripts/game_ui.gd")
const PlayerScript := preload("res://scripts/player_ship.gd")
const EnemyScript := preload("res://scripts/enemy_ship.gd")
const BulletScript := preload("res://scripts/bullet_projectile.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

const TEX_PLAYER_BULLET := preload("res://assets/art/bullet/tile_0000.png")
const TEX_ENEMY_STAR := preload("res://assets/art/bullet/tile_0004_red.png")
const TEX_ENEMY_SHELL := preload("res://assets/art/bullet/tile_0008_red_circle.png")
const AUDIO_BGM := preload("res://assets/audio/bgm.wav")

const SAVE_PATH := "user://pixel_air_strike.cfg"
const START_LIVES := 3
const MAX_LIVES := 5
const WAVE_DURATION := 25.0
const PLAYER_BULLET_SPEED := 780.0
const PLAYER_BULLET_RADIUS := 8.0
const TANK_LIMIT := 3
const PICKUP_COLORS := {
	"life": Color("#ff7189"),
	"shield": Color("#55e6ff"),
	"bomb": Color("#ffb347"),
}
const SFX_PATHS := {
	"shoot": "res://assets/audio/shoot.wav",
	"hit": "res://assets/audio/hit.wav",
	"explode": "res://assets/audio/explode.wav",
	"explode_big": "res://assets/audio/explode_big.wav",
	"pickup": "res://assets/audio/pickup.wav",
	"shield": "res://assets/audio/shield.wav",
	"hurt": "res://assets/audio/hurt.wav",
	"bomb": "res://assets/audio/bomb.wav",
	"start": "res://assets/audio/start.wav",
	"gameover": "res://assets/audio/gameover.wav",
	"ui": "res://assets/audio/ui.wav",
}
const SFX_BASE_DB := {
	"shoot": -23.0,
	"hit": -12.0,
	"explode": -7.0,
	"explode_big": -4.0,
	"pickup": -6.0,
	"shield": -5.0,
	"hurt": -5.0,
	"bomb": -3.0,
	"start": -7.0,
	"gameover": -6.0,
	"ui": -16.0,
}

var state: State = State.TITLE
var player: Node = null
var score: int = 0
var lives: int = START_LIVES
var elapsed: float = 0.0
var wave: int = 1
var kills: int = 0
var best_score: int = 0
var new_record: bool = false
var audio_enabled: bool = true

var _view_size: Vector2 = Vector2(576.0, 1024.0)
var _world: Node2D
var _background: Node2D
var _clouds: Node2D
var _entities: Node2D
var _effects: EffectsLayer
var _camera: Camera2D
var _ui: GameUI

var _plane_timer: float = 0.0
var _tank_timer: float = 0.0
var _pickup_timer: float = 0.0
var _death_timer: float = 0.0
var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0

var _rng := RandomNumberGenerator.new()
var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sfx_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_view_size = get_viewport_rect().size
	_build_scene()
	_load_progress()
	_setup_audio()
	_connect_ui()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_ui.set_audio_enabled(audio_enabled)
	set_physics_process(false)
	_show_title()


func _build_scene() -> void:
	_world = Node2D.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)

	_background = BgScript.new()
	_background.name = "Background"
	_world.add_child(_background)

	_clouds = CloudScript.new()
	_clouds.name = "Clouds"
	_world.add_child(_clouds)

	_entities = Node2D.new()
	_entities.name = "Entities"
	_world.add_child(_entities)

	_effects = EffectsScript.new()
	_effects.name = "Effects"
	_world.add_child(_effects)

	_camera = Camera2D.new()
	_camera.name = "Camera"
	_camera.position = _view_size * 0.5
	_camera.enabled = true
	add_child(_camera)
	_camera.make_current()

	_ui = UIScript.new()
	_ui.name = "UI"
	add_child(_ui)


func _connect_ui() -> void:
	_ui.start_requested.connect(_on_start_requested)
	_ui.pause_requested.connect(pause_game)
	_ui.resume_requested.connect(resume_game)
	_ui.restart_requested.connect(_on_restart_requested)
	_ui.title_requested.connect(_on_title_requested)
	_ui.audio_toggle_requested.connect(_on_audio_toggle_requested)


# ---------------------------------------------------------------------------
# Persistence and audio
# ---------------------------------------------------------------------------

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best_score = int(config.get_value("progress", "best_score", 0))
		audio_enabled = bool(config.get_value("settings", "audio_enabled", true))


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "best_score", best_score)
	config.set_value("settings", "audio_enabled", audio_enabled)
	config.save(SAVE_PATH)


func _setup_audio() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGM"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_player)
	if AUDIO_BGM is AudioStreamWAV:
		var stream: AudioStreamWAV = AUDIO_BGM
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
	_bgm_player.stream = AUDIO_BGM
	_bgm_player.volume_db = -11.0
	_bgm_player.finished.connect(_on_bgm_finished)

	for i in 8:
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SFX%d" % i
		sfx.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sfx)
		_sfx_players.append(sfx)
	for key in SFX_PATHS.keys():
		_sfx_streams[key] = load(SFX_PATHS[key])
	_apply_audio_setting()


func _apply_audio_setting() -> void:
	var master_index := AudioServer.get_bus_index("Master")
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, not audio_enabled)


func _start_bgm() -> void:
	if _bgm_player and not _bgm_player.playing:
		_bgm_player.play()


func _on_bgm_finished() -> void:
	if _bgm_player:
		_bgm_player.play()


func play_sfx(kind: String, extra_db: float = 0.0, pitch: float = 1.0) -> void:
	if not audio_enabled:
		return
	if not _sfx_streams.has(kind):
		return
	if _sfx_players.is_empty():
		return
	var sfx := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	sfx.stream = _sfx_streams[kind]
	sfx.volume_db = float(SFX_BASE_DB.get(kind, -8.0)) + extra_db
	sfx.pitch_scale = maxf(0.3, pitch)
	sfx.play()


func _set_bgm_volume(target_db: float) -> void:
	if _bgm_player == null:
		return
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", target_db, 0.35)


func _on_audio_toggle_requested() -> void:
	audio_enabled = not audio_enabled
	_apply_audio_setting()
	_ui.set_audio_enabled(audio_enabled)
	play_sfx("ui")
	_save_progress()


# ---------------------------------------------------------------------------
# State transitions
# ---------------------------------------------------------------------------

func is_playing() -> bool:
	return state == State.PLAYING


func is_paused() -> bool:
	return state == State.PAUSED


func is_title() -> bool:
	return state == State.TITLE


func is_dying() -> bool:
	return state == State.DYING


func is_game_over() -> bool:
	return state == State.GAME_OVER


func _on_start_requested() -> void:
	if state == State.TITLE:
		start_game()


func _on_restart_requested() -> void:
	if state == State.PAUSED or state == State.GAME_OVER:
		start_game()


func _on_title_requested() -> void:
	if state == State.PAUSED or state == State.GAME_OVER:
		_show_title()


func _show_title() -> void:
	if get_tree().paused:
		get_tree().paused = false
	set_physics_process(false)
	state = State.TITLE
	_cleanup_world()
	_reset_shake()
	if _camera:
		_camera.offset = Vector2.ZERO
	_background.set_target_speed(38.0)
	_clouds.set_speed_multiplier(0.72)
	_ui.hide_pause()
	_ui.hide_game_over()
	_ui.hide_banner()
	_ui.show_title(best_score)
	_set_bgm_volume(-11.0)
	_start_bgm()


func start_game() -> void:
	if get_tree().paused:
		get_tree().paused = false
	set_physics_process(false)
	_cleanup_world()
	_reset_shake()
	if _camera:
		_camera.offset = Vector2.ZERO
	state = State.PLAYING
	score = 0
	lives = START_LIVES
	elapsed = 0.0
	wave = 1
	kills = 0
	new_record = false
	_plane_timer = 0.75
	_tank_timer = 6.5
	_pickup_timer = 7.5
	_death_timer = 0.0
	_ui.hide_pause()
	_ui.hide_game_over()
	_ui.hide_banner()
	_ui.hide_title()
	_ui.reset_hud_lives_cache()
	_ui.show_hud()
	_ui.update_hud(score, lives, 0.0)
	_spawn_player()
	_background.set_target_speed(62.0)
	_clouds.set_speed_multiplier(1.0)
	_set_bgm_volume(-12.0)
	_start_bgm()
	set_physics_process(true)
	_ui.show_banner("准备起飞", "拖动屏幕或使用方向键移动 · 自动开火", 1.1)
	play_sfx("start")


func pause_game() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	if player and is_instance_valid(player):
		player.reset_input()
	get_tree().paused = true
	set_physics_process(false)
	_reset_shake()
	if _camera:
		_camera.offset = Vector2.ZERO
	_ui.show_pause(score)
	_set_bgm_volume(-20.0)
	play_sfx("ui")


func resume_game() -> void:
	if state != State.PAUSED:
		return
	get_tree().paused = false
	state = State.PLAYING
	set_physics_process(true)
	_ui.hide_pause()
	if player and is_instance_valid(player):
		player.reset_input()
	_set_bgm_volume(-12.0)
	play_sfx("ui")


func _on_viewport_size_changed() -> void:
	_view_size = get_viewport_rect().size
	if _camera:
		_camera.position = _view_size * 0.5
		_camera.offset = Vector2.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_request()


func _handle_back_request() -> void:
	if state == State.PLAYING:
		pause_game()
	elif state == State.PAUSED:
		resume_game()
	elif state == State.GAME_OVER:
		_show_title()
	elif state == State.TITLE:
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode
	if key == KEY_ESCAPE or key == KEY_P:
		if state == State.PLAYING:
			pause_game()
		elif state == State.PAUSED:
			resume_game()
		elif state == State.GAME_OVER:
			_show_title()
		get_viewport().set_input_as_handled()
	elif (key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE):
		if state == State.TITLE:
			start_game()
			get_viewport().set_input_as_handled()
		elif state == State.GAME_OVER and key != KEY_SPACE:
			start_game()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Scene setup / teardown
# ---------------------------------------------------------------------------

func _cleanup_world() -> void:
	for group_name in ["enemies", "tanks", "enemy_bullets", "player_bullets", "pickups", "player"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node):
				continue
			node.remove_from_group(group_name)
			if node.has_method("deactivate"):
				node.deactivate()
			else:
				node.set_physics_process(false)
			node.queue_free()
	if player and is_instance_valid(player):
		player.queue_free()
	player = null
	if _effects:
		_effects.clear()


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.game = self
	var start_position := Vector2(_view_size.x * 0.5, _view_size.y - 188.0)
	player.position = start_position
	_entities.add_child(player)
	player.activate_at(start_position)
	player.fired.connect(_on_player_fired)


func _reset_shake() -> void:
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_strength = 0.0


func _shake(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time = maxf(_shake_time, duration)


func _update_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time = maxf(0.0, _shake_time - delta)
	if _camera == null:
		return
	if _shake_time > 0.0:
		var ratio := _shake_time / maxf(_shake_duration, 0.001)
		_camera.offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _shake_strength * ratio
	else:
		_camera.offset = Vector2.ZERO
		_shake_strength = 0.0
		_shake_duration = 0.0


# ---------------------------------------------------------------------------
# Game loop
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == State.PLAYING:
		elapsed += delta
		var new_wave := 1 + int(elapsed / WAVE_DURATION)
		if new_wave > wave:
			wave = new_wave
			_ui.show_banner("第 %d 波" % wave, "敌军增援抵达 · 保持机动", 1.0)
			play_sfx("start", -12.0, 0.9)
		_update_spawns(delta)
		_handle_collisions()
		_update_ui()
		_update_shake(delta)
	elif state == State.DYING:
		_death_timer -= delta
		_update_ui()
		_update_shake(delta)
		if _death_timer <= 0.0:
			_finish_game_over()


func _update_spawns(delta: float) -> void:
	_plane_timer -= delta
	if _plane_timer <= 0.0:
		_spawn_plane_wave()
		_plane_timer = _next_plane_interval()

	_tank_timer -= delta
	if _tank_timer <= 0.0:
		if _count_tanks() < TANK_LIMIT:
			_spawn_tank()
			_tank_timer = _next_tank_interval()
		else:
			_tank_timer = 1.2

	_pickup_timer -= delta
	if _pickup_timer <= 0.0:
		if _count_pickups() < 3:
			_spawn_pickup(_random_pickup_kind(), Vector2(_rng.randf_range(70.0, _view_size.x - 70.0), -40.0))
		_pickup_timer = _next_pickup_interval()


func _next_plane_interval() -> float:
	var base := maxf(0.52, 1.28 - float(wave - 1) * 0.085)
	return base * _rng.randf_range(0.88, 1.10)


func _next_tank_interval() -> float:
	var base := maxf(5.6, 9.6 - float(wave - 1) * 0.55)
	return base * _rng.randf_range(0.9, 1.1)


func _next_pickup_interval() -> float:
	var base := maxf(6.5, 10.8 - float(wave - 1) * 0.35)
	return base * _rng.randf_range(0.85, 1.15)


func _count_planes() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and not enemy.is_tank and not enemy.dead:
			count += 1
	return count


func _count_tanks() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("tanks"):
		if is_instance_valid(enemy) and not enemy.dead:
			count += 1
	return count


func _count_pickups() -> int:
	var count := 0
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pickup) and not pickup.dead:
			count += 1
	return count


func _spawn_plane_wave() -> void:
	var active_planes := _count_planes()
	if active_planes >= 16:
		return
	var count := 1
	if wave >= 2 and _rng.randf() < 0.35:
		count += 1
	if wave >= 4 and _rng.randf() < 0.16:
		count += 1
	count = mini(count, 16 - active_planes)
	if count <= 0:
		return
	var kind := "striker" if _rng.randf() < 0.28 else "scout"
	var base_x := _rng.randf_range(70.0, _view_size.x - 70.0)
	for i in count:
		var offset := (float(i) - float(count - 1) * 0.5) * 82.0
		var x := clampf(base_x + offset + _rng.randf_range(-16.0, 16.0), 46.0, _view_size.x - 46.0)
		_spawn_plane(kind, x)


func _spawn_plane(kind: String, x: float) -> void:
	var enemy := EnemyScript.new()
	enemy.configure(kind, self, wave, x, +60.0)
	enemy.defeated.connect(_on_enemy_defeated)
	_entities.add_child(enemy)


func _spawn_tank() -> void:
	var x := _rng.randf_range(90.0, _view_size.x - 90.0)
	var enemy := EnemyScript.new()
	enemy.configure("tank", self, wave, x, -64.0)
	enemy.defeated.connect(_on_enemy_defeated)
	_entities.add_child(enemy)


func _random_pickup_kind() -> String:
	var roll := _rng.randf()
	if roll < 0.28:
		return "life"
	if roll < 0.63:
		return "shield"
	return "bomb"


func _spawn_pickup(kind: String, at: Vector2) -> void:
	if _count_pickups() >= 4:
		return
	var pickup := PickupScript.new()
	var clamped_x := clampf(at.x, 48.0, _view_size.x - 48.0)
	var y := at.y if at.y > 0.0 else -40.0
	pickup.configure(kind, self, Vector2(clamped_x, y))
	pickup.collected.connect(_on_pickup_collected)
	_entities.add_child(pickup)


# ---------------------------------------------------------------------------
# Firing / spawning bullets
# ---------------------------------------------------------------------------

func _on_player_fired() -> void:
	play_sfx("shoot", _rng.randf_range(-1.5, 0.5), _rng.randf_range(0.96, 1.05))


func spawn_player_bullet(at: Vector2) -> void:
	var bullet := BulletScript.new()
	bullet.configure(self, at, Vector2(0.0, -PLAYER_BULLET_SPEED), TEX_PLAYER_BULLET, PLAYER_BULLET_RADIUS, 1, true, 2.0, 0.0, false)
	_entities.add_child(bullet)


func spawn_enemy_bullet(at: Vector2, direction: Vector2, speed: float, kind: String) -> void:
	if state != State.PLAYING:
		return
	if get_tree().get_nodes_in_group("enemy_bullets").size() >= 140:
		return
	var bullet := BulletScript.new()
	if kind == "shell":
		bullet.configure(self, at, direction.normalized() * speed, TEX_ENEMY_SHELL, 13.0, 1, false, 3.0, 0.6, true)
	else:
		bullet.configure(self, at, direction.normalized() * speed, TEX_ENEMY_STAR, 9.0, 1, false, 2.0, 2.8, false)
	_entities.add_child(bullet)


# ---------------------------------------------------------------------------
# Collisions
# ---------------------------------------------------------------------------

func _handle_collisions() -> void:
	if player == null or not is_instance_valid(player) or not player.active:
		return

	var enemies := get_tree().get_nodes_in_group("enemies")
	var player_bullets := get_tree().get_nodes_in_group("player_bullets")

	# Player bullets -> enemies
	for bullet in player_bullets:
		if not is_instance_valid(bullet) or bullet.dead:
			continue
		for enemy in enemies:
			if not is_instance_valid(enemy) or enemy.dead:
				continue
			var reach: float = bullet.radius + enemy.hit_radius
			if bullet.position.distance_squared_to(enemy.position) <= reach * reach:
				var hit_position: Vector2 = bullet.position
				bullet.consume()
				enemy.take_damage(bullet.damage, hit_position)
				break
		if state != State.PLAYING:
			return

	# Enemy bullets -> player (shielded / briefly invulnerable hits are consumed).
	var enemy_bullets := get_tree().get_nodes_in_group("enemy_bullets")
	for bullet in enemy_bullets:
		if state != State.PLAYING:
			return
		if player == null or not is_instance_valid(player) or not player.active:
			return
		if not is_instance_valid(bullet) or bullet.dead:
			continue
		var reach: float = bullet.radius + player.hit_radius
		if bullet.position.distance_squared_to(player.position) > reach * reach:
			continue
		if player.shield_time > 0.0:
			bullet.consume()
			_effects.spawn_shield_spark(bullet.position)
		elif player.invulnerability_time > 0.0:
			bullet.consume()
		else:
			bullet.consume()
			_damage_player()
			if state != State.PLAYING:
				return

	# Enemy hull -> player
	for enemy in enemies:
		if state != State.PLAYING:
			return
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		if player == null or not is_instance_valid(player) or not player.active:
			return
		var reach: float = enemy.body_radius + player.hit_radius
		if enemy.position.distance_squared_to(player.position) <= reach * reach:
			if player.shield_time > 0.0 or player.invulnerability_time > 0.0:
				continue
			_damage_player()

	# Pickups -> player
	var pickups := get_tree().get_nodes_in_group("pickups")
	for pickup in pickups:
		if player == null or not is_instance_valid(player) or not player.active:
			break
		if not is_instance_valid(pickup) or pickup.dead:
			continue
		var reach: float = pickup.radius + player.hit_radius
		if pickup.position.distance_squared_to(player.position) <= reach * reach:
			pickup.collect()


func _damage_player() -> void:
	if state != State.PLAYING or player == null or not is_instance_valid(player) or not player.active:
		return
	if not player.apply_hit():
		return
	lives = maxi(0, lives - 1)
	_effects.spawn_hit_spark(player.position, Color("#ffdca8"), true)
	_effects.spawn_particles(player.position, Color("#ff8e6e"), 12, 70.0, 260.0, 0.45, 4.0)
	_ui.flash_screen(Color(1.0, 0.25, 0.2, 0.36), 0.33)
	_ui.update_hud(score, lives, player.shield_time)
	_shake(12.0, 0.42)
	play_sfx("hurt")
	if lives <= 0:
		_begin_player_death()


func _begin_player_death() -> void:
	if state == State.DYING:
		return
	state = State.DYING
	_death_timer = 1.05
	_ui.hide_banner()
	if player and is_instance_valid(player):
		var death_position: Vector2 = player.position
		player.kill()
		_effects.spawn_explosion(death_position, 1.8)
		_effects.spawn_explosion(death_position + Vector2(-28.0, 22.0), 1.05, Color(1.0, 0.87, 0.7))
		_effects.spawn_explosion(death_position + Vector2(30.0, -16.0), 1.15)
		_effects.spawn_particles(death_position, Color("#ffd27a"), 28, 90.0, 380.0, 0.8, 5.0)
	_shake(20.0, 0.7)
	play_sfx("explode_big")
	play_sfx("hurt", -2.0, 0.8)


func _finish_game_over() -> void:
	if state == State.GAME_OVER:
		return
	state = State.GAME_OVER
	new_record = score > best_score
	if new_record:
		best_score = score
		_save_progress()
	get_tree().paused = true
	set_physics_process(false)
	_reset_shake()
	if _camera:
		_camera.offset = Vector2.ZERO
	_ui.hide_banner()
	_ui.show_game_over(score, best_score, new_record, elapsed, kills)
	_set_bgm_volume(-19.0)
	play_sfx("gameover")


# ---------------------------------------------------------------------------
# Enemy / pickup callbacks
# ---------------------------------------------------------------------------

func on_enemy_hit(enemy: Node, hit_position: Vector2) -> void:
	if enemy == null:
		return
	_effects.spawn_hit_spark(hit_position, Color("#ffe680"), false)
	play_sfx("hit", _rng.randf_range(-2.0, 1.0), _rng.randf_range(0.94, 1.08))
	if enemy.is_tank:
		_shake(2.5, 0.08)


func _on_enemy_defeated(enemy: Node, points: int) -> void:
	if state != State.PLAYING:
		return
	score += points
	kills += 1
	if enemy == null:
		return
	var explosion_position: Vector2 = enemy.position
	var big: bool = enemy.is_tank
	_effects.spawn_explosion(explosion_position, 1.55 if big else 0.92)
	if big:
		_effects.spawn_explosion(explosion_position + Vector2(_rng.randf_range(-20.0, 20.0), _rng.randf_range(-14.0, 14.0)), 0.95, Color(1.0, 0.86, 0.7))
		_shake(9.0, 0.3)
		play_sfx("explode_big")
	else:
		play_sfx("explode", _rng.randf_range(-2.0, 1.0), _rng.randf_range(0.92, 1.08))
	_effects.spawn_floating_text("+%d" % points, explosion_position + Vector2(0.0, -40.0), Color("#ffe27a"), 20 if big else 16)
	if not enemy.suppress_drop and _rng.randf() < enemy.drop_chance:
		_spawn_pickup(_random_pickup_kind(), explosion_position)
	_ui.update_hud(score, lives, player.shield_time if player and is_instance_valid(player) else 0.0)


func _on_pickup_collected(pickup: Node) -> void:
	if pickup == null or pickup.kind == "":
		return
	var kind: String = pickup.kind
	var at: Vector2 = pickup.global_position
	var color: Color = PICKUP_COLORS.get(kind, Color.WHITE)
	_effects.spawn_pickup_burst(at, color)
	match kind:
		"life":
			if lives < MAX_LIVES:
				lives += 1
				_effects.spawn_floating_text("生命 +1", at + Vector2(0.0, -46.0), Color("#ff9fb0"), 22)
			else:
				score += 500
				_effects.spawn_floating_text("生命已满  +500", at + Vector2(0.0, -46.0), Color("#ffe27a"), 20)
			play_sfx("pickup")
		"shield":
			if player and is_instance_valid(player):
				player.activate_shield()
			_effects.spawn_floating_text("护盾 3.0s", at + Vector2(0.0, -46.0), Color("#8eeeff"), 22)
			_ui.flash_screen(Color(0.25, 0.8, 1.0, 0.18), 0.28)
			play_sfx("shield")
		"bomb":
			_use_bomb()
		_:
			pass
	_ui.update_hud(score, lives, player.shield_time if player and is_instance_valid(player) else 0.0)


func _use_bomb() -> void:
	_ui.flash_screen(Color(1.0, 0.92, 0.65, 0.72), 0.5)
	_shake(18.0, 0.55)
	play_sfx("bomb")
	if player and is_instance_valid(player):
		_effects.spawn_floating_text("全屏轰炸！", player.position + Vector2(0.0, -92.0), Color("#ffd166"), 30)
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		enemy.suppress_drop = true
		enemy.take_damage(99999, enemy.position, true)
	var enemy_bullets := get_tree().get_nodes_in_group("enemy_bullets")
	for bullet in enemy_bullets:
		if not is_instance_valid(bullet) or bullet.dead:
			continue
		_effects.spawn_shield_spark(bullet.position)
		bullet.consume()


func _update_ui() -> void:
	var shield := 0.0
	if player and is_instance_valid(player) and player.active:
		shield = player.shield_time
	_ui.update_hud(score, lives, shield)

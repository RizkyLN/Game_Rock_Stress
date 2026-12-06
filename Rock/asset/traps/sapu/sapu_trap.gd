@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Jebakan Sapu Ajaib:
## 1. Menyamar (diam bersandar) di samping/tembok.
## 2. Saat Rock masuk dalam radius deteksi:
##    - Jika is_active = false: Sapu tetap diam biasa (hanya kamuflase/palsu untuk mengecoh player).
##    - Jika is_active = true: Sapu bangun (wake), mengejar Rock (chase), lalu memukul (attack).
## 3. Fitur is_active bisa diatur di Inspector atau dipicu via switch/trigger.
## 4. Pasang di world/objects (Y-Sort). Origin node = titik tanah (kaki sapu).

enum State { IDLE, WAKE, CHASE, ATTACK, RETURN, COOLDOWN }

const DIRS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const ANCHOR := Vector2(86, 123)
const LEAN_SIZE := Vector2(49, 96)
const LEAN_ANCHOR := Vector2(15, 78)
const LEAN_SPRITE_PATH := "res://Rock/asset/traps/sapu/sapu_lean_sprite.png"
const LEAN_WALL_SHADOW_PATH := "res://Rock/asset/traps/sapu/sapu_lean_shadow_wall.png"
const LEAN_GROUND_SHADOW_PATH := "res://Rock/asset/traps/sapu/sapu_lean_shadow_ground.png"
const HIT_START_FRAME := 12
const HIT_END_FRAME := 22
const SWING_SFX := "res://Rock/asset/audio/sfx/traps/root.ogg"

@export_group("Status & Perangkap")
## Jika false, sapu hanya diam sebagai pajangan/mengecoh player bahwa sapu ini aman.
## Jika true, sapu akan aktif bangun dan mengejar player saat didekati.
@export var is_active: bool = true
## Pakai pose & bayangan bersandar di tembok saat diam (idle)
@export var use_lean_pose: bool = true:
	set(v):
		use_lean_pose = v
		if is_node_ready() and state == State.IDLE:
			_set_lean_mode(use_lean_pose)

## Arah hadap awal saat menyamar bersandar di tembok ("E", "SE", "S", "SW", "W", "NW", "N", "NE")
@export_enum("E", "SE", "S", "SW", "W", "NW", "N", "NE") var initial_facing: String = "S":
	set(v):
		initial_facing = v
		current_facing = v
		if is_node_ready() and Engine.is_editor_hint():
			_play_anim("idle")

## Skala visual sapu (gambar aslinya 172x183)
@export var visual_scale: float = 0.5:
	set(v):
		visual_scale = v
		if is_node_ready():
			for n in [shadow_sprite, sprite, _lean_wall_shadow, _lean_ground_shadow, _lean_sprite]:
				if n:
					n.scale = Vector2(v, v)

@export_group("Gerakan & Jarak")
## Jarak Rock memicu sapu bangun (piksel)
@export var detect_radius: float = 140.0:
	set(v):
		detect_radius = v
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Jarak sapu mulai mengayunkan pukulan ke Rock (piksel)
@export var attack_radius: float = 38.0
## Kecepatan sapu saat mengejar Rock (piksel/detik)
@export var chase_speed: float = 120.0
## Jarak maksimal sapu mengejar dari posisi awal sebelum kembali (0 = tidak terbatas)
@export var max_leash_distance: float = 260.0
## Jeda sebelum sapu bisa menyerang lagi jika Rock berhasil menghindar (detik)
@export var attack_cooldown: float = 1.2

@export_group("Fisik")
## Jika true, sapu punya tubuh fisik yang menghalangi Rock berjalan menembus.
## Nonaktifkan jika sapu hanya kamuflase (is_active = false) dan tidak perlu memblokir.
@export var block_player: bool = true:
	set(v):
		block_player = v
		if is_node_ready() and body_collision_shape:
			body_collision_shape.set_deferred("disabled", not v)

@export_group("Debug")
@export var show_debug_radius: bool = false:
	set(v):
		show_debug_radius = v
		queue_redraw()

@onready var shadow_sprite: AnimatedSprite2D = $ShadowSprite
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D
@onready var hit_area: Area2D = $HitArea
@onready var hit_shape: CollisionShape2D = $HitArea/CollisionShape2D
@onready var body_collision: StaticBody2D = $BodyCollision
@onready var body_collision_shape: CollisionShape2D = $BodyCollision/CollisionShape2D

var state: State = State.IDLE
var current_facing: String = "S"
var home_position: Vector2
var _run_id: int = 0
var _cooldown_timer: float = 0.0
var _sfx_bus: StringName
var _lean_wall_shadow: Sprite2D
var _lean_ground_shadow: Sprite2D
var _lean_sprite: Sprite2D


func _ready() -> void:
	current_facing = initial_facing
	_build_sprites()
	_setup_collision()
	if Engine.is_editor_hint():
		_play_anim("idle")
		_set_lean_mode(use_lean_pose)
		return

	setup_trap()
	home_position = global_position
	_sfx_bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	reset_trap()


func _build_sprites() -> void:
	var offset_vec := Vector2(SapuFrames.FRAME.x * 0.5 - ANCHOR.x, SapuFrames.FRAME.y * 0.5 - ANCHOR.y)

	shadow_sprite.sprite_frames = SapuFrames.build("shadow")
	shadow_sprite.centered = true
	shadow_sprite.offset = offset_vec
	shadow_sprite.scale = Vector2(visual_scale, visual_scale)
	shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	sprite.sprite_frames = SapuFrames.build("sprite")
	sprite.centered = true
	sprite.offset = offset_vec
	sprite.scale = Vector2(visual_scale, visual_scale)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	sprite.frame_changed.connect(_on_sprite_frame_changed)

	# Sprite & bayangan khusus saat bersandar di tembok (idle)
	# Pakai node yang sudah ada di scene (LeanShadowWall / LeanShadowGround) kalau ada
	var lean_offset := Vector2(LEAN_SIZE.x * 0.5 - LEAN_ANCHOR.x, LEAN_SIZE.y * 0.5 - LEAN_ANCHOR.y)
	_lean_wall_shadow = get_node_or_null("LeanShadowWall") as Sprite2D
	if _lean_wall_shadow == null:
		_lean_wall_shadow = _make_lean_sprite("LeanShadowWall", LEAN_WALL_SHADOW_PATH, lean_offset)
		add_child(_lean_wall_shadow)

	_lean_ground_shadow = get_node_or_null("LeanShadowGround") as Sprite2D
	if _lean_ground_shadow == null:
		_lean_ground_shadow = _make_lean_sprite("LeanShadowGround", LEAN_GROUND_SHADOW_PATH, lean_offset)
		add_child(_lean_ground_shadow)

	_lean_sprite = get_node_or_null("LeanSprite") as Sprite2D
	if _lean_sprite == null:
		_lean_sprite = _make_lean_sprite("LeanSprite", LEAN_SPRITE_PATH, lean_offset)
		add_child(_lean_sprite)


func _make_lean_sprite(node_name: String, path: String, offset_vec: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = node_name
	if ResourceLoader.exists(path):
		s.texture = load(path) as Texture2D
	s.centered = true
	s.offset = offset_vec
	s.scale = Vector2(visual_scale, visual_scale)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.visible = false
	return s


func _set_lean_mode(leaning: bool) -> void:
	var show_lean := leaning and use_lean_pose and _lean_sprite != null and _lean_sprite.texture != null
	if _lean_wall_shadow:
		_lean_wall_shadow.visible = show_lean
	if _lean_ground_shadow:
		_lean_ground_shadow.visible = show_lean
	if _lean_sprite:
		_lean_sprite.visible = show_lean
	if shadow_sprite:
		shadow_sprite.visible = not show_lean
	if sprite:
		sprite.visible = not show_lean


func _sync_detect_shape() -> void:
	if detection_shape == null:
		return
	if detection_shape.shape == null:
		var circle := CircleShape2D.new()
		circle.resource_local_to_scene = true
		detection_shape.shape = circle
	if detection_shape.shape is CircleShape2D:
		(detection_shape.shape as CircleShape2D).radius = detect_radius


func _setup_collision() -> void:
	_sync_detect_shape()

	if hit_shape.shape == null:
		var hit_circle := CircleShape2D.new()
		hit_circle.radius = attack_radius
		hit_shape.shape = hit_circle

	if body_collision_shape:
		body_collision_shape.disabled = not block_player


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

	match state:
		State.IDLE:
			if is_active and _can_detect_player():
				_wake_up()

		State.CHASE:
			if not is_instance_valid(player) or not can_hit(player):
				_return_home()
				return

			var to_player := player.global_position - global_position

			# Batas kejar maksimal agar sapu tidak mengejar selamanya
			if max_leash_distance > 0.0 and global_position.distance_to(home_position) > max_leash_distance:
				_return_home()
				return

			if _cooldown_timer <= 0.0 and _get_hittable_player() != null:
				_start_attack()
			else:
				var dir := to_player.normalized()
				global_position += dir * chase_speed * delta
				_update_facing(dir)
				_play_anim("chase")

		State.ATTACK:
			# Mengecek apakah Rock berada dalam jangkauan pukulan saat frame aktif
			if sprite.frame >= HIT_START_FRAME and sprite.frame <= HIT_END_FRAME:
				var target := _get_hittable_player()
				if target:
					target.die(global_position)
					return

		State.RETURN:
			var to_home := home_position - global_position
			var dist := to_home.length()
			if dist <= 4.0:
				global_position = home_position
				current_facing = initial_facing
				_play_anim("idle")
				_set_lean_mode(true)
				state = State.IDLE
			else:
				var dir := to_home.normalized()
				global_position += dir * (chase_speed * 0.8) * delta
				_update_facing(dir)
				_play_anim("chase")


func _get_hittable_player() -> Node2D:
	for body in hit_area.get_overlapping_bodies():
		if can_hit(body):
			return body as Node2D
	return null


func _can_detect_player() -> bool:
	if not is_instance_valid(player) or not can_hit(player):
		return false
	return global_position.distance_to(player.global_position) <= detect_radius


func _wake_up() -> void:
	_run_id += 1
	var id := _run_id
	state = State.WAKE
	_set_lean_mode(false)

	if is_instance_valid(player):
		_update_facing((player.global_position - global_position).normalized())
	_play_anim("wake")

	await sprite.animation_finished
	if id != _run_id:
		return

	state = State.CHASE


func _start_attack() -> void:
	_run_id += 1
	var id := _run_id
	state = State.ATTACK

	if is_instance_valid(player):
		_update_facing((player.global_position - global_position).normalized())
	_play_anim("attack")
	_play_swing_sfx()

	await sprite.animation_finished
	if id != _run_id:
		return

	_cooldown_timer = attack_cooldown
	# Setelah memukul, jika Rock masih dalam jangkauan dan hidup, kejar lagi; jika tidak, kembali
	if is_instance_valid(player) and can_hit(player) and global_position.distance_to(player.global_position) <= detect_radius:
		state = State.CHASE
	else:
		_return_home()


func _return_home() -> void:
	state = State.RETURN


func _update_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.001:
		return
	var angle := wrapf(dir.angle(), 0.0, TAU)
	var octant := int(round(angle / (TAU / 8.0))) % 8
	current_facing = DIRS[octant]


func _play_anim(anim_base: String) -> void:
	var full_name := "%s_%s" % [anim_base, current_facing]
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(full_name):
		if sprite.animation != full_name or not sprite.is_playing():
			sprite.play(full_name)
		if shadow_sprite.sprite_frames and shadow_sprite.sprite_frames.has_animation(full_name):
			shadow_sprite.play(full_name)


func _on_sprite_frame_changed() -> void:
	if shadow_sprite.visible and shadow_sprite.animation == sprite.animation:
		shadow_sprite.frame = sprite.frame


func _play_swing_sfx() -> void:
	if not ResourceLoader.exists(SWING_SFX):
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = load(SWING_SFX) as AudioStream
	p.bus = _sfx_bus
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	add_child(p)
	if p.is_inside_tree():
		p.play()


## Reset saat Rock mati dan respawn di checkpoint
func reset_trap() -> void:
	_run_id += 1
	state = State.IDLE
	_cooldown_timer = 0.0
	global_position = home_position
	current_facing = initial_facing
	_play_anim("idle")
	_set_lean_mode(true)


## Method publik untuk mengaktifkan/menonaktifkan jebakan dari trigger lain
func set_trap_active(active: bool) -> void:
	is_active = active
	if not is_active and state != State.IDLE:
		reset_trap()


func _draw() -> void:
	if not show_debug_radius:
		return
	draw_circle(Vector2.ZERO, detect_radius, Color(1, 0.2, 0.2, 0.12))
	draw_arc(Vector2.ZERO, detect_radius, 0.0, TAU, 64, Color(1, 0.2, 0.2, 0.6), 1.0)
	draw_circle(Vector2.ZERO, attack_radius, Color(1, 0.8, 0.2, 0.2))
	draw_arc(Vector2.ZERO, attack_radius, 0.0, TAU, 32, Color(1, 0.8, 0.2, 0.8), 1.0)

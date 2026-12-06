@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Jebakan Sapu Pendorong (seret satu arah):
## 1. Menyamar (diam bersandar) di tempat atau di dekat tembok/pohon.
## 2. Saat Rock masuk dalam radius deteksi:
##    - Sapu bangun (jika wake_before_sweep = true), lalu meluncur lurus ke satu arah (push_direction)
##      sejauh push_distance. Pemain masih bisa menghindar ke samping jika cepat!
##    - Jika sapu menyentuh Rock saat meluncur, Rock ikut terseret menempel bersama sapu.
##    - Secara default (ignore_walls = true), Rock yang terseret bisa menembus collision wall_layer.

enum State { IDLE, WAKE, SWEEP, RETURN, DONE }

const DIRS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const DIR_VECTORS := {
	"E": Vector2(1, 0),
	"SE": Vector2(1, 1),
	"S": Vector2(0, 1),
	"SW": Vector2(-1, 1),
	"W": Vector2(-1, 0),
	"NW": Vector2(-1, -1),
	"N": Vector2(0, -1),
	"NE": Vector2(1, -1),
}
const ANCHOR := Vector2(86, 123)
const LEAN_SIZE := Vector2(49, 96)
const LEAN_ANCHOR := Vector2(15, 78)
const LEAN_SPRITE_PATH := "res://Rock/asset/traps/sapu/sapu_lean_sprite.png"
const LEAN_WALL_SHADOW_PATH := "res://Rock/asset/traps/sapu/sapu_lean_shadow_wall.png"
const LEAN_GROUND_SHADOW_PATH := "res://Rock/asset/traps/sapu/sapu_lean_shadow_ground.png"
const SWING_SFX := "res://Rock/asset/audio/sfx/traps/root.ogg"

@export_group("Status & Perangkap")
## Jika false, sapu hanya diam sebagai kamuflase.
@export var is_active: bool = true
## Pakai pose & bayangan bersandar saat diam (idle)
@export var use_lean_pose: bool = true:
	set(v):
		use_lean_pose = v
		if is_node_ready() and state == State.IDLE:
			_set_lean_mode(use_lean_pose)
## Jika true, sapu bangun sebentar sebelum meluncur (memberi kesempatan player menghindar).
@export var wake_before_sweep: bool = true
## Jika true, sapu hanya meluncur 1x lalu berhenti di ujung sampai Rock respawn.
@export var one_shot: bool = false

## Arah hadap awal saat menyamar ("E", "SE", "S", "SW", "W", "NW", "N", "NE")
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

@export_group("Dorongan")
## Satu arah tetap ke mana sapu meluncur dan menyeret Rock
@export_enum("E", "SE", "S", "SW", "W", "NW", "N", "NE") var push_direction: String = "W":
	set(v):
		push_direction = v
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Kecepatan sapu meluncur & menyeret Rock (piksel/detik)
@export var push_speed: float = 320.0
## Jarak tempuh sapu meluncur dari posisi awal (piksel)
@export var push_distance: float = 260.0:
	set(v):
		push_distance = v
		queue_redraw()
## Kecepatan sapu kembali ke posisi awal setelah selesai mendorong (piksel/detik)
@export var return_speed: float = 160.0
## Jika true, Rock yang terseret bisa menembus collision wall_layer
@export var ignore_walls: bool = true
## Panjang kotak deteksi lurus ke depan sesuai arah dorongan (piksel)
@export var detect_length: float = 160.0:
	set(v):
		detect_length = maxf(1.0, v)
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Lebar kotak deteksi tegak lurus arah dorongan (piksel)
@export var detect_width: float = 48.0:
	set(v):
		detect_width = maxf(1.0, v)
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Geser posisi kotak deteksi maju (+) atau mundur (-) searah dorongan (piksel)
@export var detect_offset: float = 0.0:
	set(v):
		detect_offset = v
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Jeda di ujung lintasan sebelum sapu kembali ke posisi awal (detik)
@export var push_cooldown: float = 0.6

@export_group("Fisik")
## Jika true, sapu punya tubuh fisik saat diam (dinonaktifkan sementara saat meluncur agar seretan mulus).
@export var block_player: bool = true:
	set(v):
		block_player = v
		if is_node_ready():
			_update_body_collision()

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
var _traveled: float = 0.0
var _dragged_player: Node2D = null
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
		queue_redraw()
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
	shadow_sprite.modulate = Color(1, 1, 1, 0.78431374)

	sprite.sprite_frames = SapuFrames.build("sprite")
	sprite.centered = true
	shadow_sprite.offset = offset_vec
	sprite.offset = offset_vec
	sprite.scale = Vector2(visual_scale, visual_scale)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if not sprite.frame_changed.is_connected(_on_sprite_frame_changed):
		sprite.frame_changed.connect(_on_sprite_frame_changed)

	var lean_offset := Vector2(LEAN_SIZE.x * 0.5 - LEAN_ANCHOR.x, LEAN_SIZE.y * 0.5 - LEAN_ANCHOR.y)
	_lean_wall_shadow = get_node_or_null("LeanShadowWall") as Sprite2D
	if _lean_wall_shadow == null:
		_lean_wall_shadow = _make_lean_sprite("LeanShadowWall", LEAN_WALL_SHADOW_PATH, lean_offset)
		_lean_wall_shadow.modulate = Color(1, 1, 1, 0.78431374)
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
	if detection_area == null or detection_shape == null:
		return
	if not (detection_shape.shape is RectangleShape2D):
		var rect := RectangleShape2D.new()
		rect.resource_local_to_scene = true
		detection_shape.shape = rect
	(detection_shape.shape as RectangleShape2D).size = Vector2(detect_length, detect_width)
	detection_area.rotation = _get_push_vector().angle()
	detection_shape.position = Vector2(detect_length * 0.5 + detect_offset, 0.0)


func _setup_collision() -> void:
	_sync_detect_shape()
	if hit_shape and hit_shape.shape == null:
		var hit_circle := CircleShape2D.new()
		hit_circle.radius = 28.0
		hit_shape.shape = hit_circle
	_update_body_collision()


func _update_body_collision() -> void:
	if body_collision_shape == null:
		return
	var active_body := block_player and state != State.SWEEP and state != State.RETURN
	body_collision_shape.set_deferred("disabled", not active_body)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	match state:
		State.IDLE:
			if is_active and _can_detect_player():
				_start_sweep_sequence()

		State.SWEEP:
			var dir := _get_push_vector()
			var remaining := maxf(0.0, push_distance - _traveled)
			var step_len := minf(push_speed * delta, remaining)
			var step := dir * step_len

			global_position += step
			_traveled += step_len

			# Tangkap Rock jika masuk ke HitArea saat sapu meluncur (bisa dihindari jika menghindar)
			if _dragged_player == null:
				var target := _get_hittable_player()
				if target and target.has_method("start_drag"):
					_dragged_player = target
					_dragged_player.start_drag(ignore_walls)

			# Seret Rock mengikuti gerakan sapu
			if is_instance_valid(_dragged_player):
				if can_hit(_dragged_player) and _dragged_player.has_method("drag_move"):
					_dragged_player.drag_move(step)
				else:
					_release_dragged_player()

			if _traveled >= push_distance:
				_finish_sweep()

		State.RETURN:
			var to_home := home_position - global_position
			var dist := to_home.length()
			if dist <= 4.0:
				global_position = home_position
				current_facing = initial_facing
				_play_anim("idle")
				_set_lean_mode(true)
				state = State.IDLE
				_update_body_collision()
			else:
				var dir := to_home.normalized()
				global_position += dir * return_speed * delta
				_update_facing(dir)
				_play_anim("chase")


func _get_push_vector() -> Vector2:
	return (DIR_VECTORS.get(push_direction, Vector2.LEFT) as Vector2).normalized()


func _get_hittable_player() -> Node2D:
	for body in hit_area.get_overlapping_bodies():
		if can_hit(body):
			return body as Node2D
	return null


func _can_detect_player() -> bool:
	for body in detection_area.get_overlapping_bodies():
		if can_hit(body):
			return true
	return false


func _start_sweep_sequence() -> void:
	_run_id += 1
	var id := _run_id
	_traveled = 0.0
	_release_dragged_player()
	_set_lean_mode(false)
	current_facing = push_direction

	if wake_before_sweep:
		state = State.WAKE
		_update_body_collision()
		_play_anim("wake")
		await sprite.animation_finished
		if id != _run_id:
			return

	state = State.SWEEP
	_update_body_collision()
	_play_anim("chase")
	_play_swing_sfx()


func _finish_sweep() -> void:
	_run_id += 1
	var id := _run_id
	_release_dragged_player()

	if one_shot:
		state = State.DONE
		_play_anim("idle")
		_update_body_collision()
		return

	state = State.DONE
	_play_anim("idle")
	_update_body_collision()
	await get_tree().create_timer(push_cooldown).timeout
	if id != _run_id:
		return
	state = State.RETURN
	_update_body_collision()


func _release_dragged_player() -> void:
	if is_instance_valid(_dragged_player) and _dragged_player.has_method("stop_drag"):
		_dragged_player.stop_drag()
	_dragged_player = null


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
	_release_dragged_player()
	_traveled = 0.0
	state = State.IDLE
	global_position = home_position
	current_facing = initial_facing
	_play_anim("idle")
	_set_lean_mode(true)
	_update_body_collision()


## Method publik untuk mengaktifkan/menonaktifkan jebakan dari trigger lain
func set_trap_active(active: bool) -> void:
	is_active = active
	if not is_active and state != State.IDLE:
		reset_trap()


func _draw() -> void:
	if not Engine.is_editor_hint() and not show_debug_radius:
		return
	# Gambar jalur & panah arah dorongan (cyan) sepanjang push_distance di editor
	var dir := _get_push_vector()
	var end_pt := dir * push_distance
	var col := Color(0.1, 0.85, 1.0, 0.85)
	draw_line(Vector2.ZERO, end_pt, col, 1.5)
	var perp := Vector2(-dir.y, dir.x)
	draw_line(end_pt, end_pt - dir * 10.0 + perp * 6.0, col, 2.0)
	draw_line(end_pt, end_pt - dir * 10.0 - perp * 6.0, col, 2.0)

	if show_debug_radius:
		draw_set_transform(Vector2.ZERO, dir.angle(), Vector2.ONE)
		var rect := Rect2(detect_offset, -detect_width * 0.5, detect_length, detect_width)
		draw_rect(rect, Color(0.1, 0.85, 1.0, 0.12), true)
		draw_rect(rect, Color(0.1, 0.85, 1.0, 0.7), false, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

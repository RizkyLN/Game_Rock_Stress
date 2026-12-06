@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Kotak pos 8 arah: menoleh ke Rock, menunjukkan tanda peringatan, lalu menembak pesawat kertas.
## Pasang di world/objects (Y-Sort). Origin node = dasar tiang.
## Scene: Node2D (script ini) -> AnimatedSprite2D

const FRAME := Vector2(64, 64)
const PIVOT := Vector2(32, 56)                  # dasar tiang
const MAILBOX_OPEN_SFX  := "res://Rock/asset/audio/sfx/traps/mailbox_turret/mailbox_open.ogg"
const MAILBOX_SHOOT_SFX := "res://Rock/asset/audio/sfx/traps/mailbox_turret/mailbox_shoot.ogg"
# Urutan baris spritesheet = sudut 0,45,90,...,315 derajat (0 = kanan, searah jarum jam)
const DIRS := ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
const MUZZLE := {                               # titik keluar peluru di dalam frame 64x64
	"right": Vector2(47.1, 34.8), "down_right": Vector2(42.7, 43.0),
	"down": Vector2(32.0, 46.4),  "down_left": Vector2(21.3, 43.0),
	"left": Vector2(16.9, 34.8),  "up_left": Vector2(21.3, 26.6),
	"up": Vector2(32.0, 23.2),    "up_right": Vector2(42.7, 26.6),
}

## mailbox8_spritesheet.png
@export var sheet: Texture2D
## Scene pesawat kertas (paper_plane.tscn)
@export var projectile_scene: PackedScene
## Jarak Rock memicu kotak pos (piksel)
@export var detect_range: float = 240.0:
	set(v):
		detect_range = v
		if is_node_ready():
			_sync_detect_shape()
		queue_redraw()
## Jeda antar tembakan (detik)
@export var cooldown: float = 2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var open_volume_db: float = -3.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var shoot_volume_db: float = 0.0
## Tampilkan lingkaran jarak deteksi berwarna merah (untuk pengujian)
@export var show_detect_range: bool = false:
	set(v):
		show_detect_range = v
		queue_redraw()
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_shape: CollisionShape2D = get_node_or_null("DetectionArea/CollisionShape2D")

var facing := "down"
var busy := false
var cd := 0.0
var _run_id := 0
var _sfx_bus: StringName


func _ready() -> void:
	_sync_detect_shape()
	sprite.centered = false
	sprite.offset = -PIVOT
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet:
		sprite.sprite_frames = _build_frames()
	if Engine.is_editor_hint():
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("down_idle"):
			sprite.play("down_idle")
		return
	setup_trap()
	_sfx_bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	reset_trap()


func _sync_detect_shape() -> void:
	if detection_shape and detection_shape.shape is CircleShape2D:
		(detection_shape.shape as CircleShape2D).radius = detect_range


func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for r in DIRS.size():
		var d: String = DIRS[r]
		_add_anim(sf, d + "_idle", r, [0], 1.0, true)
		_add_anim(sf, d + "_tell", r, [1, 2, 3], 7.5, false)    # pintu terbuka, kertas menyembul
		_add_anim(sf, d + "_fire", r, [4, 5, 6], 11.0, false)   # tembak, hentakan, tutup
	return sf


func _add_anim(sf: SpriteFrames, anim: String, row: int, cols: Array, fps: float, loop: bool) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for c in cols:
		var t := AtlasTexture.new()
		t.atlas = sheet
		t.region = Rect2(c * FRAME.x, row * FRAME.y, FRAME.x, FRAME.y)
		sf.add_frame(anim, t)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	cd = maxf(0.0, cd - delta)
	if player == null or busy or cd > 0.0:
		return
	if not can_hit(player):
		return
	if (player.global_position - global_position).length() <= detect_range:
		_shoot()


func _facing_for(v: Vector2) -> String:
	var a := wrapf(v.angle(), 0.0, TAU)               # 0..2PI, 0 = kanan
	return DIRS[int(round(a / (TAU / 8.0))) % 8]


func _shoot() -> void:
	if projectile_scene == null:
		push_warning("%s: projectile_scene belum diisi" % name)
		return
	_run_id += 1
	var id := _run_id
	busy = true
	facing = _facing_for(player.global_position - global_position)   # kotak pos menoleh
	sprite.play(facing + "_tell")
	_play_sfx_2d(MAILBOX_OPEN_SFX, open_volume_db)
	await sprite.animation_finished
	if id != _run_id:
		return                                          # Rock respawn saat peringatan, batal

	var muzzle_world: Vector2 = global_position + MUZZLE[facing] - PIVOT
	var dir := (player.global_position - muzzle_world).normalized()  # bidik saat menembak
	sprite.play(facing + "_fire")
	_play_sfx_2d(MAILBOX_SHOOT_SFX, shoot_volume_db)
	var p := projectile_scene.instantiate()
	p.direction = dir                                  # set sebelum add_child
	get_parent().add_child(p)
	p.global_position = muzzle_world

	await sprite.animation_finished
	if id != _run_id:
		return
	sprite.play(facing + "_idle")
	cd = cooldown
	busy = false


# Dipanggil saat Rock muncul lagi di checkpoint
func reset_trap() -> void:
	_run_id += 1                   # batalkan tembakan yang sedang berjalan
	busy = false
	cd = 0.0
	sprite.play(facing + "_idle")

# Hanya untuk pengujian: gambar lingkaran jarak deteksi
func _draw() -> void:
	if not show_detect_range:
		return
	draw_circle(Vector2.ZERO, detect_range, Color(1, 0, 0, 0.12))
	draw_arc(Vector2.ZERO, detect_range, 0.0, TAU, 96, Color(1, 0, 0, 0.7), 1.0)


func _play_sfx_2d(path: String, vol_db: float = 0.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var s := AudioStreamPlayer2D.new()
	s.stream = load(path) as AudioStream
	s.bus = _sfx_bus
	s.volume_db = vol_db
	s.global_position = global_position
	s.finished.connect(s.queue_free)
	add_child(s)
	if s.is_inside_tree():
		s.play()

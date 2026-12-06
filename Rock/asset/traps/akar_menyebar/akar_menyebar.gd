@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Akar menyebar: tersembunyi sampai Rock mendekat. Lalu akar besar menyebar ke arah Rock
## (arah dikunci saat dipicu), berhenti di posisi akhir, dan tetap mematikan.
## Sekali pakai: baru tersembunyi lagi dan siap dipicu ulang setelah Rock mati dan respawn.
## Pasang di world/ground (lantai, tergambar di bawah Rock). Origin node = pangkal akar.
##
## Area mematikan memakai peta piksel (akar_menyebar_mask.gd), bukan kotak, karena
## akarnya tipis dan bercabang. Aktifkan "Show Hit Cells" di Inspector untuk melihatnya.

enum State { ARMED, SPREADING, SPREAD_DONE }

const Mask := preload("res://Rock/asset/traps/akar_menyebar/akar_menyebar_mask.gd")
const SPREAD_SFX_PATH := "res://Rock/asset/audio/sfx/traps/root_spread.ogg"

const ORIGIN := Vector2(5, 94)   # pangkal akar di dalam frame 384 x 192
const CELL := 8                  # ukuran sel peta (piksel)
const COLS := 48
const ROWS := 24
const BASE_FPS := 6.0            # kecepatan animasi "spread" di SpriteFrames
const HIT_START_FRAME := 2       # frame 0-1 hanya peringatan, belum mematikan


## Layer fisik penghalang akar yang diam. Samakan dengan layer yang dicek mask Rock.
@export_flags_2d_physics var solid_layer: int = 1
var _solid: StaticBody2D
## Jarak Rock memicu jebakan (piksel)
@export var detect_radius: float = 160.0:
	set(v):
		detect_radius = v
		if is_node_ready():
			_sync_detect_shape()
## Lama tiap frame (detik). 16 frame, jadi total sekitar 2,4 detik. Frame 0-3 = peringatan.
@export var frame_duration: float = 0.15
## Seberapa lebar tubuh Rock dihitung saat menyentuh akar (piksel). Kecilkan agar lebih mudah.
@export var hit_tolerance: float = 4.0
## Mematikan saat akar sedang menyebar?
@export var lethal_while_spreading: bool = true
## Mematikan setelah akar selesai menyebar dan diam? Matikan untuk akar yang hanya menakut-nakuti.
@export var lethal_when_settled: bool = true
## Mulai putar SFX dari detik ke-berapa (berguna jika awal file audio ada jeda)
@export var sfx_start_offset: float = 0.0
## Jika aktif, kecepatan SFX disesuaikan otomatis agar pas dengan durasi animasi
@export var sync_sfx_pitch: bool = false
## Lama fade-out SFX saat animasi selesai (detik)
@export var sfx_fade_out: float = 0.15
## Volume SFX akar menyebar (dB)
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var spread_volume_db: float = 0.0
## Tampilkan sel mematikan berwarna merah (untuk pengujian)
@export var show_hit_cells: bool = false:
	set(v):
		show_hit_cells = v
		queue_redraw()

@onready var pivot: Node2D = $Pivot
@onready var sprite: AnimatedSprite2D = $Pivot/Sprite
@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D

var state: State = State.ARMED
var _run_id := 0
var _spread_sfx: AudioStreamPlayer2D
var _sfx_tween: Tween


func _ready() -> void:
	_sync_detect_shape()
	if Engine.is_editor_hint():
		return
	setup_trap()
	sprite.frame_changed.connect(queue_redraw)
	_build_audio()
	reset_trap()


func _sync_detect_shape() -> void:
	if detection_shape and detection_shape.shape is CircleShape2D:
		(detection_shape.shape as CircleShape2D).radius = detect_radius


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match state:
		State.ARMED:
			# Menunggu: sebar kalau Rock ada di dalam jangkauan
			for body in detection_area.get_overlapping_bodies():
				if can_hit(body):
					_start_spread()
					return
		State.SPREADING, State.SPREAD_DONE:
			if _is_lethal() and sprite.frame >= HIT_START_FRAME and player and can_hit(player) and _root_touches_player():
				player.die(global_position)


func _start_spread() -> void:
	_run_id += 1
	var id := _run_id
	state = State.SPREADING
	queue_redraw()

	var angle := (player.global_position - global_position).angle()
	pivot.rotation = angle
	sprite.scale.y = -1.0 if absf(angle) > PI / 2.0 else 1.0

	sprite.visible = true
	sprite.speed_scale = (1.0 / frame_duration) / BASE_FPS
	_play_spread_sfx()
	sprite.play("spread")
	await sprite.animation_finished
	if id != _run_id:
		return
	_stop_spread_sfx()
	state = State.SPREAD_DONE
	if not lethal_when_settled:
		_build_solid.call_deferred()   # akar diam jadi penghalang

func _build_solid() -> void:
	_clear_solid()
	_solid = StaticBody2D.new()
	_solid.collision_layer = solid_layer
	_solid.collision_mask = 0
	pivot.add_child(_solid)

	var flip := sprite.scale.y < 0.0
	var rows: Array = Mask.FRAMES[Mask.FRAMES.size() - 1]   # frame terakhir
	for cy in ROWS:
		var cx := 0
		while cx < COLS:
			if rows[cy][cx] != "#":
				cx += 1
				continue
			var start := cx
			while cx < COLS and rows[cy][cx] == "#":   # gabung sel berurutan jadi satu kotak
				cx += 1
			var w := (cx - start) * CELL
			var x0 := start * CELL - ORIGIN.x
			var y0 := cy * CELL - ORIGIN.y
			if flip:
				y0 = -(y0 + CELL)                       # samakan dengan sprite yang dibalik
			var shape := RectangleShape2D.new()
			shape.size = Vector2(w, CELL)
			var cs := CollisionShape2D.new()
			cs.shape = shape
			cs.position = Vector2(x0 + w * 0.5, y0 + CELL * 0.5)
			_solid.add_child(cs)

func _clear_solid() -> void:
	if is_instance_valid(_solid):
		_solid.queue_free()
	_solid = null
	
# Dipanggil saat Rock muncul lagi di checkpoint
func reset_trap() -> void:
	_clear_solid()
	_run_id += 1                   # batalkan penyebaran yang sedang berjalan
	if _sfx_tween:
		_sfx_tween.kill()
	if _spread_sfx and _spread_sfx.playing:
		_spread_sfx.stop()
	if _spread_sfx:
		_spread_sfx.volume_db = spread_volume_db
	state = State.ARMED
	sprite.stop()
	sprite.animation = &"spread"
	sprite.frame = 0
	sprite.visible = false
	sprite.speed_scale = 1.0
	pivot.rotation = 0.0
	sprite.scale.y = 1.0
	queue_redraw()


# Rock kena akar kalau titik tengah tubuhnya, atau salah satu dari 4 titik di sekitarnya
# (sejauh hit_tolerance), jatuh di sel yang berisi akar pada frame saat ini
func _root_touches_player() -> bool:
	var c := player.global_position
	var r := hit_tolerance
	for offset in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if _cell_has_root(c + offset):
			return true
	return false


func _cell_has_root(world_pos: Vector2) -> bool:
	var p := pivot.to_local(world_pos)
	if sprite.scale.y < 0.0:
		p.y = -p.y                 # samakan dengan sprite yang dibalik vertikal
	var cx := int(floorf((p.x + ORIGIN.x) / CELL))
	var cy := int(floorf((p.y + ORIGIN.y) / CELL))
	if cx < 0 or cx >= COLS or cy < 0 or cy >= ROWS:
		return false
	var rows: Array = Mask.FRAMES[clampi(sprite.frame, 0, 15)]
	return rows[cy][cx] == "#"

# Hanya untuk pengujian: gambar sel mematikan frame saat ini
# Apakah akar sedang mematikan, sesuai tahap dan pilihan di Inspector
func _is_lethal() -> bool:
	return lethal_while_spreading if state == State.SPREADING else lethal_when_settled

func _draw() -> void:
	if not show_hit_cells or state == State.ARMED or not _is_lethal():
		return
	draw_set_transform(Vector2.ZERO, pivot.rotation, Vector2(1.0, sprite.scale.y))
	var rows: Array = Mask.FRAMES[clampi(sprite.frame, 0, 15)]
	for cy in ROWS:
		for cx in COLS:
			if rows[cy][cx] == "#":
				draw_rect(Rect2(cx * CELL - ORIGIN.x, cy * CELL - ORIGIN.y, CELL, CELL), Color(1, 0, 0, 0.4))


func _build_audio() -> void:
	_spread_sfx = AudioStreamPlayer2D.new()
	_spread_sfx.name = "SpreadSfx"
	_spread_sfx.stream = load(SPREAD_SFX_PATH) as AudioStream
	_spread_sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	_spread_sfx.volume_db = spread_volume_db
	add_child(_spread_sfx)


func _play_spread_sfx() -> void:
	if _spread_sfx == null or _spread_sfx.stream == null or not _spread_sfx.is_inside_tree():
		return
	if _sfx_tween:
		_sfx_tween.kill()
	_spread_sfx.volume_db = spread_volume_db
	if sync_sfx_pitch:
		var frame_count := float(sprite.sprite_frames.get_frame_count("spread"))
		var anim_duration := maxf(frame_count * frame_duration, 0.1)
		var remaining := maxf(_spread_sfx.stream.get_length() - sfx_start_offset, 0.1)
		_spread_sfx.pitch_scale = clampf(remaining / anim_duration, 0.5, 3.0)
	else:
		_spread_sfx.pitch_scale = 1.0
	_spread_sfx.play(sfx_start_offset)


func _stop_spread_sfx() -> void:
	if _spread_sfx == null or not _spread_sfx.playing:
		return
	if sfx_fade_out <= 0.0:
		_spread_sfx.stop()
		return
	if _sfx_tween:
		_sfx_tween.kill()
	_sfx_tween = create_tween()
	_sfx_tween.tween_property(_spread_sfx, "volume_db", -40.0, sfx_fade_out)
	_sfx_tween.tween_callback(_spread_sfx.stop)

@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Akar penyerang: menyamar sebagai rumput kecil. Saat Rock mendekat, tanah retak,
## akar muncul, bersiap sambil mengikuti Rock, lalu menyabet ke arah Rock berada.
## Arah sabetan dikunci di awal serangan, jadi Rock bisa menghindar dengan bergerak.
## Setelah menyerang, akar masuk ke tanah dan bisa menyerang lagi setelah cooldown.
## Pasang di world/objects (Y-Sort). Origin node = pangkal akar.

const ROOT_SFX := "res://Rock/asset/audio/sfx/traps/root.ogg"

enum State { IDLE, CRACK, EMERGE, WINDUP, STRIKE, RECOIL, RETRACT, SINK, COOLDOWN }

## Jarak Rock memicu jebakan (piksel)
@export var detect_radius: float = 130.0:
	set(v):
		detect_radius = v
		if is_node_ready():
			_sync_detect_shape()
## Durasi tiap tahap (detik)
@export var crack_time: float = 0.5
@export var emerge_time: float = 0.15
@export var windup_time: float = 0.5
@export var strike_hold_time: float = 0.15
@export var recoil_time: float = 0.1
@export var retract_time: float = 0.15
@export var sink_time: float = 0.15
@export var cooldown_time: float = 1.5
## Lebar area mematikan di sepanjang akar (piksel)
@export var hit_width: float = 24.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var crack_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var strike_volume_db: float = 0.0

# Panjang akar dari pangkal pada tiap frame sabetan (frame 5, 6, 7 di sheet)
const STRIKE_LENGTHS := [61.0, 106.0, 112.0]
# 3 frame sabetan pada 24 fps
const STRIKE_ANIM_TIME := 3.0 / 24.0

@onready var pivot: Node2D = $Pivot
@onready var sprite: AnimatedSprite2D = $Pivot/Sprite
@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D
@onready var hit_area: Area2D = $Pivot/HitArea
@onready var hit_shape: CollisionShape2D = $Pivot/HitArea/CollisionShape2D

var state: State = State.IDLE
var tracking := false      # true saat akar mengikuti Rock (tahap windup)
var hit_active := false    # true saat sabetan mematikan
var _run_id := 0
var _sfx_bus: StringName


func _ready() -> void:
	_sync_detect_shape()
	if Engine.is_editor_hint():
		return
	setup_trap()
	_sfx_bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	sprite.frame_changed.connect(_on_frame_changed)
	reset_trap()


func _sync_detect_shape() -> void:
	if detection_shape and detection_shape.shape is CircleShape2D:
		(detection_shape.shape as CircleShape2D).radius = detect_radius


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if tracking:
		_face_player()
	if hit_active:
		# Selama sabetan, cek terus apakah Rock ada di jalur akar
		for body in hit_area.get_overlapping_bodies():
			if can_hit(body):
				body.die(global_position)
				return
	elif state == State.IDLE:
		# Menunggu: serang kalau Rock ada di dalam jangkauan
		for body in detection_area.get_overlapping_bodies():
			if can_hit(body):
				_start_attack()
				return


func _on_frame_changed() -> void:
	# Area mematikan memanjang mengikuti frame sabetan
	if state == State.STRIKE and sprite.animation == &"strike":
		_set_hit_length(STRIKE_LENGTHS[clampi(sprite.frame, 0, 2)])


func _set_hit_length(length: float) -> void:
	(hit_shape.shape as RectangleShape2D).size = Vector2(length, hit_width)
	hit_shape.position = Vector2(length / 2.0, 0.0)


# Putar akar menghadap Rock. Sprite menghadap kanan, jadi dibalik vertikal
# saat menghadap kiri supaya gambar tidak terbalik.
func _face_player() -> void:
	if player == null:
		return
	var angle := (player.global_position - global_position).angle()
	pivot.rotation = angle
	sprite.scale.y = -1.0 if absf(angle) > PI / 2.0 else 1.0


# Menunggu sekian detik. Hasil false = jebakan sudah direset, hentikan urutan.
func _wait(seconds: float, id: int) -> bool:
	await get_tree().create_timer(seconds).timeout
	return id == _run_id


func _start_attack() -> void:
	_run_id += 1
	var id := _run_id

	state = State.CRACK
	sprite.play("crack")
	_play_sfx_2d(ROOT_SFX, crack_volume_db)
	if not await _wait(crack_time, id):
		return

	state = State.EMERGE
	_face_player()
	sprite.play("emerge")
	if not await _wait(emerge_time, id):
		return

	state = State.WINDUP
	tracking = true
	sprite.play("windup")
	if not await _wait(windup_time, id):
		return

	# Arah dikunci di sini: akar tidak mengikuti Rock lagi
	state = State.STRIKE
	tracking = false
	_set_hit_length(STRIKE_LENGTHS[0])
	hit_active = true
	sprite.play("strike")
	_play_sfx_2d(ROOT_SFX, strike_volume_db)
	if not await _wait(STRIKE_ANIM_TIME + strike_hold_time, id):
		return
	hit_active = false

	state = State.RECOIL
	sprite.play("recoil")
	if not await _wait(recoil_time, id):
		return

	state = State.RETRACT
	sprite.play("retract")
	if not await _wait(retract_time, id):
		return

	state = State.SINK
	sprite.play("sink")
	if not await _wait(sink_time, id):
		return

	state = State.COOLDOWN
	pivot.rotation = 0.0
	sprite.scale.y = 1.0
	sprite.play("idle")
	if not await _wait(cooldown_time, id):
		return

	state = State.IDLE


# Dipanggil saat Rock muncul lagi di checkpoint
func reset_trap() -> void:
	_run_id += 1               # batalkan urutan yang sedang berjalan
	state = State.IDLE
	tracking = false
	hit_active = false
	pivot.rotation = 0.0
	sprite.scale.y = 1.0
	sprite.play("idle")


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

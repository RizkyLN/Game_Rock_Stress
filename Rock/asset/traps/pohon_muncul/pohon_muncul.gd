@tool
extends "res://Rock/asset/traps/trap_base.gd"
## Pohon muncul: tanah tampak kosong. Rock mendekat -> tanah retak (peringatan) ->
## pohon tumbuh tiba-tiba. Rock yang ada di tapak tumbuhnya langsung mati.
## Setelah tumbuh, pohon tetap berdiri sebagai rintangan sampai Rock respawn,
## lalu tersembunyi lagi dan siap dipicu ulang.
## Pasang di world/objects (Y-Sort). Origin node = titik pijak pohon di tanah.

const TREES_SPAWN_SFX := "res://Rock/asset/audio/sfx/traps/trees_spawn_trap.ogg"

enum State { HIDDEN, WARNING, GROWING, STANDING }

## Jarak Rock memicu jebakan (piksel)
@export var trigger_radius: float = 80.0:
	set(v):
		trigger_radius = v
		if is_node_ready():
			_sync_trigger_shape()
## Lama peringatan tanah retak (detik)
@export var warning_time: float = 0.45
## Lama pohon tumbuh (detik)
@export var grow_time: float = 0.5
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var grow_volume_db: float = 0.0

# Durasi bawaan animasi di SpriteFrames (3 frame @ 7 fps, 7 frame @ 14 fps)
const WARNING_BASE := 3.0 / 7.0
const GROW_BASE := 7.0 / 14.0
# Frame ke-6 animasi "grow" (frame 9 di sheet) = pohon sudah stabil, tidak mematikan lagi
const GROW_SAFE_FRAME := 6

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var trigger_area: Area2D = $TriggerArea
@onready var trigger_shape: CollisionShape2D = $TriggerArea/CollisionShape2D
@onready var hazard_area: Area2D = $HazardArea
@onready var trunk_shape: CollisionShape2D = $TrunkBody/CollisionShape2D

var state: State = State.HIDDEN
var hazard_active := false
var _run_id := 0
var _sfx_bus: StringName


func _ready() -> void:
	_sync_trigger_shape()
	if Engine.is_editor_hint():
		return
	setup_trap()
	_sfx_bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	sprite.frame_changed.connect(_on_frame_changed)
	reset_trap()


func _sync_trigger_shape() -> void:
	if trigger_shape and trigger_shape.shape is CircleShape2D:
		(trigger_shape.shape as CircleShape2D).radius = trigger_radius


# Selama pohon tumbuh, cek terus apakah Rock ada di tapaknya
func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not hazard_active:
		return
	for body in hazard_area.get_overlapping_bodies():
		if can_hit(body):
			body.die(global_position)
			return


func _on_trigger_body_entered(body: Node2D) -> void:
	if state == State.HIDDEN and can_hit(body):
		_start_sequence()


func _on_frame_changed() -> void:
	if state == State.GROWING and sprite.animation == &"grow" and sprite.frame >= GROW_SAFE_FRAME:
		hazard_active = false
		trunk_shape.set_deferred("disabled", false)


func _start_sequence() -> void:
	_run_id += 1
	var id := _run_id
	trigger_area.set_deferred("monitoring", false)

	# 1. Peringatan: tanah retak dan menggembung
	state = State.WARNING
	sprite.visible = true
	sprite.speed_scale = WARNING_BASE / warning_time
	sprite.play("warning")
	await sprite.animation_finished
	if id != _run_id:
		return

	# 2. Pohon tumbuh: mematikan sampai frame stabil
	state = State.GROWING
	hazard_active = true
	sprite.speed_scale = GROW_BASE / grow_time
	_play_sfx_2d(TREES_SPAWN_SFX)
	sprite.play("grow")
	await sprite.animation_finished
	if id != _run_id:
		return

	# 3. Pohon berdiri diam sebagai rintangan
	state = State.STANDING
	hazard_active = false
	trunk_shape.set_deferred("disabled", false)
	sprite.speed_scale = 1.0
	sprite.play("stand")


# Dipanggil saat Rock muncul lagi di checkpoint
func reset_trap() -> void:
	_run_id += 1                      # batalkan urutan yang sedang berjalan
	state = State.HIDDEN
	hazard_active = false
	sprite.stop()
	sprite.visible = false
	sprite.speed_scale = 1.0
	trunk_shape.set_deferred("disabled", true)
	trigger_area.set_deferred("monitoring", true)


func _play_sfx_2d(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var s := AudioStreamPlayer2D.new()
	s.stream = load(path) as AudioStream
	s.bus = _sfx_bus
	s.volume_db = grow_volume_db
	s.global_position = global_position
	s.finished.connect(s.queue_free)
	add_child(s)
	if s.is_inside_tree():
		s.play()

class_name BossIntroBanner
extends CanvasLayer
## Pop-up splash "BOSS MUNCUL" ala Guardian Tales.
## Bisa langsung dites mandiri dengan F6, atau dipanggil lewat `await boss_intro.play_intro()`.

signal intro_finished

## Kecepatan jalan pita garis miring (piksel layar per detik)
@export var stripe_scroll_speed: float = 180.0
## Lama banner bertahan di layar sebelum menutup (detik)
@export var hold_duration: float = 1.45
## Otomatis putar saat scene ini dijalankan langsung dengan tombol F6
@export var auto_play_standalone: bool = true

const STRIPE_PERIOD_PX := 64.0 # 16 px pola asli x skala 4
const STRIPE_BASE_X := -128.0
const TITLE_REST_X := 336.0

@onready var root_ctrl: Control = $Root
@onready var dim: ColorRect = $Root/Dim
@onready var band: Control = $Root/Band
@onready var top_stripe: TextureRect = $Root/Band/TopStripe
@onready var bottom_stripe: TextureRect = $Root/Band/BottomStripe
@onready var devil_icon: AnimatedSprite2D = $Root/Band/CenterStage/DevilIcon
@onready var title_art: TextureRect = $Root/Band/CenterStage/TitleArt

var _playing := false
var _scroll_offset := 0.0
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene == self and auto_play_standalone:
		play_intro()
	else:
		visible = false


func _process(delta: float) -> void:
	if not visible or not _playing:
		return
	# Geser pita atas ke kiri dan pita bawah ke kanan secara mulus tanpa putus
	_scroll_offset = fposmod(_scroll_offset + stripe_scroll_speed * delta, STRIPE_PERIOD_PX)
	top_stripe.position.x = STRIPE_BASE_X - _scroll_offset
	bottom_stripe.position.x = STRIPE_BASE_X + _scroll_offset


func play_intro() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_playing = true
	visible = true

	# Kondisi awal sebelum animasi masuk
	dim.modulate.a = 0.0
	band.pivot_offset = Vector2(band.size.x * 0.5, 184.0)
	band.scale = Vector2(1.0, 0.0)

	devil_icon.scale = Vector2(6.5, 6.5)
	devil_icon.modulate.a = 0.0
	devil_icon.play(&"pulse")

	title_art.position.x = TITLE_REST_X + 180.0
	title_art.modulate.a = 0.0

	var sfx := get_node_or_null("SfxPlayer") as AudioStreamPlayer
	var sfx_base_vol: float = 0.0
	if sfx and sfx.stream != null:
		sfx_base_vol = sfx.volume_db
		sfx.play()

	# 1. Pita membelah layar + ikon Devil menghantam masuk + teks meluncur tajam
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(dim, "modulate:a", 1.0, 0.14)
	_tween.tween_property(band, "scale:y", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(devil_icon, "modulate:a", 1.0, 0.12).set_delay(0.08)
	_tween.tween_property(devil_icon, "scale", Vector2(4.0, 4.0), 0.22).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(title_art, "modulate:a", 1.0, 0.14).set_delay(0.12)
	_tween.tween_property(title_art, "position:x", TITLE_REST_X, 0.22).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 2. Tahan di layar agar pemain merasakan momen kemunculan Boss
	_tween.chain().tween_interval(hold_duration)

	# 3. Tutup pita kembali ke garis tengah sambil fade-out SFX warning
	_tween.chain()
	_tween.tween_property(band, "scale:y", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(dim, "modulate:a", 0.0, 0.16)
	if sfx and sfx.playing:
		_tween.tween_property(sfx, "volume_db", -45.0, 0.22)

	await _tween.finished
	if sfx and is_instance_valid(sfx):
		sfx.stop()
		sfx.volume_db = sfx_base_vol
	_playing = false
	devil_icon.stop()
	visible = false
	intro_finished.emit()

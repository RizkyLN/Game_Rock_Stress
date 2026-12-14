class_name BossHpBar
extends CanvasLayer
## HP Bar Boss dengan efek glitch + getar putih setiap kali Boss terkena serangan counter.

@export var max_bar_width: float = 526.0
@export var glitch_duration: float = 0.24
@export var shake_x: float = 11.0
@export var shake_y: float = 3.5

@onready var bar_wrap: Control = $Root/BarWrap
@onready var white_trail: ColorRect = $Root/BarWrap/WhiteTrail
@onready var hp_fill: ColorRect = $Root/BarWrap/HpFill
@onready var flash_overlay: ColorRect = $Root/BarWrap/FlashOverlay
@onready var glitch_1: ColorRect = $Root/BarWrap/GlitchSlice1
@onready var glitch_2: ColorRect = $Root/BarWrap/GlitchSlice2
@onready var devil_icon: AnimatedSprite2D = $Root/BarWrap/DevilIcon

var _base_pos: Vector2
var _glitch_timer: float = 0.0
var _trail_tween: Tween
var _show_tween: Tween
var _test_hp: int = 15


func _ready() -> void:
	_base_pos = bar_wrap.position
	flash_overlay.visible = false
	glitch_1.visible = false
	glitch_2.visible = false

	# Mode tes mandiri saat tekan F6: klik kiri atau Spasi untuk coba efek kena hit!
	if get_tree().current_scene == self:
		show_bar(15)
	else:
		visible = false


func _process(delta: float) -> void:
	if _glitch_timer <= 0.0:
		return
	_glitch_timer -= delta
	if _glitch_timer > 0.0:
		var t: float = _glitch_timer / glitch_duration
		# 1. Getar tajam dominan horizontal (rasa glitch/benturan)
		bar_wrap.position = _base_pos + Vector2(
			randf_range(-shake_x, shake_x) * t,
			randf_range(-shake_y, shake_y) * t
		)
		# 2. Kedip putih terang (glitch flicker) pada seluruh bar + kilat putih solid
		var flicker: bool = randf() > 0.35
		bar_wrap.modulate = Color(2.3, 2.3, 2.3, 1.0) if flicker else Color.WHITE
		flash_overlay.visible = flicker
		flash_overlay.modulate.a = 0.85 * t

		# 3. Dua garis glitch putih meloncat acak kiri-kanan
		glitch_1.visible = true
		glitch_2.visible = true
		glitch_1.position = Vector2(64.0 + randf_range(-18.0, 18.0), randf_range(28.0, 44.0))
		glitch_1.size.x = randf_range(max_bar_width * 0.45, max_bar_width)
		glitch_2.position = Vector2(64.0 + randf_range(-22.0, 22.0), randf_range(28.0, 45.0))
		glitch_2.size.x = randf_range(max_bar_width * 0.35, max_bar_width * 0.9)
	else:
		_reset_glitch_fx()


func _reset_glitch_fx() -> void:
	_glitch_timer = 0.0
	bar_wrap.position = _base_pos
	bar_wrap.modulate = Color.WHITE
	flash_overlay.visible = false
	glitch_1.visible = false
	glitch_2.visible = false


func show_bar(max_hp: int) -> void:
	_test_hp = max_hp
	visible = true
	_reset_glitch_fx()
	hp_fill.size.x = max_bar_width
	white_trail.size.x = max_bar_width
	devil_icon.speed_scale = 0.6
	devil_icon.play(&"hp_animation")

	# Slide turun halus dari atas layar
	bar_wrap.position.y = _base_pos.y - 75.0
	bar_wrap.modulate.a = 0.0
	if _show_tween and _show_tween.is_valid():
		_show_tween.kill()
	_show_tween = create_tween().set_parallel(true)
	_show_tween.tween_property(bar_wrap, "position:y", _base_pos.y, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_tween.tween_property(bar_wrap, "modulate:a", 1.0, 0.2)


func update_hp(current_hp: int, max_hp: int) -> void:
	var ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var target_w: float = max_bar_width * ratio

	# Isi merah langsung berkurang + picu glitch getar putih!
	hp_fill.size.x = target_w
	_glitch_timer = glitch_duration

	# Percepat denyut ikon Devil saat darah menipis (Fase 3)
	devil_icon.speed_scale = 1.6 if ratio <= 0.35 else 0.7

	# Bar putih menyusul pelan di belakang isi merah
	if _trail_tween and _trail_tween.is_valid():
		_trail_tween.kill()
	_trail_tween = create_tween()
	_trail_tween.tween_interval(0.14)
	_trail_tween.tween_property(white_trail, "size:x", target_w, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if current_hp <= 0:
		_trail_tween.tween_interval(0.25)
		_trail_tween.tween_property(bar_wrap, "modulate:a", 0.0, 0.3)
		_trail_tween.tween_callback(func(): visible = false)


# Khusus untuk tes mandiri dengan F6 (Spasi / Klik Kiri = kurangi 1 HP)
func _input(event: InputEvent) -> void:
	if get_tree().current_scene != self:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_test_hp = _test_hp - 1 if _test_hp > 0 else 15
		update_hp(_test_hp, 15)

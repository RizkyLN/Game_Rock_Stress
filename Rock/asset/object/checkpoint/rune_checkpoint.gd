@tool
class_name RuneCheckpoint
extends Area2D
## Checkpoint batu rune. Pilih batu (A, B, C) di Inspector, gambar dan collision menyesuaikan.
## Origin node = KAKI batu (cocok dengan Y-Sort).

signal activated(checkpoint: RuneCheckpoint)

const CHECKPOINT_SFX_PATH := "res://Rock/asset/audio/sfx/objects/checkpoint/rune_checkpoint_activated.ogg"
const TOUCH_NORMAL_PATH := "res://Rock/asset/ui/ui_kit_part2/toast/touch_interact_normal.png"
const TOUCH_PRESSED_PATH := "res://Rock/asset/ui/ui_kit_part2/toast/touch_interact_pressed.png"
const TOUCH_RIPPLE_PATH := "res://Rock/asset/ui/ui_kit_part2/toast/touch_interact_ripple.png"

enum Stone { A, B, C }

# base/glow position dihitung dari origin; glow memakai centered = false
const STONES := {
	Stone.A: {
		"base": Rect2(227, 9, 32, 52), "base_pos": Vector2(-13, -52),
		"glow": Rect2(270, 29, 5, 26), "glow_pos": Vector2(-2, -32),
		"foot": Vector2(25, 15), "foot_center": Vector2(0, -7.5),
	},
	Stone.B: {
		"base": Rect2(227, 91, 37, 66), "base_pos": Vector2(-13, -66),
		"glow": Rect2(270, 111, 5, 40), "glow_pos": Vector2(-2, -46),
		"foot": Vector2(25, 15), "foot_center": Vector2(0, -7.5),
	},
	Stone.C: {
		"base": Rect2(227, 183, 31, 38), "base_pos": Vector2(-13, -38),
		"glow": Rect2(270, 203, 5, 12), "glow_pos": Vector2(-2, -18),
		"foot": Vector2(24, 10), "foot_center": Vector2(0, -5),
	},
}

@export var stone := Stone.B:
	set(v):
		stone = v
		_refresh()

## Seberapa dekat pemain harus mendekat agar batu menyala
@export var trigger_radius := 36.0:
	set(v):
		trigger_radius = v
		_refresh()

## Posisi respawn relatif ke kaki batu
@export var respawn_offset := Vector2(0, 16)
## Jika true, checkpoint otomatis aktif saat Rock terseret/terdorong masuk ke Trigger Radius
@export var auto_activate_on_push := true
@export var idle_min_alpha := 0.75
@export var idle_pulse_time := 1.4
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var activate_volume_db: float = 0.0

@export var popup_scale := 0.55
@export var popup_offset_y := -14.0

@onready var base_rune: Sprite2D = $base_rune
@onready var glow: Sprite2D = $glow
@onready var trigger: CollisionShape2D = $CollisionShape2D
@onready var body_shape: CollisionShape2D = $body/CollisionShape2D

var is_active := false
var _pending_body: Node2D = null
var _touch_popup: Sprite2D
var _tex_normal: Texture2D
var _tex_pressed: Texture2D
var _tex_ripple: Texture2D
var _popup_tween: Tween
var _ripple_tween: Tween
var _glow_tween: Tween
var _touch_pressed := false
var _touch_finger := -1


func _ready() -> void:
	_refresh()
	if Engine.is_editor_hint():
		return   # di editor glow tetap terlihat supaya posisinya bisa dicek
	add_to_group("checkpoints")
	glow.modulate.a = 0.0
	_build_touch_popup()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _refresh() -> void:
	if not is_node_ready():
		return
	var d: Dictionary = STONES[stone]
	base_rune.centered = false
	base_rune.region_enabled = true
	base_rune.region_rect = d["base"]
	base_rune.position = d["base_pos"]
	glow.centered = false
	glow.region_enabled = true
	glow.region_rect = d["glow"]
	glow.position = d["glow_pos"]

	# shape dibuat baru supaya tiap instance punya ukuran sendiri
	var circle := CircleShape2D.new()
	circle.radius = trigger_radius
	trigger.shape = circle
	trigger.position = Vector2(0, -8)
	var rect := RectangleShape2D.new()
	rect.size = d["foot"]
	body_shape.shape = rect
	body_shape.position = d["foot_center"]


func _on_body_entered(body: Node2D) -> void:
	# Sama seperti stairs_zone: kenali Rock lewat method-nya, tanpa group
	if is_active or not body.has_method("set_respawn"):
		return
	if auto_activate_on_push and body.has_method("is_being_pushed") and body.is_being_pushed():
		activate()
		body.set_respawn(get_respawn_position())
		return
	_pending_body = body
	_show_touch_popup()


func _on_body_exited(body: Node2D) -> void:
	if body == _pending_body:
		_pending_body = null
		_touch_pressed = false
		_touch_finger = -1
		_hide_touch_popup()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or is_active or _pending_body == null or not _touch_popup or not _touch_popup.visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed and _is_point_on_popup(event.position):
			_touch_pressed = true
			_touch_finger = event.index
			_set_popup_pressed(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed and event.index == _touch_finger:
			_touch_pressed = false
			_touch_finger = -1
			_set_popup_pressed(false)
			if _is_point_on_popup(event.position):
				_trigger_interaction()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _is_point_on_popup(event.position):
			_touch_pressed = true
			_set_popup_pressed(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed:
			_touch_pressed = false
			_set_popup_pressed(false)
			if _is_point_on_popup(event.position):
				_trigger_interaction()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E):
		_set_popup_pressed(true)
		_trigger_interaction()
		get_viewport().set_input_as_handled()


func _trigger_interaction() -> void:
	if is_active:
		return
	var target := _pending_body
	_pending_body = null
	_hide_touch_popup()
	activate()
	if is_instance_valid(target) and target.has_method("set_respawn"):
		target.set_respawn(get_respawn_position())


func _build_touch_popup() -> void:
	_tex_normal = load(TOUCH_NORMAL_PATH) as Texture2D
	_tex_pressed = load(TOUCH_PRESSED_PATH) as Texture2D
	_tex_ripple = load(TOUCH_RIPPLE_PATH) as Texture2D

	_touch_popup = Sprite2D.new()
	_touch_popup.name = "TouchPopup"
	_touch_popup.texture = _tex_normal
	_touch_popup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_touch_popup.scale = Vector2(popup_scale, popup_scale)
	_touch_popup.position = _get_popup_base_pos()
	_touch_popup.z_index = 20
	_touch_popup.visible = false
	add_child(_touch_popup)


func _get_popup_base_pos() -> Vector2:
	var d: Dictionary = STONES[stone]
	return Vector2(0, d["base_pos"].y + popup_offset_y)


func _is_point_on_popup(screen_pos: Vector2) -> bool:
	if not _touch_popup or not _touch_popup.visible:
		return false
	var local_pos := _touch_popup.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return local_pos.length() <= 24.0


func _set_popup_pressed(pressed: bool) -> void:
	if not _touch_popup:
		return
	if pressed:
		if _ripple_tween:
			_ripple_tween.kill()
		_touch_popup.texture = _tex_pressed
		_touch_popup.scale = Vector2(popup_scale * 0.92, popup_scale * 0.92)
	else:
		_touch_popup.texture = _tex_normal
		_touch_popup.scale = Vector2(popup_scale, popup_scale)
		if _pending_body != null and not is_active:
			_start_ripple_anim()


func _show_touch_popup() -> void:
	if not _touch_popup:
		return
	if _popup_tween:
		_popup_tween.kill()
	var base_pos := _get_popup_base_pos()
	_touch_popup.texture = _tex_normal
	_touch_popup.position = base_pos + Vector2(0, 6)
	_touch_popup.scale = Vector2(popup_scale * 0.6, popup_scale * 0.6)
	_touch_popup.modulate.a = 0.0
	_touch_popup.visible = true

	_popup_tween = create_tween().set_parallel(true)
	_popup_tween.tween_property(_touch_popup, "modulate:a", 1.0, 0.15)
	_popup_tween.tween_property(_touch_popup, "position:y", base_pos.y, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popup_tween.tween_property(_touch_popup, "scale", Vector2(popup_scale, popup_scale), 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_start_ripple_anim()


func _start_ripple_anim() -> void:
	if _ripple_tween:
		_ripple_tween.kill()
	_ripple_tween = create_tween().set_loops()
	_ripple_tween.tween_callback(func():
		if _touch_popup and not _touch_pressed:
			_touch_popup.texture = _tex_normal
	)
	_ripple_tween.tween_interval(0.45)
	_ripple_tween.tween_callback(func():
		if _touch_popup and not _touch_pressed:
			_touch_popup.texture = _tex_ripple
	)
	_ripple_tween.tween_interval(0.35)


func _hide_touch_popup() -> void:
	if not _touch_popup or not _touch_popup.visible:
		return
	if _ripple_tween:
		_ripple_tween.kill()
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween().set_parallel(true)
	_popup_tween.tween_property(_touch_popup, "modulate:a", 0.0, 0.12)
	_popup_tween.tween_property(_touch_popup, "scale", Vector2(popup_scale * 0.6, popup_scale * 0.6), 0.12)
	_popup_tween.chain().tween_callback(func(): _touch_popup.visible = false)


func activate() -> void:
	if is_active:
		return
	is_active = true
	_pending_body = null
	_touch_pressed = false
	_touch_finger = -1
	_hide_touch_popup()
	set_deferred("monitoring", false)   # sudah menyala, tidak perlu deteksi lagi
	get_tree().call_group("checkpoints", "deactivate_if_other", self)

	# Putar SFX aktivasi
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = load(CHECKPOINT_SFX_PATH) as AudioStream
	sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	sfx.volume_db = activate_volume_db
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	add_child(sfx)
	if sfx.is_inside_tree():
		sfx.play()

	# Efek menyala: berkedip lalu stabil
	if _glow_tween:
		_glow_tween.kill()
	_glow_tween = create_tween()
	_glow_tween.tween_property(glow, "modulate:a", 0.4, 0.08)
	_glow_tween.tween_property(glow, "modulate:a", 0.0, 0.08)
	_glow_tween.tween_property(glow, "modulate:a", 0.8, 0.12)
	_glow_tween.tween_property(glow, "modulate:a", 0.3, 0.1)
	_glow_tween.tween_property(glow, "modulate:a", 1.0, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_callback(_start_idle)
	activated.emit(self)


func _start_idle() -> void:
	# Denyut halus selamanya setelah menyala
	if _glow_tween:
		_glow_tween.kill()
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(glow, "modulate:a", idle_min_alpha, idle_pulse_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_property(glow, "modulate:a", 1.0, idle_pulse_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func deactivate_if_other(active_cp: RuneCheckpoint) -> void:
	if active_cp == self or not is_active:
		return
	deactivate()


func deactivate() -> void:
	is_active = false
	if _glow_tween:
		_glow_tween.kill()
	_glow_tween = create_tween()
	_glow_tween.tween_property(glow, "modulate:a", 0.0, 0.25)
	set_deferred("monitoring", true)   # siap diaktifkan lagi jika Rock kembali ke batu ini


func get_respawn_position() -> Vector2:
	return global_position + respawn_offset

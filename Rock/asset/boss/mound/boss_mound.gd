extends Node2D
## Gundukan Boss tidur. Bisa diklik/tap (HP & PC) untuk membangunkan Boss dengan efek layar getar.

signal awaken_started
signal roar_triggered
signal awaken_finished

## Berapa kali pemain harus interact sampai Boss bangkit (1 = langsung bangkit saat diklik)
@export_range(1, 5, 1) var clicks_to_awaken: int = 1
## Kekuatan getar layar saat mengaum (piksel)
@export var shake_strength: float = 7.0
## Radius area tap di badan gundukan pada HP/Mouse (piksel)
@export var tap_body_radius: float = 68.0
## Jika true & dijalankan langsung pakai F6, gundukan otomatis siap diklik untuk tes animasi
@export var standalone_preview: bool = true

const PROMPT_FRAME := Vector2(96, 34)
const PROMPT_ANCHOR := Vector2(48, 33)

enum MoundState { DORMANT, AWAKENING, AWAKENED }

@onready var crater_decal: Sprite2D = $CraterDecal
@onready var shadow_sprite: AnimatedSprite2D = $ShadowSprite
@onready var mound_sprite: AnimatedSprite2D = $MoundSprite
@onready var highlight_sprite: AnimatedSprite2D = $HighlightSprite
@onready var body_col: CollisionPolygon2D = $Body/CollisionPolygon2D
@onready var interact_area: Area2D = $InteractArea
@onready var prompt: AnimatedSprite2D = $InteractPrompt
@onready var roar_sfx: AudioStreamPlayer = $RoarSfx
@onready var crack_sfx: AudioStreamPlayer = $CrackSfx

var _state: MoundState = MoundState.DORMANT
var _interact_count: int = 0
var _player_in_range: Node2D = null
var _touch_pressed: bool = false
var _touch_finger: int = -1
var _roared: bool = false
var _shake_power: float = 0.0
var _active_cam: Camera2D = null


func _ready() -> void:
	crater_decal.visible = false
	mound_sprite.visible = true
	shadow_sprite.visible = true
	_play_both(&"dormant_idle")

	if prompt:
		prompt.centered = false
		prompt.offset = -PROMPT_ANCHOR
		prompt.z_index = 20

	mound_sprite.animation_finished.connect(_on_mound_animation_finished)
	mound_sprite.frame_changed.connect(_on_mound_frame_changed)
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)

	# Mode tes mandiri saat menekan F6 pada boss_mound.tscn
	if get_tree().current_scene == self and standalone_preview:
		var cam := Camera2D.new()
		cam.position = Vector2(0, -65)
		cam.zoom = Vector2(3, 3)
		add_child(cam)
		cam.make_current()
		_player_in_range = self
		_show_interact_cue()
	else:
		_hide_interact_cue()


func _process(delta: float) -> void:
	if _shake_power > 0.05:
		var cam := _get_camera()
		if cam:
			cam.offset = Vector2(
				randf_range(-_shake_power, _shake_power),
				randf_range(-_shake_power, _shake_power)
			)
		_shake_power = lerpf(_shake_power, 0.0, clampf(delta * 5.5, 0.0, 1.0))
	elif _shake_power > 0.0:
		_shake_power = 0.0
		_reset_camera_offset()


func _get_camera() -> Camera2D:
	if _active_cam != null and is_instance_valid(_active_cam):
		return _active_cam
	_active_cam = get_viewport().get_camera_2d()
	return _active_cam


func _reset_camera_offset() -> void:
	var cam := _get_camera()
	if cam:
		cam.offset = Vector2.ZERO


func _play_both(anim_name: StringName) -> void:
	mound_sprite.play(anim_name)
	shadow_sprite.play(anim_name)


func _on_body_entered(body: Node2D) -> void:
	if _state != MoundState.DORMANT:
		return
	if not body.has_method("can_be_hit"):
		return
	_player_in_range = body
	_show_interact_cue()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_touch_pressed = false
		_touch_finger = -1
		_hide_interact_cue()


func _show_interact_cue() -> void:
	if _state != MoundState.DORMANT:
		return
	highlight_sprite.visible = true
	highlight_sprite.play(&"highlight")
	if prompt:
		prompt.visible = true
		prompt.play(&"appear")
		if not prompt.animation_finished.is_connected(_on_prompt_appear_finished):
			prompt.animation_finished.connect(_on_prompt_appear_finished, CONNECT_ONE_SHOT)


func _on_prompt_appear_finished() -> void:
	if prompt and prompt.visible and prompt.animation == &"appear":
		prompt.play(&"idle")


func _hide_interact_cue() -> void:
	highlight_sprite.visible = false
	highlight_sprite.stop()
	if prompt:
		prompt.visible = false


func _input(event: InputEvent) -> void:
	if _state != MoundState.DORMANT or _player_in_range == null:
		return

	# Sentuhan Mobile (bisa tap tombol interact ATAU langsung tap badan gundukan!)
	if event is InputEventScreenTouch:
		if event.pressed and _is_point_interactable(event.position):
			_touch_pressed = true
			_touch_finger = event.index
			if prompt and prompt.visible:
				prompt.play(&"press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed and event.index == _touch_finger:
			_touch_pressed = false
			_touch_finger = -1
			if prompt and prompt.visible:
				prompt.play(&"idle")
			if _is_point_interactable(event.position):
				_trigger_interact()
			get_viewport().set_input_as_handled()
	# Klik Mouse di PC
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _is_point_interactable(event.position):
			_touch_pressed = true
			if prompt and prompt.visible:
				prompt.play(&"press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed:
			_touch_pressed = false
			if prompt and prompt.visible:
				prompt.play(&"idle")
			if _is_point_interactable(event.position):
				_trigger_interact()
			get_viewport().set_input_as_handled()
	# Keyboard PC (E / Spasi / Enter)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if prompt and prompt.visible:
			prompt.play(&"press")
		get_viewport().set_input_as_handled()
		_trigger_interact()


func _is_point_interactable(screen_pos: Vector2) -> bool:
	if prompt and prompt.visible:
		var local_p := prompt.get_global_transform_with_canvas().affine_inverse() * screen_pos
		var rect := Rect2(-PROMPT_ANCHOR, PROMPT_FRAME)
		if rect.grow(10.0).has_point(local_p):
			return true
	var local_body := mound_sprite.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return local_body.distance_to(Vector2(0.0, -45.0)) <= tap_body_radius


func _trigger_interact() -> void:
	if _state != MoundState.DORMANT:
		return
	_interact_count += 1
	if _interact_count >= clicks_to_awaken:
		start_awaken()
	else:
		_play_both(&"interact")
		_shake_power = maxf(_shake_power, 2.5)


func start_awaken() -> void:
	if _state != MoundState.DORMANT:
		return
	_state = MoundState.AWAKENING
	_roared = false
	_hide_interact_cue()
	_play_both(&"awaken")
	if crack_sfx and crack_sfx.stream != null:
		crack_sfx.play()
	awaken_started.emit()


func _on_mound_frame_changed() -> void:
	if _state != MoundState.AWAKENING or mound_sprite.animation != &"awaken":
		return
	var f: int = mound_sprite.frame
	# Getaran halus saat akar meretak & Boss mulai bangkit (frame 8..18)
	if f >= 8 and f <= 18:
		_shake_power = maxf(_shake_power, 2.2)
	# Hentakan teriakan Boss (frame 20 di hitungan 1..30)
	elif f >= 19 and not _roared:
		_roared = true
		_shake_power = shake_strength
		_fade_stop_sfx(crack_sfx, 0.2)
		if roar_sfx and roar_sfx.stream != null:
			roar_sfx.play()
		roar_triggered.emit()


func _on_mound_animation_finished() -> void:
	if mound_sprite.animation == &"interact" and _state == MoundState.DORMANT:
		_play_both(&"dormant_idle")
	elif mound_sprite.animation == &"awaken" and _state == MoundState.AWAKENING:
		_state = MoundState.AWAKENED
		_shake_power = 0.0
		_reset_camera_offset()
		mound_sprite.visible = false
		shadow_sprite.visible = false
		crater_decal.visible = true
		if body_col:
			body_col.set_deferred("disabled", true)
		_release_and_fade_roar()
		awaken_finished.emit()


func _fade_stop_sfx(player_sfx: AudioStreamPlayer, duration: float) -> void:
	if player_sfx == null or not player_sfx.playing:
		return
	var base_vol: float = player_sfx.volume_db
	var tw: Tween = create_tween()
	tw.tween_property(player_sfx, "volume_db", -45.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(player_sfx):
			player_sfx.stop()
			player_sfx.volume_db = base_vol
	)


func _release_and_fade_roar() -> void:
	if roar_sfx == null or not roar_sfx.playing:
		return
	# Lepas RoarSfx ke scene utama agar tidak terpotong mendadak saat BossMound di-queue_free()
	var host: Node = get_tree().current_scene
	if host and host != self:
		roar_sfx.reparent(host, false)
		var tw: Tween = host.create_tween()
		tw.tween_property(roar_sfx, "volume_db", -45.0, 0.6)
		tw.tween_callback(roar_sfx.queue_free)
	else:
		_fade_stop_sfx(roar_sfx, 0.6)

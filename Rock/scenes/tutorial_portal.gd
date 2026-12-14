extends Node2D
## Portal kembali dari Tutorial Room ke Level 2.
## Mendukung interaksi layar sentuh (HP/Android) dengan tap pada prompt/portal
## maupun tombol E / Enter di PC.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")

## Centang jika ingin portal langsung terbuka sejak awal (bisa langsung keluar)
@export var start_open: bool = false
## Nama node Marker2D tujuan di Level 2 saat Rock kembali
@export var return_marker: String = "after_tutorial_point"

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _area: Area2D = $TriggerArea
@onready var _prompt: AnimatedSprite2D = $InteractPrompt
@onready var _open_sfx: AudioStreamPlayer = get_node_or_null("PortalOpenSfx") as AudioStreamPlayer
@onready var _enter_sfx: AudioStreamPlayer = get_node_or_null("PortalEnterSfx") as AudioStreamPlayer

var _is_open := false
var _transitioning := false
var _player_in_range: Node2D = null
var _touch_pressed := false
var _touch_finger := -1


func _ready() -> void:
	if _prompt:
		_prompt.visible = false
	if _area:
		_area.body_entered.connect(_on_body_entered)
		_area.body_exited.connect(_on_body_exited)
	if start_open:
		_is_open = true
		_sprite.play(&"active")
	else:
		_is_open = false
		_sprite.play(&"closed")


func open_portal() -> void:
	if _is_open:
		return
	_is_open = true
	if _open_sfx and _open_sfx.stream:
		var base_vol: float = _open_sfx.volume_db
		_open_sfx.play()
		var stw: Tween = _open_sfx.create_tween()
		stw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		stw.tween_interval(1.3)
		stw.tween_property(_open_sfx, "volume_db", -45.0, 0.8)
		stw.tween_callback(func() -> void:
			if is_instance_valid(_open_sfx):
				_open_sfx.stop()
				_open_sfx.volume_db = base_vol
		)
	_sprite.play(&"open")
	await _sprite.animation_finished
	if not is_inside_tree():
		return
	_sprite.play(&"active")
	if is_instance_valid(_player_in_range):
		_show_prompt()


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("can_be_hit"):
		return
	_player_in_range = body
	if _is_open and not _transitioning:
		_show_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_touch_pressed = false
		_touch_finger = -1
		_hide_prompt()


func _show_prompt() -> void:
	if _prompt == null:
		return
	_prompt.visible = true
	_prompt.play(&"appear")
	if not _prompt.animation_finished.is_connected(_on_prompt_appear_done):
		_prompt.animation_finished.connect(_on_prompt_appear_done, CONNECT_ONE_SHOT)


func _on_prompt_appear_done() -> void:
	if _prompt and _prompt.visible and _prompt.animation == &"appear":
		_prompt.play(&"idle")


func _hide_prompt() -> void:
	if _prompt:
		_prompt.visible = false


func _input(event: InputEvent) -> void:
	if not _is_open or _transitioning or _player_in_range == null:
		return
	if _prompt == null or not _prompt.visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed and _is_point_on_target(event.position):
			_touch_pressed = true
			_touch_finger = event.index
			_prompt.play(&"press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed and event.index == _touch_finger:
			_touch_pressed = false
			_touch_finger = -1
			_prompt.play(&"idle")
			if _is_point_on_target(event.position):
				_enter_portal()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _is_point_on_target(event.position):
			_touch_pressed = true
			_prompt.play(&"press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed:
			_touch_pressed = false
			_prompt.play(&"idle")
			if _is_point_on_target(event.position):
				_enter_portal()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E):
		_prompt.play(&"press")
		get_viewport().set_input_as_handled()
		_enter_portal()


func _is_point_on_target(screen_pos: Vector2) -> bool:
	# Boleh tap pada balon prompt maupun pada tubuh portalnya langsung (nyaman di layar HP)
	if _prompt and _prompt.visible:
		var lp := _prompt.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2(-48, -33), Vector2(96, 34)).grow(14.0).has_point(lp):
			return true
	var sp := _sprite.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return Rect2(Vector2(-96, -88), Vector2(192, 112)).has_point(sp)


func _enter_portal() -> void:
	if _transitioning:
		return
	_transitioning = true
	_hide_prompt()
	if _enter_sfx and _enter_sfx.stream:
		_enter_sfx.reparent(get_tree().root, false)
		_enter_sfx.play()
		var etw: Tween = _enter_sfx.create_tween()
		etw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		etw.tween_interval(0.9)
		etw.tween_property(_enter_sfx, "volume_db", -45.0, 0.6)
		etw.tween_callback(_enter_sfx.queue_free)
	if is_instance_valid(_player_in_range):
		if _player_in_range.has_method("stop_walk_sfx"):
			_player_in_range.stop_walk_sfx()
		_player_in_range.set_physics_process(false)
		_player_in_range.set("velocity", Vector2.ZERO)

	# Efek layar meredup singkat sebelum kembali ke Level 2
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	var rect := ColorRect.new()
	rect.color = Color(0.05, 0.04, 0.08, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(rect)
	add_child(fade_layer)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, 0.35)
	await tw.finished
	if not is_inside_tree():
		return
	GameFlow.return_from_tutorial(get_tree(), return_marker)

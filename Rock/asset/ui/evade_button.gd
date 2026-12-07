extends Control
## Tombol Evade di layar (HP). Menekan action "evade", sama seperti Shift/K di keyboard.

## Centang untuk menguji dengan mouse di PC
@export var always_show: bool = false
@export var button_size: float = 120.0
@export var margin: float = 40.0

const TEX_NORMAL := preload("res://Rock/asset/fx/earth_cycle/evade_button_01.png")
const TEX_PRESSED := preload("res://Rock/asset/fx/earth_cycle/evade_button_02.png")
const TEX_COOLDOWN := preload("res://Rock/asset/fx/earth_cycle/evade_button_03.png")

var _btn: TextureRect
var _finger := -1       # -1 = tidak ada jari, -2 = mouse
var _player: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn = get_node_or_null("ButtonIcon") as TextureRect
	if _btn == null:
		_btn = TextureRect.new()
		_btn.name = "ButtonIcon"
		_btn.texture = TEX_NORMAL
		_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_btn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_btn.stretch_mode = TextureRect.STRETCH_SCALE
		_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_btn.size = Vector2(button_size, button_size)
		add_child(_btn)
		var vs := get_viewport_rect().size
		_btn.position = vs - _btn.size - Vector2(margin, margin)
	_btn.visible = false


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	var show_btn: bool = _player != null and (_touch_mode() or always_show) \
		and _player.has_evade() and _player.is_physics_processing()
	_btn.visible = show_btn
	if not show_btn:
		_release()
		return
	if _finger != -1:
		_btn.texture = TEX_PRESSED
	elif _player.evade_cooldown_ratio() > 0.0:
		_btn.texture = TEX_COOLDOWN
	else:
		_btn.texture = TEX_NORMAL


func _touch_mode() -> bool:
	return DisplayServer.is_touchscreen_available()


func _hit(pos: Vector2) -> bool:
	return _btn.get_global_rect().grow(12.0).has_point(pos)


func _press() -> void:
	Input.action_press("evade")


func _release() -> void:
	if _finger != -1:
		_finger = -1
		Input.action_release("evade")


func _input(event: InputEvent) -> void:
	if _btn == null or not _btn.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and _hit(event.position):
			_finger = event.index
			_press()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _finger == -1 and _hit(event.position):
			_finger = -2
			_press()
			get_viewport().set_input_as_handled()
		elif not event.pressed and _finger == -2:
			_release()
			get_viewport().set_input_as_handled()

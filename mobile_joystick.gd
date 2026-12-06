
extends Control

@onready var base: TextureRect = $Base
@onready var knob: TextureRect = $Knob

var direction: Vector2 = Vector2.ZERO
var active_touch: int = -1
var mouse_active: bool = false
var radius: float = 40.0

func _ready():
	var screen_size = get_viewport_rect().size

	base.position = Vector2(
		40,
		screen_size.y - base.size.y - 40
	)

	radius = min(base.size.x, base.size.y) * 0.35
	reset_joystick()


func _input(event):

	if event is InputEventScreenTouch:
		if event.pressed:
			if base.get_global_rect().has_point(event.position):
				active_touch = event.index
				move_knob(event.position)

		elif event.index == active_touch:
			reset_joystick()

	elif event is InputEventScreenDrag:
		if event.index == active_touch:
			move_knob(event.position)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:

			if event.pressed:
				if base.get_global_rect().has_point(event.position):
					mouse_active = true
					move_knob(event.position)

			elif mouse_active:
				mouse_active = false
				reset_joystick()

	elif event is InputEventMouseMotion:
		if mouse_active:
			move_knob(event.position)


func move_knob(screen_position: Vector2):

	var center = base.position + base.size / 2
	var local_position = get_global_transform_with_canvas().affine_inverse() * screen_position

	var offset = (local_position - center).limit_length(radius)

	direction = offset / radius

	knob.position = center + offset - knob.size / 2


func reset_joystick():

	direction = Vector2.ZERO

	knob.position = base.position + (base.size - knob.size) / 2

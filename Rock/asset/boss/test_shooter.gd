extends Node2D
## SEMENTARA untuk menguji proyektil. Hapus setelah boss jadi.

@export var projectile_scene: PackedScene
@export var fire_interval := 2.0
@export var projectile_speed := 120.0

var _player: Node2D
var _t := 1.0


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	_t -= delta
	if _t > 0.0 or projectile_scene == null:
		return
	_t = fire_interval
	var p = projectile_scene.instantiate()
	p.direction = (_player.global_position - global_position).normalized()
	p.speed = projectile_speed
	p.shooter = self
	get_parent().add_child(p)
	p.global_position = global_position

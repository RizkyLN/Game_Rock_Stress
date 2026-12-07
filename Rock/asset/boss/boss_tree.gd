extends Node2D
## Boss pohon. Menembak proyektil yang bisa di-counter. Kalah setelah max_hits pantulan.

signal defeated

@export var projectile_scene: PackedScene
## Jumlah pantulan proyektil sampai boss kalah
@export var max_hits := 15
## Jeda antar tembakan (detik)
@export var fire_interval := 3.0
@export var projectile_speed := 110.0

enum State { IDLE, TELEGRAPH, SHOOT, HURT, DEFEATED }

var _state := State.IDLE
var _hits := 0
var _timer := 2.0
var _player: Node2D

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var mouth: Marker2D = $MouthPoint
@onready var hit_point: Marker2D = $HitPoint


func _ready() -> void:
	sprite.animation_finished.connect(_on_anim_finished)
	sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	if _state != State.IDLE:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	if "is_dead" in _player and _player.is_dead:
		return
	_timer -= delta
	if _timer <= 0.0:
		_state = State.TELEGRAPH
		sprite.play(&"shoot_telegraph")


func _on_anim_finished() -> void:
	match sprite.animation:
		&"shoot_telegraph":
			_state = State.SHOOT
			sprite.play(&"shoot")
			_fire()
		&"shoot", &"hurt":
			_back_to_idle()
		&"defeated":
			print("BOSS KALAH")
			defeated.emit()


func _back_to_idle() -> void:
	_state = State.IDLE
	_timer = fire_interval
	sprite.play(&"idle")


func _fire() -> void:
	if projectile_scene == null or _player == null:
		return
	var from := mouth.global_position
	var p = projectile_scene.instantiate()
	p.direction = (_player.global_position - from).normalized()
	p.speed = projectile_speed
	p.shooter = self
	get_parent().add_child(p)
	p.global_position = from


# Titik yang dituju proyektil pantulan
func get_hit_point() -> Vector2:
	return hit_point.global_position


# Dipanggil proyektil pantulan yang mengenai boss
func on_counter_hit() -> void:
	if _state == State.DEFEATED:
		return
	_hits += 1
	print("Boss kena: ", _hits, "/", max_hits)
	if _hits >= max_hits:
		_state = State.DEFEATED
		sprite.play(&"defeated")
		return
	_state = State.HURT                       # meringis dan memotong tembakan yang sedang berjalan
	sprite.play(&"hurt")

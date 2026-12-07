extends Area2D
## Proyektil boss. Terbang lurus. Kena Rock = Rock mati. Kena dinding = hilang.
## Rock yang sedang Evade di dekatnya MENANGKAP proyektil (jadi cyan, tertahan di Rock).
## Tahap 9C: setelah tertahan, dilempar balik ke pengirim.

## Kecepatan terbang (piksel/detik)
@export var speed := 120.0
## Jarak terbang maksimum sebelum hilang (piksel)
@export var max_distance := 900.0
## Lama proyektil tertahan di dekat Rock sebelum dilempar (detik)
@export var hold_time := 0.35

enum State { FLYING, HELD, DONE }

var direction := Vector2.RIGHT      # diisi oleh penembak sebelum add_child
var shooter: Node2D                 # pengirim (boss); dipakai untuk lempar balik nanti
var _state := State.FLYING
var _dist := 0.0
var _holder: Node2D
var _hold_left := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hit_fx: AnimatedSprite2D = $HitFx
@onready var catch_zone: Area2D = $CatchZone


func _ready() -> void:
	sprite.play(&"orange")
	hit_fx.visible = false
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	match _state:
		State.FLYING:
			_fly(delta)
		State.HELD:
			_hold(delta)


func _fly(delta: float) -> void:
	var step := direction * speed * delta
	global_position += step
	_dist += step.length()
	if _dist >= max_distance:
		queue_free()
		return
	# Rock yang sedang Evade di dekat proyektil = menangkap
	for body in catch_zone.get_overlapping_bodies():
		if body.has_method("is_evading") and body.is_evading():
			_catch(body)
			return


func _catch(rock: Node2D) -> void:
	_state = State.HELD
	_holder = rock
	_hold_left = hold_time
	set_deferred("monitoring", false)            # tidak lagi melukai
	catch_zone.set_deferred("monitoring", false)
	sprite.play(&"cyan")


func _hold(delta: float) -> void:
	if not is_instance_valid(_holder) or ("is_dead" in _holder and _holder.is_dead):
		_pop()
		return
	global_position = _holder.global_position + Vector2(0, -14)   # melayang di atas Rock
	_hold_left -= delta
	if _hold_left <= 0.0:
		_pop()      # SEMENTARA (9B): pecah. Di 9C diganti dengan lempar balik.


func _pop() -> void:
	if _state == State.DONE:
		return
	_state = State.DONE
	sprite.visible = false
	hit_fx.visible = true
	hit_fx.play(&"hit_cyan")
	await hit_fx.animation_finished
	queue_free()


func _on_body_entered(body: Node) -> void:
	if _state != State.FLYING:
		return
	# Rock yang sedang mati atau kebal sesaat: proyektil lewat saja
	if body.has_method("can_be_hit") and not body.can_be_hit():
		return
	_state = State.DONE
	set_deferred("monitoring", false)
	sprite.visible = false
	if body.has_method("die"):
		body.die(global_position - direction * 16.0)
	hit_fx.visible = true
	hit_fx.play(&"hit_orange")
	await hit_fx.animation_finished
	queue_free()

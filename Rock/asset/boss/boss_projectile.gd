extends Area2D
## Proyektil boss. Terbang lurus. Kena Rock = Rock mati. Kena dinding = hilang.
## Rock yang sedang Evade di dekatnya MENANGKAP proyektil (cyan, tertahan di atas Rock),
## lalu Rock melemparnya balik ke pengirim (shooter).

## Kecepatan terbang (piksel/detik)
@export var speed := 120.0
## Jarak terbang maksimum sebelum hilang (piksel)
@export var max_distance := 900.0
## Kecepatan saat dilempar balik ke pengirim
@export var return_speed := 260.0
## Jarak ke titik kena pengirim yang dianggap mengenai (piksel)
@export var hit_radius := 20.0

const COUNTER_HIT_SFX_PATH := "res://Rock/asset/audio/sfx/boss/counter_hit_boss.ogg"
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var hit_volume_db: float = 0.0

enum State { FLYING, HELD, RETURNING, DONE }

var direction := Vector2.RIGHT      # diisi oleh penembak sebelum add_child
var shooter: Node2D                 # pengirim (boss)
var _state := State.FLYING
var _dist := 0.0
var _holder: Node2D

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
			_hold()
		State.RETURNING:
			_return_fly(delta)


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
	if not rock.has_method("start_counter") or not rock.start_counter(self):
		return
	_state = State.HELD
	_holder = rock
	set_deferred("monitoring", false)           # tidak lagi melukai
	catch_zone.set_deferred("monitoring", false)
	sprite.play(&"cyan")


func _hold() -> void:
	if not is_instance_valid(_holder) or ("is_dead" in _holder and _holder.is_dead):
		_pop()
		return
	global_position = _holder.global_position + Vector2(0, -14)     # melayang di atas Rock


# Dipanggil Rock saat animasi lempar mencapai titik lepas
func throw_back() -> void:
	if _state != State.HELD:
		return
	_state = State.RETURNING
	_dist = 0.0
	set_deferred("monitoring", true)             # supaya pecah saat kena dinding
	if not is_instance_valid(shooter):
		direction = -direction


func _return_fly(delta: float) -> void:
	if is_instance_valid(shooter):
		var aim: Vector2 = shooter.global_position
		if shooter.has_method("get_hit_point"):
			aim = shooter.get_hit_point()
		if global_position.distance_to(aim) <= hit_radius:
			_hit_shooter()
			return
		direction = (aim - global_position).normalized()       # selalu menuju pengirim
	var step := direction * return_speed * delta
	global_position += step
	_dist += step.length()
	if _dist >= max_distance:
		queue_free()


func _hit_shooter() -> void:
	_play_hit_sfx()
	if is_instance_valid(shooter) and shooter.has_method("on_counter_hit"):
		shooter.on_counter_hit()
	_pop()


func _play_hit_sfx() -> void:
	if not ResourceLoader.exists(COUNTER_HIT_SFX_PATH):
		return
	var host: Node = get_parent()
	if host == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = load(COUNTER_HIT_SFX_PATH) as AudioStream
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	p.volume_db = hit_volume_db
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()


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
	if is_instance_valid(shooter) and (body == shooter or shooter.is_ancestor_of(body)):
		return
	if _state == State.RETURNING:
		if body.has_method("can_be_hit"):
			return                                # Rock sendiri: abaikan
		_pop()                                    # dinding/pohon
		return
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

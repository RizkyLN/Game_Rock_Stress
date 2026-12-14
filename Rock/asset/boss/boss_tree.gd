extends CharacterBody2D
## Boss pohon. Menembak proyektil yang bisa di-counter. Kalah setelah max_hits pantulan.

signal defeated
signal hp_changed(current_hp: int, max_hp: int)

@export var projectile_scene: PackedScene
## Jumlah pantulan proyektil sampai boss kalah
@export var max_hits := 15
## Jeda istirahat antar serangan (detik)
@export var fire_interval := 3.0
@export var projectile_speed := 110.0
## Jika true, Boss tersembunyi & diam di awal sampai dibangunkan oleh BossMound
@export var start_dormant: bool = false
@export_group("Serangan Ranting")
## Lama jalur merah mengikuti gerak Rock sebelum mengunci arah (detik)
@export var telegraph_time: float = 0.75
## Lama jalur merah diam mengunci arah tepat sebelum ranting menusuk (detik)
@export var lock_time: float = 0.25
## Jeda tambahan setelah ranting selesai menusuk sebelum kembali idle (detik)
@export var strike_recover_time: float = 0.15
## Ketebalan hitbox ranting tusuk (piksel lokal sebelum skala ThrustPivot)
@export var thrust_hit_width: float = 14.0
## Radius horizontal & vertikal hitbox sapuan 360° (mengikuti perspektif 3/4)
@export var spin_radius_x: float = 144.0
@export var spin_radius_y: float = 80.0
## Ketebalan hitbox cabang saat berputar 360° (piksel)
@export var spin_hit_thickness: float = 20.0

@export_group("Bobot Serangan")
@export var weight_shoot: float = 1.0
@export var weight_thrust: float = 1.0
@export var weight_sweep: float = 1.0
@export_group("Gerak Mengejar")
## Kecepatan boss saat mengejar Rock (piksel/detik; kecepatan Rock = 100)
@export var move_speed: float = 48.0
## Jarak berhenti agar boss tidak terus mendorong badan Rock (piksel)
@export var stop_distance: float = 80.0
## Batas jarak terjauh dari titik tengah arena agar boss tidak keluar gerbang (piksel)
@export var max_chase_radius: float = 220.0

@export_group("Fase Pertarungan")
## Aktifkan pembukaan jurus bertahap sesuai jumlah pantulan (matikan jika ingin tes semua jurus dari awal)
@export var use_phases: bool = true
## Jumlah pantulan untuk masuk Fase 2 (mulai memakai Tusukan Ranting; 0..5 hanya Tembak)
@export var phase2_hits: int = 6
## Jumlah pantulan untuk masuk Fase 3 (mulai memakai Sapuan Ranting & jeda lebih cepat)
@export var phase3_hits: int = 11
## Jeda antar serangan pada Fase 1, 2, dan 3 (detik)
@export var phase1_interval: float = 2.8
@export var phase2_interval: float = 2.2
@export var phase3_interval: float = 1.75
## Batas maksimal serangan ranting berturut-turut sebelum boss wajib menembak bola oranye
@export var max_non_shoot_streak: int = 2

@export_group("Audio Boss")
## Lama suara boss kalah bunyi penuh sebelum mulai mengecil (detik)
@export var defeated_sfx_hold: float = 1.2
## Lama fade-out suara boss kalah di akhir (detik)
@export var defeated_sfx_fade: float = 1.2

# Panjang terlihat ranting per frame (frame 0..7) pada sheet 320x64
const THRUST_FRAME_LENGTHS: Array[float] = [58.0, 130.0, 220.0, 298.0, 298.0, 298.0, 210.0, 100.0]
# Sudut rotasi (derajat) untuk frame aktif putaran 360° (frame index 14..23)
const SPIN_ACTIVE_START := 14
const SPIN_ACTIVE_END := 23
const SPIN_FRAME_ANGLES: Array[float] = [18.0, 56.0, 94.0, 134.0, 174.0, 214.0, 254.0, 294.0, 330.0, 360.0]

# --- BAGIAN BARU TAHAP 2: Daftar jenis serangan & State yang lebih rapi ---
enum AttackType { SHOOT, THRUST, SWEEP }
enum State { DORMANT, IDLE, ATTACKING, HURT, DEFEATED }

var _state: State = State.IDLE
var _hits := 0
var _timer := 2.0
var _player: Node2D
var _action_id := 0 # Nomor tiket untuk membatalkan serangan saat boss kena counter

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var mouth: Marker2D = $MouthPoint
@onready var hit_point: Marker2D = $HitPoint
@onready var branch_point: Marker2D = $BranchPoint
@onready var warning_icon: AnimatedSprite2D = $WarningIcon
@onready var thrust_pivot: Node2D = $BranchPoint/ThrustPivot
@onready var thrust_lane: AnimatedSprite2D = $BranchPoint/ThrustPivot/ThrustLane
@onready var thrust_branch: AnimatedSprite2D = $BranchPoint/ThrustPivot/ThrustBranch
@onready var thrust_hit_area: Area2D = $BranchPoint/ThrustPivot/ThrustHitArea
@onready var thrust_hit_shape: CollisionShape2D = $BranchPoint/ThrustPivot/ThrustHitArea/CollisionShape2D
@onready var spin_warning: AnimatedSprite2D = $SpinWarning
@onready var spin_sprite: AnimatedSprite2D = $SpinSprite
@onready var sweep_pivot: Node2D = $BranchPoint/SweepPivot
@onready var sweep_hit_area: Area2D = $BranchPoint/SweepPivot/SweepHitArea
@onready var sweep_hit_shape: CollisionShape2D = $BranchPoint/SweepPivot/SweepHitArea/CollisionShape2D
@onready var shoot_sfx: AudioStreamPlayer2D = $SFX/ShootSfx
@onready var warning_sfx: AudioStreamPlayer2D = $SFX/WarningSfx
@onready var thrust_sfx: AudioStreamPlayer2D = $SFX/ThrustSfx
@onready var spin_extend_sfx: AudioStreamPlayer2D = $SFX/SpinExtendSfx
@onready var spin_sweep_sfx: AudioStreamPlayer2D = $SFX/SpinSweepSfx
@onready var hurt_sfx: AudioStreamPlayer2D = $SFX/HurtSfx
@onready var defeated_sfx: AudioStreamPlayer2D = $SFX/DefeatedSfx
@onready var footstep_sfx: AudioStreamPlayer2D = $SFX/FootstepSfx

var _tracking_player := false # true = jalur merah terus memutar ke arah Rock
var _thrust_hit_active := false # true = ranting sedang mematikan
var _sweep_hit_active := false # true = sapuan ranting sedang mematikan
var _home_pos: Vector2
var _non_shoot_streak := 0
var _spin_extend_played := false
var _spin_sweep_played := false
var _defeated_sfx_tween: Tween

func _ready() -> void:
	_home_pos = global_position
	add_to_group("boss")
	sprite.animation_finished.connect(_on_anim_finished)
	thrust_branch.frame_changed.connect(_on_thrust_frame_changed)
	spin_sprite.frame_changed.connect(_on_spin_frame_changed)
	defeated_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	footstep_sfx.finished.connect(_on_footstep_finished)
	_cancel_attack_fx()
	if start_dormant:
		_state = State.DORMANT
		sprite.visible = false # BUKAN visible = false, agar child BossMound tetap tampil!
		var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cs:
			cs.disabled = true
	else:
		sprite.play(&"idle")


## Munculkan wujud Boss berdiri diam (saat pop-up "BOSS MUNCUL" sedang tampil)
func show_awakened_pose() -> void:
	visible = true
	sprite.visible = true
	sprite.play(&"idle")


## Aktifkan collision & AI Boss untuk mulai mengejar dan menyerang Rock
func activate_boss(initial_delay: float = 1.0) -> void:
	visible = true
	sprite.visible = true
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs:
		cs.set_deferred("disabled", false)
	_state = State.IDLE
	_timer = initial_delay
	sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	if _tracking_player and _player != null and is_instance_valid(_player):
		_aim_thrust_at(_player.global_position)
	if _thrust_hit_active:
		for body in thrust_hit_area.get_overlapping_bodies():
			if body.has_method("can_be_hit") and body.can_be_hit():
				body.die(branch_point.global_position)
				break
	if _sweep_hit_active:
		for body in sweep_hit_area.get_overlapping_bodies():
			if body.has_method("can_be_hit") and body.can_be_hit():
				body.die(branch_point.global_position)
				break
	if _state != State.IDLE:
		velocity = Vector2.ZERO
		_set_footstep_playing(false)
		return
	if _player == null or not is_instance_valid(_player):
		_set_footstep_playing(false)
		_player = get_tree().get_first_node_in_group("player")
		return
	if "is_dead" in _player and _player.is_dead:
		velocity = Vector2.ZERO
		_set_footstep_playing(false)
		if sprite.animation == &"walk":
			sprite.play(&"idle")
		return

	_chase_player()

	_timer -= delta
	if _timer <= 0.0:
		velocity = Vector2.ZERO
		_set_footstep_playing(false)
		_start_next_attack()


# Menunggu sekian detik; mengembalikan false kalau aksi sudah dibatalkan (misal kena hit)
func _wait(seconds: float, id: int) -> bool:
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and id == _action_id


func get_phase() -> int:
	if _hits < phase2_hits:
		return 1
	if _hits < phase3_hits:
		return 2
	return 3


func _current_interval() -> float:
	if not use_phases:
		return fire_interval
	match get_phase():
		1:
			return phase1_interval
		2:
			return phase2_interval
		_:
			return phase3_interval


func _current_move_speed() -> float:
	if not use_phases:
		return move_speed
	match get_phase():
		1:
			return move_speed
		2:
			return move_speed * 1.15
		_:
			return move_speed * 1.3


func _current_projectile_speed() -> float:
	if not use_phases or get_phase() < 3:
		return projectile_speed
	return projectile_speed * 1.15


# Memilih serangan berikutnya berdasarkan fase pertarungan dan bobot masing-masing
func _pick_attack() -> AttackType:
	var w_shoot: float = maxf(0.0, weight_shoot)
	var w_thrust: float = maxf(0.0, weight_thrust)
	var w_sweep: float = maxf(0.0, weight_sweep)

	if use_phases:
		var phase: int = get_phase()
		if phase == 1:
			w_shoot = maxf(0.1, w_shoot)
			w_thrust = 0.0
			w_sweep = 0.0
		elif phase == 2:
			w_sweep = 0.0

	if w_shoot > 0.0 and _non_shoot_streak >= max_non_shoot_streak:
		_non_shoot_streak = 0
		return AttackType.SHOOT

	var chosen: AttackType = AttackType.SHOOT
	var total: float = w_shoot + w_thrust + w_sweep
	if total > 0.0:
		var roll: float = randf() * total
		if roll < w_shoot:
			chosen = AttackType.SHOOT
		elif roll < w_shoot + w_thrust:
			chosen = AttackType.THRUST
		else:
			chosen = AttackType.SWEEP

	if chosen == AttackType.SHOOT:
		_non_shoot_streak = 0
	else:
		_non_shoot_streak += 1
	return chosen


func _start_next_attack() -> void:
	_action_id += 1
	var id: int = _action_id
	_state = State.ATTACKING
	var kind: AttackType = _pick_attack()
	match kind:
		AttackType.SHOOT:
			await _do_shoot_attack(id)
		AttackType.THRUST:
			await _do_thrust_attack(id)
		AttackType.SWEEP:
			await _do_sweep_attack(id)


# Jurus 1: Tembakan proyektil oranye (perilaku sama persis seperti sebelumnya)
func _do_shoot_attack(id: int) -> void:
	sprite.play(&"shoot_telegraph")
	await sprite.animation_finished
	if id != _action_id or _state != State.ATTACKING:
		return
	sprite.play(&"shoot")
	_fire()
	await sprite.animation_finished
	if id != _action_id or _state != State.ATTACKING:
		return
	_back_to_idle()


func _on_anim_finished() -> void:
	match sprite.animation:
		&"hurt":
			if _state == State.HURT:
				_back_to_idle()
		&"defeated":
			print("BOSS KALAH")
			defeated.emit()


func _back_to_idle() -> void:
	_state = State.IDLE
	_timer = _current_interval()
	sprite.play(&"idle")


# Tempat mereset efek visual serangan saat boss dipotong di tengah jalan
func _cancel_attack_fx() -> void:
	_tracking_player = false
	_thrust_hit_active = false
	_sweep_hit_active = false
	warning_icon.visible = false
	warning_icon.stop()
	thrust_lane.visible = false
	thrust_lane.stop()
	thrust_branch.visible = false
	thrust_branch.stop()
	spin_warning.visible = false
	spin_warning.stop()
	spin_sprite.visible = false
	spin_sprite.stop()
	sprite.visible = true
	_set_footstep_playing(false)
	warning_sfx.stop()
	spin_extend_sfx.stop()
	spin_sweep_sfx.stop()


# --- BAGIAN LAMA (TETAP SAMA): _fire, get_hit_point, on_counter_hit ---
func _fire() -> void:
	if projectile_scene == null:
		push_warning("BossTree: Projectile Scene belum diisi di Inspector")
		return
	if _player == null:
		return
	if shoot_sfx and shoot_sfx.stream != null:
		shoot_sfx.play()
	var from := mouth.global_position
	var p = projectile_scene.instantiate()
	p.direction = (_player.global_position - from).normalized()
	p.speed = _current_projectile_speed()
	p.shooter = self
	get_parent().add_child(p)
	p.global_position = from


func get_hit_point() -> Vector2:
	return hit_point.global_position


func _clear_active_projectiles() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	for c in parent_node.get_children():
		if c != self and "shooter" in c and c.shooter == self:
			c.queue_free()


func on_counter_hit() -> void:
	if _state == State.DEFEATED or _state == State.DORMANT:
		return
	_action_id += 1 # Batalkan serangan apa pun yang sedang berjalan!
	_cancel_attack_fx()
	_hits += 1
	hp_changed.emit(maxi(0, max_hits - _hits), max_hits)
	print("Boss kena: ", _hits, "/", max_hits)
	if _hits >= max_hits:
		_state = State.DEFEATED
		velocity = Vector2.ZERO
		var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cs:
			cs.set_deferred("disabled", true)
		_clear_active_projectiles()
		_play_defeated_sfx_with_fade()
		sprite.play(&"defeated")
		return
	_state = State.HURT
	if hurt_sfx and hurt_sfx.stream != null:
		hurt_sfx.play()
	sprite.play(&"hurt")
	
	# Memutar poros ranting ke posisi target; membalik vertikal kalau menghadap kiri
func _aim_thrust_at(target_pos: Vector2) -> void:
	var angle: float = (target_pos - branch_point.global_position).angle()
	thrust_pivot.rotation = angle
	thrust_branch.scale.y = -1.0 if absf(angle) > PI * 0.5 else 1.0


# Mengatur panjang kotak hitbox dari pangkal (0, 0) ke ujung ranting pada frame ke-f
func _update_thrust_hitbox(frame_idx: int) -> void:
	var idx: int = clampi(frame_idx, 0, THRUST_FRAME_LENGTHS.size() - 1)
	# Dikurangi 16 karena offset pangkal gambar digeser -16 px
	var length: float = maxf(16.0, THRUST_FRAME_LENGTHS[idx] - 16.0)
	var rect := thrust_hit_shape.shape as RectangleShape2D
	if rect:
		rect.size = Vector2(length, thrust_hit_width)
	# Pusat RectangleShape2D ada di tengahnya, jadi geser setengah panjang agar pangkalnya tetap di 0
	thrust_hit_shape.position = Vector2(length * 0.5, 0.0)


func _on_thrust_frame_changed() -> void:
	if _thrust_hit_active and thrust_branch.animation == &"thrust":
		_update_thrust_hitbox(thrust_branch.frame)


# Jurus 2: Tusukan Ranting (Telegraph melacak -> Kunci arah -> Tusuk -> Kembali Idle)
func _do_thrust_attack(id: int) -> void:
	if _player != null and is_instance_valid(_player):
		_aim_thrust_at(_player.global_position)

	# 1. Telegraph: mata boss merah, ikon peringatan & jalur merah menyala sambil mengikuti Rock
	sprite.play(&"thrust_telegraph")
	warning_icon.visible = true
	warning_icon.play(&"warn")
	if warning_sfx and warning_sfx.stream != null:
		warning_sfx.play()
	thrust_lane.visible = true
	thrust_lane.play(&"lane")
	_tracking_player = true

	if not await _wait(telegraph_time, id):
		return

	# 2. Kunci arah 0,25 detik sebelum menyerang supaya Rock sempat menghindar!
	_tracking_player = false
	if not await _wait(lock_time, id):
		return

	# 3. Menusuk! Jalur peringatan hilang, ranting keluar & hitbox aktif
	warning_icon.visible = false
	warning_icon.stop()
	warning_sfx.stop()
	thrust_lane.visible = false
	thrust_lane.stop()

	sprite.play(&"thrust_strike")
	thrust_branch.visible = true
	thrust_branch.frame = 0
	_update_thrust_hitbox(0)
	_thrust_hit_active = true
	thrust_branch.play(&"thrust")
	if thrust_sfx and thrust_sfx.stream != null:
		thrust_sfx.play()

	await thrust_branch.animation_finished
	if id != _action_id or _state != State.ATTACKING:
		return

	# 4. Ranting sudah tertarik masuk: matikan hitbox, jeda sebentar, kembali idle
	_thrust_hit_active = false
	thrust_branch.visible = false
	if not await _wait(strike_recover_time, id):
		return
	_back_to_idle()


# Menyesuaikan sudut & panjang batang hitbox sesuai frame putaran 360° (perspektif 3/4)
func _update_spin_hitbox(frame_idx: int) -> void:
	if frame_idx < SPIN_ACTIVE_START or frame_idx > SPIN_ACTIVE_END:
		_sweep_hit_active = false
		return
	var step: int = frame_idx - SPIN_ACTIVE_START
	var rad: float = deg_to_rad(SPIN_FRAME_ANGLES[step])
	var tip := Vector2(cos(rad) * spin_radius_x, sin(rad) * spin_radius_y)
	sweep_pivot.rotation = tip.angle()
	var rect := sweep_hit_shape.shape as RectangleShape2D
	if rect:
		rect.size = Vector2(tip.length() * 2.0, spin_hit_thickness)
	sweep_hit_shape.position = Vector2.ZERO
	_sweep_hit_active = true


func _on_spin_frame_changed() -> void:
	if not spin_sprite.visible or _state != State.ATTACKING:
		return
	var f: int = spin_sprite.frame
	# Lingkaran peringatan merah tampil selama fase persiapan (frame 1..13), hilang saat mulai berputar
	if f >= 1 and f <= 13:
		if not spin_warning.visible:
			spin_warning.visible = true
			spin_warning.play(&"warn")
	else:
		if spin_warning.visible:
			spin_warning.visible = false
			spin_warning.stop()
	if f >= 5 and not _spin_extend_played:
		_spin_extend_played = true
		if spin_extend_sfx and spin_extend_sfx.stream != null:
			spin_extend_sfx.play()
	if f >= SPIN_ACTIVE_START and not _spin_sweep_played:
		_spin_sweep_played = true
		warning_sfx.stop()
		if spin_sweep_sfx and spin_sweep_sfx.stream != null:
			spin_sweep_sfx.play()
	_update_spin_hitbox(f)


# Jurus 3: Spin Sweep 360° (Persiapan + Cabang Default Memanjang -> 1x Putar Penuh -> Tarik Kembali)
func _do_sweep_attack(id: int) -> void:
	_spin_extend_played = false
	_spin_sweep_played = false
	warning_icon.visible = true
	warning_icon.play(&"warn")
	if warning_sfx and warning_sfx.stream != null:
		warning_sfx.play()

	# Tukar visual ke SpinSprite (titik kaki sama persis, jadi tidak bergeser)
	sprite.visible = false
	spin_sprite.visible = true
	spin_sprite.stop()
	spin_sprite.frame = 0
	spin_sprite.play(&"spin_sweep")
	_on_spin_frame_changed()

	await spin_sprite.animation_finished
	if id != _action_id or _state != State.ATTACKING:
		return

	# Matikan semua efek spin & kembalikan sprite utama
	_sweep_hit_active = false
	warning_icon.visible = false
	warning_icon.stop()
	warning_sfx.stop()
	spin_warning.visible = false
	spin_warning.stop()
	spin_sprite.visible = false
	sprite.visible = true

	if not await _wait(strike_recover_time, id):
		return
	_back_to_idle()

# Mengejar Rock selama belum menyerang; berhenti jika sudah dekat atau di tepi batas arena
func _chase_player() -> void:
	var to_player: Vector2 = _player.global_position - global_position
	var dist_to_player: float = to_player.length()

	# Kalau sudah cukup dekat dengan Rock, berhenti berdiri
	if dist_to_player <= stop_distance:
		velocity = Vector2.ZERO
		_set_footstep_playing(false)
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		return

	var dir: Vector2 = to_player / dist_to_player
	# Kalau sudah mentok batas arena dan arah Rock makin keluar arena, tahan di tepi
	var from_home: Vector2 = global_position - _home_pos
	if from_home.length() >= max_chase_radius and from_home.dot(dir) > 0.0:
		velocity = Vector2.ZERO
		_set_footstep_playing(false)
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		return

	velocity = dir * _current_move_speed()
	if sprite.animation != &"walk":
		sprite.play(&"walk")
	_set_footstep_playing(true)
	move_and_slide()


func _set_footstep_playing(active: bool) -> void:
	if footstep_sfx == null or footstep_sfx.stream == null:
		return
	if active:
		if not footstep_sfx.playing:
			footstep_sfx.play()
	else:
		if footstep_sfx.playing:
			footstep_sfx.stop()


func _on_footstep_finished() -> void:
	if _state == State.IDLE and sprite.animation == &"walk" and footstep_sfx.stream != null:
		footstep_sfx.play()


func _play_defeated_sfx_with_fade() -> void:
	if defeated_sfx == null or defeated_sfx.stream == null:
		return
	if _defeated_sfx_tween != null and _defeated_sfx_tween.is_valid():
		_defeated_sfx_tween.kill()
	var base_vol: float = defeated_sfx.volume_db
	defeated_sfx.stop()
	defeated_sfx.play()
	_defeated_sfx_tween = create_tween()
	_defeated_sfx_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_defeated_sfx_tween.tween_interval(defeated_sfx_hold)
	_defeated_sfx_tween.tween_property(defeated_sfx, "volume_db", -45.0, defeated_sfx_fade) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_defeated_sfx_tween.tween_callback(func() -> void:
		if is_instance_valid(defeated_sfx):
			defeated_sfx.stop()
			defeated_sfx.volume_db = base_vol
	)

extends Node2D
## Pelatih Dewi di Tutorial Room: menyapa Rock, melempar bola proyektil oranye
## untuk latihan Evade + Counter, lalu membuka ReturnPortal setelah berhasil menangkis.

signal training_completed

@export var projectile_scene: PackedScene = preload("res://Rock/asset/boss/boss_projectile.tscn")
## Jumlah tangkisan berhasil sampai portal keluar terbuka
@export var required_counters: int = 3
## Jeda antar tembakan latihan (detik)
@export var fire_interval: float = 2.8
## Kecepatan proyektil latihan (sedikit lebih ramah dari boss)
@export var projectile_speed: float = 100.0
## Node ReturnPortal yang akan dibuka setelah latihan selesai
@export var portal_path: NodePath

@export_group("Dialog")
@export_multiline var intro_pages: Array[String] = [
	"Selamat datang di taman suciku, penjelajah.",
	"Tekan Evade tepat saat proyektil oranye mendekat untuk menangkap dan memantulkannya.",
	"Cobalah tangkis ini, penjelajah!"
]
@export_multiline var complete_pages: Array[String] = [
	"Bagus sekali, penjelajah! Kau telah menguasai Earth Cycle.",
	"Masuklah ke portal di selatan untuk kembali menghadapi penjaga hutan."
]

@onready var _aura: AnimatedSprite2D = $AuraSprite
@onready var _statue: Sprite2D = $StatueSprite
@onready var _cast_point: Marker2D = $CastPoint
@onready var _hit_point: Marker2D = $HitPoint

var _player: Node2D
var _active := false
var _completed := false
var _hits := 0
var _timer := 1.0


func _ready() -> void:
	if _aura:
		_aura.play(&"aura")
	_start_intro.call_deferred()


func _start_intro() -> void:
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if not intro_pages.is_empty():
		var box := DialogBox.create()
		box.name = "TutorialIntroDialog"
		add_child(box)
		box.show_dialog(intro_pages, "goddess", "GODDESS", true, true)
		await box.finished
		box.queue_free()
	if not is_inside_tree():
		return
	_active = true
	_timer = 0.8


func _physics_process(delta: float) -> void:
	if not _active or _completed:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	if "is_dead" in _player and _player.is_dead:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = fire_interval
		_fire_training_projectile()


func _fire_training_projectile() -> void:
	if projectile_scene == null or _player == null:
		return
	_flash_statue(Color(1.25, 0.95, 0.7, 1.0))
	var from: Vector2 = _cast_point.global_position
	var p = projectile_scene.instantiate()
	p.direction = (_player.global_position - from).normalized()
	p.speed = projectile_speed
	p.shooter = self
	get_parent().add_child(p)
	p.global_position = from


# Dipanggil boss_projectile.gd saat proyektil pantulan kembali ke Dewi
func get_hit_point() -> Vector2:
	return _hit_point.global_position


# Dipanggil boss_projectile.gd saat pantulan Rock mengenai Dewi
func on_counter_hit() -> void:
	if _completed:
		return
	_hits += 1
	_flash_statue(Color(0.55, 1.35, 1.35, 1.0))
	print("Latihan counter berhasil: ", _hits, "/", required_counters)
	if _hits >= required_counters:
		_finish_training()


func _finish_training() -> void:
	_completed = true
	_active = false
	_clear_training_projectiles()
	var portal := get_node_or_null(portal_path)
	if portal and portal.has_method("open_portal"):
		portal.open_portal()
	training_completed.emit()
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	if not complete_pages.is_empty():
		var box := DialogBox.create()
		box.name = "TutorialCompleteDialog"
		add_child(box)
		box.show_dialog(complete_pages, "goddess", "GODDESS", true, true)
		await box.finished
		box.queue_free()


func _clear_training_projectiles() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	for c in parent_node.get_children():
		if c != self and "shooter" in c and c.shooter == self:
			c.queue_free()


func _flash_statue(tint: Color) -> void:
	if _statue == null:
		return
	var tw := create_tween()
	tw.tween_property(_statue, "modulate", tint, 0.08)
	tw.tween_property(_statue, "modulate", Color.WHITE, 0.22)

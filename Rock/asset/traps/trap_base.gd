extends Node2D
## Dasar semua jebakan ROCK (dipakai lewat extends path, tanpa class_name).
## Tugasnya: mencari Rock dan mendengar sinyal "respawned" supaya jebakan
## kembali ke keadaan awal ketika Rock muncul lagi di checkpoint.
##
## Cara pakai di script jebakan:
##   extends "res://Rock/asset/traps/trap_base.gd"
##   func _ready(): setup_trap()   # lalu sambungkan sinyal milik jebakan itu
##   func reset_trap(): ...        # kembalikan ke keadaan awal

var player: Node2D


func setup_trap() -> void:
	player = get_tree().current_scene.find_child("player", true, false)
	if player and player.has_signal("respawned"):
		player.respawned.connect(reset_trap)
	else:
		push_warning("%s: Rock tidak ditemukan atau tidak punya sinyal respawned" % name)


# Diganti oleh tiap jebakan
func reset_trap() -> void:
	pass


# True kalau body adalah Rock dan boleh kena hit sekarang
func can_hit(body: Node) -> bool:
	return body.has_method("can_be_hit") and body.can_be_hit()

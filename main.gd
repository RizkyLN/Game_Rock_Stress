extends Node2D
## Root scene permainan (main.tscn).
## Di editor, Main memakai Level1 sebagai contoh. Saat game jalan, node Level1
## ditukar dengan level yang dipilih di Level Select (GameFlow.current_level).

const GameFlow := preload("res://Rock/scenes/game_flow.gd")

## Untuk tes cepat dari editor: isi 2 agar langsung main di Level 2 (0 = ikuti Level Select).
@export var debug_level := 0


func _enter_tree() -> void:
	# _enter_tree milik Main jalan SEBELUM anak-anaknya masuk tree,
	# jadi aman menukar level di sini (player & UI belum _ready).
	var lvl := debug_level if debug_level > 0 else GameFlow.current_level
	if lvl == 1 or not GameFlow.LEVELS.has(lvl):
		return
	var old := get_node_or_null("Level1")
	if old == null:
		return
	var path: String = GameFlow.LEVELS[lvl]
	if not ResourceLoader.exists(path):
		push_warning("Scene level %d tidak ditemukan: %s" % [lvl, path])
		return
	var lvl_node: Node2D = (load(path) as PackedScene).instantiate()
	lvl_node.position = old.position
	var idx := old.get_index()
	remove_child(old)
	old.free()
	add_child(lvl_node)
	move_child(lvl_node, idx)
	if debug_level > 0:
		GameFlow.current_level = lvl

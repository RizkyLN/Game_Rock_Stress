extends Node2D
## Root scene permainan (main.tscn).
## Di editor, Main memakai Level1 sebagai contoh. Saat game jalan, node Level1
## ditukar dengan level yang dipilih di Level Select (GameFlow.current_level).

const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const TUTORIAL_BGM_PATH := "res://Rock/asset/audio/bgm/10 - Lost Shrine.ogg"

## Untuk tes cepat dari editor: isi 2 agar langsung main di Level 2 (0 = ikuti Level Select).
@export var debug_level := 0
## Untuk tes cepat dari editor: centang agar langsung masuk ke Tutorial_Room.tscn
@export var debug_tutorial_room := false


func _enter_tree() -> void:
	# _enter_tree milik Main jalan SEBELUM anak-anaknya masuk tree,
	# jadi aman menukar level di sini (player & UI belum _ready).
	var target_path: String = ""
	if debug_tutorial_room:
		target_path = GameFlow.TUTORIAL_ROOM_SCENE
	elif GameFlow.next_scene_override != "":
		target_path = GameFlow.next_scene_override
		GameFlow.next_scene_override = ""
	else:
		var lvl: int = debug_level if debug_level > 0 else GameFlow.current_level
		if lvl == 1 or not GameFlow.LEVELS.has(lvl):
			return
		target_path = GameFlow.LEVELS[lvl]
		if debug_level > 0:
			GameFlow.current_level = lvl
	var bgm := get_node_or_null("BGM")
	if bgm and target_path == GameFlow.TUTORIAL_ROOM_SCENE:
		bgm.set("bgm_path", TUTORIAL_BGM_PATH)
	var old := get_node_or_null("Level1")
	if old == null:
		return
	if not ResourceLoader.exists(target_path):
		push_warning("Scene level tidak ditemukan: %s" % target_path)
		return
	var lvl_node: Node2D = (load(target_path) as PackedScene).instantiate()
	lvl_node.position = old.position
	var idx: int = old.get_index()
	remove_child(old)
	old.free()
	add_child(lvl_node)
	move_child(lvl_node, idx)

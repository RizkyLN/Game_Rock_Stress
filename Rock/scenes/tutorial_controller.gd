extends Node2D
## Mengatur alur tutorial di Level 1 menggunakan DialogBox (tema Guide) dan panah penunjuk:
## 1. Pesan cara menggerakkan Rock di PC (WASD) atau Android (Joystick).
## 2. Mengarahkan & memaksa player untuk menghidupkan checkpoint pertama (dengan panah penunjuk).
## 3. Setelah checkpoint pertama aktif: pesan hati-hati terhadap benda/jebakan & jangan menyerah jika gagal.

const POINTER_SHEET := "res://Rock/asset/ui/ui_kit_dialog/dialog/tutorial_pointer_sheet.png"

@export var enabled: bool = true
@export var target_checkpoint_path: NodePath = NodePath("../world/objects/rune_checkpoint")
## Batas jarak melewati checkpoint sebelum dipaksa kembali menyalakan checkpoint pertama
@export var enforce_checkpoint: bool = true

var _dialog: DialogBox
var _checkpoint: Node2D
var _player: Node2D
var _pointer: AnimatedSprite2D
var _pointer_tween: Tween
var _waiting_checkpoint: bool = false
var _reminding: bool = false
var _done: bool = false


func _ready() -> void:
	if not enabled or Engine.is_editor_hint():
		return

	_dialog = DialogBox.create()
	_dialog.name = "TutorialDialogBox"
	add_child(_dialog)
	_dialog.skipped.connect(_on_tutorial_skipped)

	_checkpoint = get_node_or_null(target_checkpoint_path) as Node2D
	_player = get_tree().current_scene.find_child("player", true, false) as Node2D
	_build_pointer()

	if _checkpoint and _checkpoint.has_signal("activated"):
		_checkpoint.activated.connect(_on_first_checkpoint_activated)

	call_deferred("_start_tutorial")


func _build_pointer() -> void:
	_pointer = AnimatedSprite2D.new()
	_pointer.name = "TutorialPointer"
	_pointer.z_index = 50
	_pointer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pointer.scale = Vector2(1.5, 1.5)

	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("point")
	sf.set_animation_speed("point", 8.0)
	sf.set_animation_loop("point", true)
	var tex := load(POINTER_SHEET) as Texture2D
	if tex:
		for i in 4:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * 15, 0, 15, 22)
			sf.add_frame("point", at)
	_pointer.sprite_frames = sf
	_pointer.visible = false
	add_child(_pointer)


func _start_tutorial() -> void:
	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(self) or _done:
		return

	var intro_pages: Array[String] = [
		"SELAMAT DATANG! GERAKKAN ROCK DENGAN WASD DI PC ATAU JOYSTICK KIRI BAWAH DI ANDROID.",
		"AYO HIDUPKAN CHECKPOINT PERTAMA! IKUTI PANAH HIJAU, DEKATI BATU RUNE LALU TEKAN E / TAP."
	]
	_dialog.show_dialog(intro_pages, "guide", "GUIDE", true, true)
	await _dialog.finished
	if _done:
		return

	if _checkpoint and not _checkpoint.get("is_active"):
		_waiting_checkpoint = true
		_show_pointer_at_checkpoint()


func _on_tutorial_skipped() -> void:
	_done = true
	_waiting_checkpoint = false
	_reminding = false
	_hide_pointer()


func _show_pointer_at_checkpoint() -> void:
	if not _checkpoint or not _pointer:
		return
	var base_pos := _checkpoint.global_position + Vector2(0, -76)
	_pointer.global_position = base_pos
	_pointer.visible = true
	_pointer.play("point")
	if _pointer_tween:
		_pointer_tween.kill()
	_pointer_tween = create_tween().set_loops()
	_pointer_tween.tween_property(_pointer, "global_position:y", base_pos.y - 6.0, 0.45).set_trans(Tween.TRANS_SINE)
	_pointer_tween.tween_property(_pointer, "global_position:y", base_pos.y, 0.45).set_trans(Tween.TRANS_SINE)


func _hide_pointer() -> void:
	if _pointer_tween:
		_pointer_tween.kill()
	if _pointer:
		_pointer.visible = false


func _physics_process(_delta: float) -> void:
	if not _waiting_checkpoint or not enforce_checkpoint or _reminding or _done:
		return
	if not is_instance_valid(_player) or not is_instance_valid(_checkpoint):
		return
	if _checkpoint.get("is_active"):
		return

	# Jika player berjalan melewati area checkpoint tanpa menyalakannya, paksa kembali & beri pengingat
	var passed_right := _player.global_position.x > _checkpoint.global_position.x + 150.0
	var passed_down := _player.global_position.y > _checkpoint.global_position.y + 110.0
	if passed_right or passed_down:
		_reminding = true
		if passed_right:
			_player.global_position.x = _checkpoint.global_position.x + 90.0
		if passed_down:
			_player.global_position.y = _checkpoint.global_position.y + 50.0
		var remind_pages: Array[String] = [
			"EH, HIDUPKAN CHECKPOINT PERTAMA DULU SEBELUM LANJUT! DEKATI BATU RUNE LALU TEKAN E / TAP."
		]
		_dialog.show_dialog(remind_pages, "guide", "GUIDE", true, true)
		await _dialog.finished
		_reminding = false


func _on_first_checkpoint_activated(_cp: Node) -> void:
	if _done:
		return
	_waiting_checkpoint = false
	_done = true
	_hide_pointer()

	await get_tree().create_timer(0.8).timeout
	if not is_instance_valid(self):
		return

	var outro_pages: Array[String] = [
		"BAGUS! HATI-HATI TERHADAP BENDA DAN JEBAKAN TERSEMBUNYI DI SEKITARMU!",
		"JANGAN MENYERAH JIKA GAGAL! KAMU AKAN BANGKIT KEMBALI DI CHECKPOINT TERAKHIR."
	]
	_dialog.show_dialog(outro_pages, "guide", "GUIDE", true, true)

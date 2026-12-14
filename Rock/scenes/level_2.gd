extends Node2D

const BOSS_BGM_PATH := "res://Rock/asset/audio/bgm/17 - Decisive Battle 2 - The Calamity.ogg"

@onready var floor_decor: Node2D = $world/ground/floor_decor
@onready var player: CharacterBody2D = $world/objects/player
@onready var boss_tree: CharacterBody2D = $world/objects/BossTree
@onready var boss_mound: Node2D = $world/objects/BossTree/BossMound
@onready var boss_intro: BossIntroBanner = $BossIntroBanner
@onready var boss_hp_bar: BossHpBar = $BossHpBar

func _ready() -> void:
	if boss_mound:
		if boss_mound.has_signal("awaken_started"):
			boss_mound.connect("awaken_started", _on_mound_awaken_started)
		if boss_mound.has_signal("awaken_finished"):
			boss_mound.connect("awaken_finished", _on_mound_awaken_finished)
	if boss_tree and boss_hp_bar: boss_tree.connect("hp_changed", boss_hp_bar.update_hp)


func _on_mound_awaken_started() -> void:
	_set_player_frozen(true)
	var bgm := get_tree().root.find_child("BGM", true, false)
	if bgm and bgm.has_method("fade_out"):
		bgm.fade_out(0.8)


func _on_mound_awaken_finished() -> void:
	# 1. Pindahkan gambar kawah ke layer tanah supaya tidak pernah menutupi kaki Rock/Boss karena Y-Sort
	var crater := boss_mound.get_node_or_null("CraterDecal") as Node2D
	if crater and floor_decor:
		crater.reparent(floor_decor, true)
		boss_mound.queue_free()

	# 2. Tampilkan wujud asli BossTree tepat menggantikan frame terakhir gundukan
	if boss_tree and boss_tree.has_method("show_awakened_pose"):
		boss_tree.show_awakened_pose()

	# 3. Putar pop-up besar "BOSS MUNCUL" ala Guardian Tales
	if boss_intro:
		await boss_intro.play_intro()
		if boss_hp_bar: boss_hp_bar.show_bar(boss_tree.max_hits)

	# 4. Lepas kembali kendali Rock, nyalakan BGM Boss & mulai pertarungan!
	var bgm := get_tree().root.find_child("BGM", true, false)
	if bgm and bgm.has_method("change_bgm"):
		bgm.change_bgm(BOSS_BGM_PATH, 0.35)
	_set_player_frozen(false)
	if boss_tree and boss_tree.has_method("activate_boss"):
		boss_tree.activate_boss(1.0)


func _set_player_frozen(frozen: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var joystick: Node = get_tree().current_scene.find_child("MobileControls", true, false)
	if frozen and joystick and joystick.has_method("reset_joystick"):
		joystick.call("reset_joystick")
		joystick.set("active_touch", -1)
		joystick.set("mouse_active", false)

	if frozen:
		if player.has_method("stop_walk_sfx"):
			player.call("stop_walk_sfx")
		if player.has_method("_set_walk_particles"):
			player.call("_set_walk_particles", false)
		player.velocity = Vector2.ZERO
		var anim_sprite := player.get_node_or_null("MCAnim") as AnimatedSprite2D
		if anim_sprite:
			anim_sprite.rotation = 0.0
			anim_sprite.play(&"idle")
		player.set_physics_process(false)
	else:
		player.set_physics_process(true)

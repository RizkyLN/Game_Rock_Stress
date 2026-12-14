# Rock (`Game_Rock_Stress`)

Note : Asset beberapa generate ai dan sisanya ambil dari website

Game 2D top-down pixel art berbasis **Godot Engine 4.7** (*GL Compatibility*). Pemain mengendalikan **Rock**, sebongkah batu hidup yang harus bertahan melewati berbagai jebakan tersembunyi, mengaktifkan checkpoint batu rune, dan mencapai altar Goal.

---

## Fitur Utama

- **Sistem Checkpoint & Respawn**
  - Batu Rune (`RuneCheckpoint` tipe A, B, C) dengan animasi cahaya, notifikasi toast, serta dukungan interaksi keyboard maupun sentuh.
  - Checkpoint sebelumnya otomatis padam ketika checkpoint baru diaktifkan.
- **Beragam Jebakan (*Traps*)**
  - **Akar Menyebar** (`akar_menyebar`): tersembunyi di tanah, lalu menyebar ke arah Rock saat didekati.
  - **Akar Penyerang** (`akar_penyerang`): melacak posisi Rock sebelum menyabet cepat.
  - **Pohon Muncul** (`pohon_muncul`): tanah retak sebagai peringatan lalu menumbuhkan pohon rintangan.
  - **Mailbox Turret** (`mailbox_turret`): kotak pos 8 arah yang menembakkan proyektil pesawat kertas.
  - **Sapu Penjaga** (`sapu`): menyamar bersandar di tembok, lalu bangun mengejar dan memukul Rock.
  - **Sapu Pendorong** (`sapu_pendorong`): menyergap lurus satu arah dan menyeret Rock menembus `wall_layer`.
- **UI, Tutorial & Goddess Statue**
  - Main Menu, Level Select dengan sistem **1–3 bintang** (berdasarkan jumlah kematian), Loading Screen, Settings, Game Over, dan Level Cleared.
  - Sistem dialog pixel art (`DialogBox`) tema **Guide** (tutorial awal Level 1) dan **Goddess** (patung Goddess dengan efek aura).
- **Dukungan PC & Android**
  - Kontrol keyboard penuh untuk PC serta **Virtual Joystick** dan tombol sentuh di layar untuk Android/mobile.
- **Level 2 & Pertarungan Bos**
  - Level kedua (`Level_2.tscn`) dilengkapi pertarungan bos yang sudah terintegrasi, termasuk proyektil bos.
  - Pemain punya tombol **Evade** (`Shift` di PC, tombol Evade di layar untuk mobile) untuk menghindar.
  - Dilengkapi tutorial room, SFX, BGM, dan background menu.
  - Layar Level Select punya tombol kembali (back button).

---

## Kontrol

| Aksi | PC | Android / Layar Sentuh |
|---|---|---|
| Bergerak | `W` `A` `S` `D` | Virtual Joystick (kiri bawah) |
| Interaksi / Lanjut Dialog | `E` / `Space` / `Enter` | Tap ikon interaksi / kotak dialog |
| Evade / Menghindar | `Shift` | Tombol Evade di layar |
| Pause / Settings | `Esc` | Tombol Gear (pojok kanan atas) |
| God Mode *(Debug)* | `F1` | – |

---

## Struktur Proyek

```text
├── project.godot            # Konfigurasi proyek Godot 4.7 (1280×720)
├── main.tscn                # Scene utama permainan (Level + UILayer + MobileControls + BGM)
├── player.gd / player.tscn  # Karakter Rock (gerak, animasi, partikel debu, respawn, push/drag)
├── mobile_joystick.gd       # Kontrol joystick sentuh
├── bgm_player.gd            # Pemutar musik latar
└── Rock/
    ├── scenes/              # Level_1.tscn, Level_2.tscn, main_menu.tscn, level_select.tscn, loading_screen.tscn, game_flow.gd, tutorial_controller.gd
    └── asset/
        ├── traps/           # akar_menyebar, akar_penyerang, mailbox_turret, pohon_muncul, sapu, sapu_pendorong
        ├── object/          # checkpoint, goal, goddess_statue, props, stairs, trees
        ├── player/          # Spritesheet animasi Rock
        ├── ui/              # ui_layer.gd, dialog_box.gd, ui_kit, ui_kit_part2, ui_kit_dialog
        └── audio/           # BGM dan SFX (.ogg)
```

---

## Cara Menjalankan

1. Clone atau unduh repository ini.
2. Buka folder proyek di **Godot Engine 4.7** (pilih `project.godot`).
3. Tekan **F5** untuk menjalankan `main.tscn` langsung, atau buka `Rock/scenes/main_menu.tscn` dan tekan **F6** untuk memulai dari Main Menu.

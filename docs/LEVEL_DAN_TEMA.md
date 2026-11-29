# Cara kerja tema dan level

Iterasi 6 menambahkan dua sistem yang cara kerjanya berbeda.

| | Tema | Level |
|---|---|---|
| Data | `ThemeData` (`resources/themes/*.tres`) | `LevelData` + `ObjectiveData` (`resources/levels/*.tres`) |
| Pengelola | Autoload `ThemeManager` | Autoload `LevelManager` |
| Cara kerja | **Mendorong**: setiap frame `DayNightCycle` membaca warna dari tema lalu menulisnya ke langit, kabut, cahaya, dan tanah. Satu penulis, banyak nilai. | **Menunggu**: `LevelManager` diam sampai ada yang memanggil `report(event)`. Banyak pemanggil, satu pendengar. |
| Disimpan? | Tidak perlu (hanya data warna) | Ya, kemajuan disimpan di `user://progress.json` |

Urutan autoload di `project.godot` penting: `GameState`, lalu `ThemeManager`, lalu `LevelManager`, karena `LevelManager.start_level()` memanggil `ThemeManager`.

## Menambah tema baru

1. Di panel FileSystem Godot, klik kanan `resources/themes/`, pilih **New Resource**, cari **ThemeData**, lalu **Create**.
2. Simpan, misalnya sebagai `resources/themes/sakura.tres`.
3. Isi `id` (harus sama dengan nama file, yaitu `sakura`) dan `display_name`, lalu ubah warnanya di Inspector. Warna dikelompokkan: langit siang, langit malam, cahaya, kabut dan tanah, serta cuaca (`snow` untuk mengganti hujan dengan salju).
4. Supaya tema bisa dipilih di Mode Bebas, tambahkan id-nya ke `THEME_IDS` di `scripts/theme/theme_manager.gd`.

## Menambah level baru

1. Klik kanan `resources/levels/`, pilih **New Resource**, cari **LevelData**, lalu simpan sebagai `level_04.tres`.
2. Isi di Inspector:
   - `id`: `level_04`
   - `title` dan `description`
   - `theme_id`: nama file tema, misalnya `forest`
   - `build_radius`: luas area bangun dalam meter (maksimal sekitar 26)
   - `tools`: alat yang boleh dipakai (`wall`, `tree`, `rock`, `plant`, `fence`, `tent`, `campfire`, `lantern`, `erase`)
   - `unlock_text`: kalimat yang muncul saat level selesai
   - `objectives`: tambahkan **ObjectiveData** baru, isi `id`, `title`, `event`, dan `target`
3. Tambahkan path file itu ke `LEVEL_PATHS` di `scripts/level/level_manager.gd`.

### Daftar event untuk tujuan

| Event | Dikirim saat |
|---|---|
| `tree_planted`, `rock_placed`, `plant_placed`, `fence_placed`, `tent_placed` | Objek dengan alat itu ditaruh |
| `campfire_lit`, `lantern_lit` | Api unggun atau lentera ditaruh |
| `wall_built` | Tembok selesai (klik kanan atau ganti alat) |
| `door_built` | Tembok selesai dan salah satu sisinya lebih dari 4 m |
| `fortress_built` | Tembok tertutup (titik akhir dekat titik awal) mengurung tenda |
| `night_survived` | Jam melewati 06:00 |
| `rain_seen` | Hujan atau salju mulai turun |
| `sheep_gathered` | 3 domba berkumpul di api unggun saat malam |

Untuk event baru, panggil `LevelManager.report("nama_event")` di tempat aksinya terjadi. Contohnya ada di `scripts/world/main.gd`, di fungsi `_commit_wall()` dan `_on_left_click()`.

# Cara kerja tema dan level

> Rancangan `ThemeData`, `ThemeManager`, `LevelData`, `ObjectiveData`, `LevelManager`, dan `NightLight` berasal dari teman tim (folder `assetpegembangan2`). Di v0.6.1 kode mereka digabung dengan sistem buka-alat dan langit shader dari iterasi 5 dan 6.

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
3. Isi `id` (harus sama dengan nama file, yaitu `sakura`) dan `display_name`, lalu ubah nilainya di Inspector. Grupnya: Langit, Kabut, Matahari (warna, energi, arah), Bulan, Tanah, Bangunan (`roof_color`, warna atap rumah), Cahaya sekitar (ambient dan glow), Aset yang disebar (`tree_scenes` untuk pohon tema ini), dan Cuaca (`snow` untuk mengganti hujan dengan salju).
   Setiap nilai punya versi siang dan malam, dan `DayNightCycle` mencampurnya lewat fungsi bantu seperti `theme.sky_top(daylight)`.
4. Pasang tema itu ke sebuah level lewat kolom `theme` di LevelData. Mode Bebas otomatis memakai tema level tertinggi yang sudah terbuka.

## Menambah level baru

1. Klik kanan `resources/levels/`, pilih **New Resource**, cari **LevelData**, lalu simpan sebagai `level_04.tres`.
2. Isi di Inspector:
   - `id`: `level_04`
   - `title` dan `intro`
   - `theme`: seret file tema dari `resources/themes/` ke kolom ini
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
| `door_built` | Tembok selesai dan salah satu sisinya lebih dari 4 m, atau tembok itu menjadi rumah (rumah pasti berpintu) |
| `fortress_built` | Tembok tertutup (titik akhir dekat titik awal) mengurung tenda |
| `house_built` | Tembok ditutup kembali ke titik awal dan menjadi rumah (iterasi 8) |
| `tree_near_house`, `rock_near_house`, `plant_near_house`, `lantern_near_house`, `campfire_near_house` | Objek itu ditaruh di dalam atau sampai 3,5 m dari tembok rumah. Objek yang sudah ada di halaman saat rumah jadi ikut dihitung, tapi tidak dihitung dua kali oleh rumah kedua |
| `house_lit` | Jendela sebuah rumah menyala penuh (malam tiba, atau dunia dimuat saat malam) |
| `night_survived` | Jam melewati 06:00 |
| `rain_seen` | Hujan atau salju mulai turun |
| `sheep_gathered` | 3 domba berkumpul di api unggun saat malam |

## Lampu yang menyala sendiri (NightLight)

Tambahkan `OmniLight3D` di scene mana pun lalu pasang `scripts/world/night_light.gd`. Lampu mencari `DayNightCycle` lewat grup `day_night` dan memudar pelan saat senja (`fade_seconds`). Centang `flicker` untuk api unggun. Lentera dan api unggun yang ditaruh pemain sudah memakai skrip ini.

## Event baru

Untuk event baru, panggil `LevelManager.report("nama_event")` di tempat aksinya terjadi. Contohnya ada di `scripts/world/main.gd`, di fungsi `_commit_wall()` dan `_on_left_click()`.

# Aturan kerja

## Scene
- Satu scene dikerjakan oleh satu orang pada satu waktu. Cek pembagian tugas di bawah.
- Bagi dunia menjadi scene kecil, lalu instansiasi ke scene utama.
- Pindahkan atau ganti nama file lewat panel FileSystem di Godot.
- Sertakan file `.uid` saat commit. Jangan edit atau hapus file itu, dan jangan commit folder `.godot/`.
- Koordinasikan dengan grup sebelum mengubah `main_world.tscn`.

## Penamaan
- Nama file dan folder memakai `snake_case`; nama class dan node memakai `PascalCase`.
- Tulis nama variabel dan fungsi dalam Bahasa Inggris.

## Aset
- Utamakan aset CC0, misalnya dari Kenney. Catat sumber dan lisensinya di `LICENSES.md`.
- Aset biner dikelola dengan Git LFS. Jangan tambahkan file besar yang tidak dipakai.

## Pembagian tugas

Mulai iterasi 7, satu anggota memegang satu sistem supaya semua punya bagian yang bisa dijelaskan saat demo. Isi kolom penanggung jawab setelah rapat tim.

| Area | Penanggung jawab | File utama | Konsep grafis yang harus bisa dijelaskan |
|---|---|---|---|
| Langit, siang-malam, tema | ISI | `scripts/world/day_night_cycle.gd`, `shaders/night_sky.gdshader`, `scripts/theme/theme_data.gd` | Interpolasi warna, sky shader, directional light |
| Bangunan dan rumah | ISI | `scripts/world/wall_builder.gd`, rumah (iterasi 8) | MultiMesh, mesh prosedural, material emission |
| Cuaca, tanah, suara, dan efek | ISI | `scripts/world/weather.gd`, `shaders/wind_sway.gdshader`, `shaders/ground.gdshader`, `scripts/world/soundscape.gd` | Sistem partikel, vertex shader, noise prosedural |
| Kamera, UI, dan level | ISI | `scripts/world/camera_rig.gd`, `scripts/ui/game_hud.gd`, `scripts/level/level_manager.gd` | Transformasi kamera, proyeksi, ray picking |

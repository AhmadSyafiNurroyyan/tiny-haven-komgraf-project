# Rumah mungil (iterasi 8)

Fitur utama Tiny Haven: tutup sebuah tembok sampai kembali ke titik awalnya, dan tembok itu otomatis menjadi rumah dengan atap, pintu, dan jendela yang menyala hangat saat malam.

## Cara bermain

1. Pilih alat **Tembok** (tombol 1).
2. Klik titik-titik sudut rumah.
3. Klik dekat titik pertama (dalam 2 m). Titik itu menempel ke titik awal, tembok menutup, dan rumah jadi.
4. Tunggu malam. Kaca dan pintu memudar menyala bersama lampu di dalam rumah.

Syarat rumah: tertutup, minimal 3 sudut, luas sekitar 3 m2 atau lebih, sisinya tidak saling silang. Kalau tidak memenuhi, tembok tetap jadi tembok biasa dan muncul pesan di layar.

Undo (Z) menghapus rumah utuh, alat Hapus pada tembok juga menghapus rumahnya.

## Pembagian skrip

| File | Tugas |
|---|---|
| `scripts/world/house_layout.gd` | Aturan murni (fungsi statis): kapan tembok dianggap rumah, di mana pintu dan jendela. Tidak punya node, jadi gampang dites |
| `scripts/world/wall_builder.gd` | Membuat batu tembok dengan lubang pintu dan jendela, menutup tembok, membuat `HouseBuilder`, mengirim sinyal `house_built` dan `house_lit` |
| `scripts/world/house_builder.gd` | Atap, lantai, kusen, kaca, daun pintu, dan lampu |
| `scripts/world/main.gd` | Mendengar sinyal rumah lalu melapor ke `LevelManager` |
| `resources/levels/level_0*.tres` | Tujuan level berbasis suasana |
| `tests/iteration8_test.gd` | Tes rumah |

`HouseLayout` dipakai bersama oleh `WallBuilder` dan `HouseBuilder`, jadi lubang di tembok selalu pas dengan kaca dan kusennya.

## Cara kerja, tahap demi tahap

**1. Menutup tembok.** `WallBuilder.add_point()` memeriksa: kalau sudah ada minimal 3 titik dan titik baru berjarak 2 m atau kurang dari titik awal, titik itu diganti titik awal. `is_closed()` lalu bernilai benar dan `main.gd` langsung menyelesaikan tembok.

**2. Rencana pintu dan jendela** (`HouseLayout.layout`). Pintu di tengah sisi terpanjang, jadi rumah sekecil apa pun pasti berpintu. Tiap sisi mendapat satu jendela per 1,4 m (maksimal 4), dan jendela yang menabrak pintu dibuang.

**3. Lubang di tembok.** Saat menyusun batu, tiap baris batu memeriksa daftar lubang. Batu yang menabrak lubang dipotong tepat di tepinya, dan batu di dalam lubang dilompati. Hasilnya tepi lubang rapi tanpa batu setengah masuk. Pintu mengosongkan baris 0 sampai 4, jendela baris 2 dan 3.

**4. Atap prosedural** (`HouseBuilder._build_roof`). Poligon tembok digeser keluar 14 cm (`Geometry2D.offset_polygon`) membentuk tepi atap. Puncak diletakkan di titik tengah poligon, tingginya mengikuti ukuran rumah (30% dari jari-jari, antara 0,3 dan 1 m). Setiap sisi tepi atap dihubungkan ke puncak menjadi satu segitiga, dibuat dengan `SurfaceTool`. Warna tiap bidang dibedakan sedikit, warna dasarnya dari `ThemeData.roof_color`: terakota di Hutan, jingga di Musim Gugur, putih kebiruan di Salju.

Winding segitiga diatur sendiri: Godot menganggap sisi depan sebagai sisi searah jarum jam dengan normal `(c - a) x (b - a)`, dan kalau normal itu berlawanan dengan arah yang diinginkan, dua titik ditukar. Tes memeriksa hal ini.

Kalau bentuk rumah rumit (misalnya huruf U), puncak tidak bisa melihat semua sisinya dan limas akan saling tumpang. `HouseLayout.fan_ok` mendeteksi ini, dan atapnya jatuh ke atap datar yang ditriangulasi dengan `Geometry2D.triangulate_polygon`.

**5. Lantai.** Poligon yang sama ditriangulasi menjadi lantai kayu tipis di dalam rumah.

**6. Kaca, kusen, pintu.** Kaca dan kusen adalah `MultiMesh` (satu draw call tiap jenis). Semua kaca memakai satu material, jadi mengubah kilau satu kali mengubah semua jendela.

**7. Menyala saat malam.** `HouseBuilder` membuat dua `NightLight` (lampu dalam dan lampu teras di depan pintu). Kilau kaca dan pintu (`emission_energy_multiplier`) mengikuti `NightLight.level()` tiap frame, jadi kaca memudar menyala bersama lampunya, bukan berkedip. Saat tingkat nyala melewati 0,85, rumah mengirim sinyal `lit` sekali per malam.

**8. Menyimpan.** Rumah tidak disimpan di file simpanan. Dunia hanya menyimpan titik-titik tembok, dan rumah dibangun ulang saat dimuat. Saat dimuat, sinyal `house_built` tidak dikirim supaya tujuan level tidak terhitung dua kali. Simpanan lama yang temboknya hampir menutup otomatis ditutup rapat dan menjadi rumah.

## Tujuan level

Level hanya mendengar (`LevelManager.report`):

| Level | Tujuan baru |
|---|---|
| 1 | Bangun rumah (`house_built`), tanam 3 pohon di halaman (`tree_near_house`), 2 batu di halaman (`rock_near_house`), lihat jendela menyala (`house_lit`) |
| 2 | Tujuan lama, ditambah 3 tanaman di halaman rumah (`plant_near_house`) |
| 3 | Tujuan lama, ditambah 2 lentera di rumah (`lantern_near_house`) |

"Halaman" artinya di dalam rumah atau sampai 3,5 m dari tembok (`HouseBuilder.YARD_DISTANCE`). Objek yang sudah ada saat rumah jadi ikut dihitung, dan rumah kedua tidak menghitung ulang objek yang sudah ada di halaman rumah pertama.

Mode Bebas mendapat dua tantangan baru: bangun rumah mungil, dan lihat jendelanya menyala.

## Hal yang bisa dijelaskan saat demo

- **Mesh prosedural**: atap dibuat dari titik-titik poligon lewat `SurfaceTool`, bukan model dari luar.
- **Material emission**: kaca dan pintu menyala dari properti emission, dan kilaunya digerakkan skrip.
- **Pencahayaan**: lampu dalam rumah (OmniLight3D) dan lampu teras, warna hangat melawan cahaya bulan ungu.
- **Geometri komputasi**: luas poligon, centroid, triangulasi, dan uji "titik di dalam poligon".
- **Efisiensi**: kaca dan kusen memakai MultiMesh.

## Menjalankan tes

```
godot --headless --path . -s res://tests/iteration8_test.gd
```

Tes ini mencakup aturan rumah, lubang pintu dan jendela, atap (puncak, normal, winding, warna tema, atap datar untuk bentuk U), kaca yang menyala dan memudar, undo, hapus, simpan dan muat, serta semua tujuan level.

# Huhulingo

Sebelumnya bernama XueCi Mandarin (学词). Maskotnya Huhu, anak harimau dengan 王 di dahi.

Aplikasi Android untuk belajar Mandarin HSK 1–6 (silabus HSK 3.0, terbit November 2025). Semua latihan berjalan di HP, tanpa akun dan tanpa internet.

- **Kosakata**: daftar kata per unit, kartu hafalan dengan cek kilat, dan kuis (arti, bentuk, nada, dengar, kalimat, ketik pinyin, terjemahan). Setiap kata punya tingkat pemahaman 0–20, dari merah ke hijau.
- **Rencana harian**: disusun dari targetmu (level dan tanggal, tanggal ujian HSK, atau tanpa target) dengan model memori [FSRS](https://github.com/open-spaced-repetition) yang menyesuaikan diri dengan pola ingatanmu.
- **Ranah kultivasi**: levelmu tampil sebagai ranah (凡人 → 炼气 → … → 飞升). Tes penempatan adalah pintu masuk. Setelah itu, ranah hanya naik lewat terobosan 雷劫 dan bisa goyah kalau kata di bawahnya mulai pudar.
- **Tata bahasa (语法)**: buku poin tata bahasa HSK 3.0 per level, lengkap dengan contoh dan latihan.
- **Simulasi ujian**: lima paket soal untuk tiap level HSK, mengikuti susunan kertas HSK 3.0 (dengar, baca, tulis) dengan tampilan seperti ujian berbasis komputer. Ada juga simulasi BCT（A） dan BCT（B）. Semua soal ditulis untuk aplikasi ini dan bukan soal resmi.
- **Berbicara**: latihan HSKK, shadowing, dan percakapan sehari-hari. Ucapanmu dikenali langsung di HP.
- **Dunia BCT**: kosakata bisnis, kartu dan kuis, percakapan dengan klien, serta peringkat dari 实习 sampai 董事.
- **Telinga tajam**: latihan membedakan kata yang mirip bunyinya, diambil dari jawabanmu sendiri yang sering tertukar.
- **Lautan Jiwa**: bola jaringan kata, lima elemen, Jalan Kultivasi, Koleksi hadiah (medali, gelar, pusaka streak, segel unit), dan Kilas balik mingguan, bulanan, dan tahunan yang bisa dibagikan sebagai gambar.
- **Lainnya**: widget layar utama, pengingat harian, kode cadangan progres, serta tanggal ujian HSK atau BCT dengan hitung mundur.

Tersedia dalam bahasa Indonesia, English, ไทย, dan Tiếng Việt, dengan beberapa tema langit (pagi, sore, malam, giok) dan true black. Tidak ada iklan. Donasi 护法 lewat Google Play bersifat sukarela: tidak ada latihan yang dikunci, dan donatur mendapat penghargaan 护法 di Koleksi.

Apa yang berubah di setiap versi ada di [CHANGELOG.md](CHANGELOG.md).

by Armstrang

## Pasang di Android

Pasang dari **Google Play**, atau langsung dari GitHub:

1. Buka halaman **[Releases](../../releases)** dari HP.
2. Pada rilis terbaru (Latest), unduh `XueCiMandarin.apk`. Build uji ada sebagai pre-release `v1.0-alpha-N` (`XueCiMandarin-alpha.apk`).
3. Buka file itu. Jika diminta, izinkan "Instal aplikasi tidak dikenal" untuk browser atau file manager yang dipakai.

Versi baru dipasang dengan cara yang sama, langsung di atas versi sebelumnya. Progres belajar tidak hilang.

## Struktur

Aplikasinya dibuat dengan **Flutter** (Dart).

- `mobile/lib/`: aplikasinya. `engine/` (mesin belajar: model memori FSRS, rencana harian, pemilihan soal, ranah, tes), `data/` (penyimpanan progres, kosakata, pinyin, hadiah), `i18n/` (teks 4 bahasa), `app/` (keadaan aplikasi, sesi latihan, kode cadangan, hadiah, kilas balik, jembatan ke Android), `ui/` (semua layar dan lembar).
- `mobile/android/`: sisi Android, yaitu pengucapan (TextToSpeech), pengenalan ucapan offline, pengingat harian, widget layar utama, berbagi, getar, dan donasi lewat Google Play.
- `mobile/tool/`: `make_assets.py` (data kata, teks, soal simulasi, tata bahasa, dan latihan bicara dari `content/` untuk aplikasi) dan pembuat font yang dipotong ke karakter yang dipakai.
- `mobile/test/`: uji otomatis (`flutter test`), yaitu mesin belajar (diputar ulang dari rekaman jalannya mesin), penyimpanan dan migrasi, kode cadangan, hadiah, kontras teks di setiap tema, gerakan halaman, serta screenshot setiap layar.
- `content/`: kosakata (`vocab.json`, arti dan contoh kalimat dalam 4 bahasa), teks antarmuka (`i18n/`), tata bahasa (`grammar/`), soal simulasi (`mock/`), bank HSKK (`speak/`), dan alat pinyin serta frekuensi kata (`tools/`).
- `art/`: ikon Huhu (`icon.html`; `python3 art/make_icons.py` membuat semua ukuran) dan gambar hadiah (`badges.html`; `node art/make_badges.js`).
- `store/`: bahan halaman Google Play (`listing.md`). `docs/`: kebijakan privasi, ketentuan layanan, dan rencana rilis di Google Play (`play-store.md`).

GitHub Actions membuat data aplikasi, lalu menjalankan analisis dan semua uji di setiap push. Build uji yang lulus terbit sebagai pre-release `v1.0-alpha-N`. Rilis resmi (v1.0, v1.1, …) dibuat dari `main`, dengan catatan rilis dari bagian versinya di `CHANGELOG.md`.
APK ditandatangani dengan kunci di `keystore/` supaya setiap versi bisa memperbarui versi sebelumnya. Bundle untuk Google Play ditandatangani dengan kunci upload terpisah yang tidak ada di repo ini.

## Sumber data

Daftar kata dan pinyin dari [harukicoder/hsk30](https://github.com/harukicoder/hsk30) (lisensi MIT, © 2026 Alvaro Serrano; teksnya di `content/LICENSE-hsk30.txt`). Font: Hanken Grotesk, Newsreader, Ma Shan Zheng, Noto Sans SC, Noto Serif SC, Noto Sans Thai (SIL Open Font License 1.1). Gambar di soal simulasi dibuat dari [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) (MIT). Pengenalan ucapan offline memakai [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) dan model Zipformer Mandarin-nya (Apache-2.0). Semua teks lisensi juga ada di aplikasi: Bantuan → Tentang → Lisensi.
Arti, contoh kalimat, terjemahan, soal simulasi, dan penjelasan tata bahasa ditulis oleh Claude. Pinyin kalimat dibuat dengan [pypinyin](https://github.com/mozillazg/python-pinyin) dan [jieba](https://github.com/fxsjy/jieba); frekuensi dan jenis kata (untuk tingkat kesulitan kata) dari kamus jieba (`dict.txt`). Keduanya berlisensi MIT.

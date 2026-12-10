<div align="center">

<img src="docs/privacy/icon.png" width="112" alt="Ikon Huhu Chinese: Huhu si anak harimau">

# Huhu Chinese

**学词 · Mandarin & HSK**

Hafal semua kosakata HSK 1–6 bersama Huhu, anak harimau dengan 王 di dahinya.<br>
Tanpa iklan, tanpa akun, semua latihan berjalan di HP.

<a href="https://play.google.com/store/apps/details?id=com.armstrang.xueci"><img src="https://img.shields.io/badge/Google_Play-Huhu Chinese-C63A2F?style=for-the-badge&logo=googleplay&logoColor=white" alt="Unduh di Google Play"></a>
<a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/armstrang/XueCi?style=for-the-badge&label=APK&color=2F6F5E" alt="APK terbaru"></a>

<img src="https://img.shields.io/badge/Android-7%2B-3DDC84?logo=android&logoColor=white" alt="Android">
<img src="https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter&logoColor=white" alt="Flutter">
<img src="https://img.shields.io/badge/silabus-HSK_3.0-C63A2F" alt="Silabus HSK 3.0">
<img src="https://img.shields.io/badge/bahasa-ID_·_EN_·_TH_·_VI-555" alt="4 bahasa">

[Bahasa Indonesia](#bahasa-indonesia) · [English](#english)

<table>
  <tr>
    <td><img src="store/listing/s26-id/1-home.png" width="190" alt="Beranda: ranah, rencana hari ini, dan bola kata"></td>
    <td><img src="store/listing/s26-id/3-quiz.png" width="190" alt="Kuis"></td>
    <td><img src="store/listing/s26-id/2-soul.png" width="190" alt="Lautan Jiwa"></td>
    <td><img src="store/listing/s26-id/5-exam.png" width="190" alt="Simulasi ujian HSK"></td>
  </tr>
</table>

</div>

## Bahasa Indonesia

Huhu Chinese (sebelumnya Huhulingo) adalah aplikasi Android untuk belajar Mandarin HSK 1–6 sesuai silabus HSK 3.0 (November 2025). Setiap kata punya pinyin, arti, dan contoh kalimat dalam empat bahasa.

- **Latihan harian.** Rencana dari targetmu: level dan tanggal, tanggal ujian, atau santai. Model memori [FSRS](https://github.com/open-spaced-repetition) mengulang kata tepat sebelum kamu lupa.
- **Kosakata.** Daftar per unit, kartu hafalan dengan cek kilat, dan kuis: arti, bentuk, nada, dengar, kalimat, ketik pinyin, terjemahan. Pemahaman tiap kata 0–20, dari merah ke hijau.
- **Ranah kultivasi.** Levelmu tampil sebagai ranah, dari 凡人 sampai 飞升. Tes penempatan membuka jalan, lalu ranah hanya naik lewat terobosan 雷劫.
- **Tata bahasa 语法.** Buku poin tata bahasa HSK 3.0 per level, dengan contoh dan latihan.
- **Simulasi ujian.** Lima paket per level HSK dengan susunan kertas HSK 3.0 (dengar, baca, tulis), tampilan seperti ujian komputer, plus BCT（A） dan BCT（B）. Soal ditulis untuk aplikasi ini, bukan soal resmi.
- **Berbicara.** Latihan HSKK, shadowing, dan percakapan. Ucapanmu dikenali langsung di HP, tanpa internet.
- **Dunia BCT.** Kosakata bisnis, percakapan dengan klien, dan peringkat dari 实习 sampai 董事.
- **Lautan Jiwa.** Bola jaringan kata, lima elemen, koleksi medali dan gelar, serta kilas balik mingguan sampai tahunan.
- **Lainnya.** Telinga tajam (kata yang mirip bunyinya), widget, pengingat harian, cadangan file `.huhulingo` atau sinkron Google Drive milikmu sendiri.

Tema langit pagi, sore, malam, dan giok, plus true black. Donasi 护法 lewat Google Play sukarela: tidak ada yang dikunci.

### Pasang

Pasang dari **[Google Play](https://play.google.com/store/apps/details?id=com.armstrang.xueci)**, atau unduh `XueCiMandarin.apk` dari **[Releases](../../releases/latest)** di HP lalu buka file itu (izinkan "Instal aplikasi tidak dikenal" kalau diminta). Versi baru terpasang di atas versi lama, progresmu tetap ada. Build uji terbit sebagai pre-release `v1.0-alpha-N`.

Perubahan tiap versi ada di [CHANGELOG.md](CHANGELOG.md). Masukan dan laporan bug: [GitHub Issues](../../issues).

## English

Huhu Chinese is an Android app to learn every HSK 1–6 word (HSK 3.0 syllabus) with Huhu the tiger cub: a daily plan driven by FSRS, cards and quizzes, a grammar book, HSK 3.0 and BCT mock exams, HSKK speaking practice with on-device speech recognition, and cultivation realms from 凡人 to 飞升. No ads, no account; your progress stays on your phone. Available in Indonesian, English, Thai and Vietnamese. Get it on [Google Play](https://play.google.com/store/apps/details?id=com.armstrang.xueci) or as an APK from [Releases](../../releases/latest).

<details>
<summary><b>Untuk pengembang: struktur repo</b></summary>

Aplikasinya dibuat dengan **Flutter** (Dart).

- `mobile/lib/`: `engine/` (FSRS, rencana harian, pemilihan soal, ranah, tes), `data/` (penyimpanan progres, kosakata, pinyin), `i18n/` (teks 4 bahasa), `app/` (keadaan aplikasi, sesi latihan, cadangan, hadiah, kilas balik, jembatan ke Android), `ui/` (semua layar).
- `mobile/android/`: pengucapan, pengenalan ucapan offline, pengingat, widget, berbagi, getar, donasi Google Play.
- `mobile/tool/`: `make_assets.py` (data aplikasi dari `content/`) dan pembuat font yang dipotong ke karakter yang dipakai.
- `mobile/test/`: uji otomatis (`flutter test`): mesin belajar, penyimpanan dan migrasi, cadangan, kontras teks di setiap tema, gerakan halaman, screenshot setiap layar.
- `content/`: kosakata (`vocab.json`), teks antarmuka, tata bahasa, soal simulasi, bank HSKK.
- `art/`: ikon Huhu dan gambar hadiah. `store/`: bahan Google Play. `docs/`: situs, kebijakan privasi, ketentuan layanan.

Setiap push menjalankan analisis dan semua uji di GitHub Actions; build yang lulus terbit sebagai pre-release. Rilis resmi dibuat dari `main` dengan catatan dari `CHANGELOG.md`. Bundle Google Play ditandatangani dengan kunci upload yang tidak ada di repo ini.

</details>

## Sumber data dan lisensi

- Daftar kata dan pinyin: [harukicoder/hsk30](https://github.com/harukicoder/hsk30) (MIT, © 2026 Alvaro Serrano; `content/LICENSE-hsk30.txt`).
- Pinyin kalimat: [pypinyin](https://github.com/mozillazg/python-pinyin) dan [jieba](https://github.com/fxsjy/jieba) (MIT); frekuensi dan jenis kata dari kamus jieba.
- Pengenalan ucapan offline: [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) dengan model Zipformer Mandarin (Apache-2.0).
- Gambar soal simulasi: [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) (MIT).
- Font: Hanken Grotesk, Newsreader, Ma Shan Zheng, Noto Sans SC, Noto Serif SC, Noto Sans Thai (SIL OFL 1.1).
- Arti, contoh kalimat, terjemahan, soal simulasi, dan penjelasan tata bahasa ditulis oleh Claude.

Semua teks lisensi juga ada di aplikasi: Bantuan → Tentang → Lisensi. [Kebijakan privasi](https://armstrang.github.io/XueCi/privacy/) · [Ketentuan layanan](https://armstrang.github.io/XueCi/terms/).

<div align="center"><sub>Huhu Chinese adalah aplikasi independen dan tidak berafiliasi dengan penyelenggara ujian HSK atau BCT.</sub></div>

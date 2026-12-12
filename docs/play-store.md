# Rencana rilis Huhu Chinese (dulu XueCi Mandarin) di Google Play

Status 12 Desember 2026: versi terbaru **v2.0.7** (tag di `main`). v2.0.6 menambah pelajaran berpandu, tokoh 你, suara dialog
(paket suara on-demand lewat Play) dan rekaman suara sendiri di role-play; kebijakan privasi diperbarui 12 Des 2026 untuk keduanya.
Yang masih menunggu Josh: konten bertanda PENDING-JOSH (teks pelajaran HSK 1–6, cerita h4–h6, `cast.txt`, `voices.tsv`,
daftar negara) sudah ikut rilis tapi belum ia periksa; cek di Play Console apakah Data safety masih "tidak mengumpulkan data".

Status 7 Desember 2026: aplikasi bernama **Huhu Chinese** (paket tetap `com.armstrang.xueci`); rilis stabil v1.15 sudah
terbit, v2.0 (Josh: "perubahan total") dibangun dari `main` dengan `[release final 2.0]` (APK di GitHub, AAB terenkripsi ke branch `aab-out`).
Langkah AAB di `build-apk.yml` gagal kalau secret `XC_UPLOAD_*` kosong, jadi rilis yang lulus berarti kuncinya terpasang.
Donasi 护法 (Google Play Billing, konsumable sekali bayar) memberi penghargaan tampilan saja; Data safety tetap
"tidak mengumpulkan data" dari aplikasi, pembayaran diproses Google Play.

Status per 20 Oktober 2026 (riwayat): akun Play Console, GitHub Pages, email kontak, 12 tester dan uji di HP sudah siap (Josh). Saat itu aplikasi (Flutter) diuji sebagai 1.0-alpha (pre-release `v1.0-alpha-N` di
GitHub Releases). Centang item di bawah saat selesai.

## 1. Keputusan

- [x] **Nama paket: `com.armstrang.xueci`.** Tidak bisa diganti setelah terbit di Play.
- [x] **Jenis akun developer: pribadi.** Akun yang dibuat setelah 13 November 2023 wajib uji tertutup dengan
  **minimal 12 tester selama 14 hari berturut-turut** sebelum boleh rilis ke publik. Kumpulkan calon tester dari sekarang.
- [x] **Model bisnis: gratis, tanpa iklan** (Josh, 19 Okt 2026). Pembelian sekali bayar "Pendukung" yang tidak mengunci
  materi belajar bisa dipertimbangkan setelah akun Play aktif.
- [x] **Izin `INTERNET` tetap ada** (Josh, 19 Okt 2026). Sekarang dipakai hanya untuk donasi lewat Google Play, sinkron
  Google Drive bila pengguna menyalakannya, dan unduhan paket Play (model suara, gambar, suara dialog). Tidak ada server
  Huhu Chinese, jadi Data safety tetap "tidak mengumpulkan data".
- [x] **Sinkron Google Drive: dibuat, opsional** (keputusan Okt 2026 "tidak dibuat" sudah diganti). Mati sampai pengguna
  menyalakannya di layar Cadangan; izin `drive.appdata` saja, file cadangan ke folder aplikasi tersembunyi di Drive
  pengguna sendiri. Kode cadangan + Android Auto Backup tetap ada.
- [ ] **APK di GitHub tetap dibagikan setelah ada versi Play?** Mulai 30 September 2026 Indonesia mewajibkan aplikasi
  didaftarkan oleh developer terverifikasi (cek detailnya di Android Developer Console). Kalau APK GitHub tetap
  dibagikan, daftarkan nama paketnya juga.

## 2. Kunci tanda tangan

APK di GitHub (rilis dan alpha) ditandatangani **kunci sideload** dari secret `XC_SIGN_*`, dibuat sekali lewat workflow
manual **Make sideload key** (Des 2026). Kunci lama `keystore/xueci.jks` beserta sandinya dulu ada di repo publik, jadi
sudah dihapus dan tidak dipakai lagi (masih ada di riwayat git). Akibatnya pengguna APK GitHub perlu buat cadangan,
copot aplikasi lama, lalu pasang versi baru sekali saja; pengguna Play tidak terpengaruh.

- [ ] **Kunci sideload dibuat** (Josh, dari HP): langkahnya ada di kepala file
  `.github/workflows/make-sideload-key.yml`. Sebelum ini selesai, build-apk.yml berhenti dan alpha tidak dibuat.

Untuk Play:

- [x] **Upload key dibuat** (20 Okt 2026, oleh Claude karena Josh tidak punya komputer; file `.jks` + kata sandi
  disimpan Josh, tidak ada di repo). Cara manual, kalau suatu saat perlu kunci baru: **buat upload key** di komputer sendiri (jangan di repo, jangan kirim ke siapa pun), simpan baik-baik:

  ```
  keytool -genkeypair -v -keystore xueci-upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
  base64 -w0 xueci-upload.jks > upload.b64      # Windows: certutil -encode xueci-upload.jks upload.b64
  ```
- [x] Isi di repo → **Settings → Secrets and variables → Actions** (terbukti: AAB v1.15, 5 Des 2026, lulus langkah kunci upload): `XC_UPLOAD_KEYSTORE_B64` (isi `upload.b64`),
  `XC_UPLOAD_STORE_PASSWORD`, `XC_UPLOAD_KEY_ALIAS` (`upload`), `XC_UPLOAD_KEY_PASSWORD`. Bundle (.aab) rilis berikutnya
  ditandatangani dengan kunci ini; tanpa secret itu, bundle memakai kunci uji dan jangan diunggah ke Play.
- [ ] Di Play Console pilih **Play App Signing**.

## 3. Pekerjaan teknis

- [x] Target SDK 36 (Android 16), edge-to-edge, splash screen.
- [x] Android App Bundle (.aab) dibuat CI bersama APK.
- [x] Font dibundel, belajar berjalan offline (kecuali donasi, sinkron Drive opsional, dan unduhan paket Play); kebijakan
  privasi di `docs/privacy/index.html` (ID + EN, terakhir diperbarui 12 Des 2026).
- [x] Kontras teks diuji otomatis di setiap layar dan tema.
- [x] **Uji di HP sungguhan** (alpha, Josh 20 Okt 2026): pindah progres dari versi sebelumnya, tampilan dan kelancaran, notifikasi
  pengingat (jam yang dipilih, diam setelah latihan, tetap ada setelah restart), widget, berbagi kartu, Android 15/16
  (gesture dan 3 tombol, keyboard, lanskap).
- [x] **GitHub Pages** untuk kebijakan privasi: repo → **Settings → Pages** → *Deploy from a branch* → `main`, folder
  `/docs`. Alamatnya: **https://armstrang.github.io/XueCi/privacy/** (diisi di Play Console).
- [x] **Lisensi suara Kokoro** (dicek ulang 12 Des 2026): model card Kokoro-82M-v1.1-zh menyatakan Apache-2.0, data Mandarin
  diberikan LongMaoData; kredit ada di `NOTICE` dan Tentang → Lisensi. Rincian: `content/story/VOICE-LICENSE.md`.
- [x] **Lisensi data.** `harukicoder/hsk30`: tabel level MIT, korpus CC BY 4.0. Daftar kata kita berasal dari tabel level
  (MIT): teks lisensinya ada di aplikasi (Bantuan → Tentang → Lisensi, bersama lisensi font OFL) dan di
  `content/LICENSE-hsk30.txt`.

## 4. Halaman toko (Play Console → Store listing)

Teks ada di `store/listing.md`.

- [x] Nama aplikasi: **Huhu Chinese: Mandarin & HSK** (judul yang tayang di Play sekarang berbeda; market-analyst sedang menyeragamkan) (sebelumnya Huhulingo, sebelum itu XueCi Mandarin); deskripsi singkat dan lengkap (ID + EN).
- [x] Ikon 512×512: `art/play-icon-512.png`.
- [x] Feature graphic 1024×500 (`store/feature-*.png`) dan 12 screenshot HP 1080×1920 per bahasa (`store/shots/`).
- [x] Email kontak di Play Console (wajib, tampil di halaman toko).
- [ ] Kuesioner rating konten (IARC), target usia 13+, Data safety "tidak mengumpulkan data" (jawaban di `store/listing.md`).

## 5. Bundle untuk uji Play

Workflow **Play test bundle** (Actions → *Play test bundle* → *Run workflow* di `main`) membuat `.aab` bertanda tangan
upload key, versi `1.0.0-beta.N` (versionCode 1500 + run). Tidak menerbitkan apa pun di GitHub: unduh `.aab` dari
*Artifacts* di halaman run itu, lalu unggah di Play Console → Testing. Gagal dengan pesan jelas kalau secret
`XC_UPLOAD_*` belum diisi.

## 6. Urutan

1. Buat akun Play Console dan selesaikan verifikasi identitas (bisa beberapa hari).
2. Selesaikan uji alpha di HP, buat upload key, lalu unggah AAB ke *internal testing*.
3. *Closed testing* dengan ≥12 tester selama 14 hari.
4. Ajukan akses produksi, tunggu review, lalu rilis v1.0.

## Sumber

- [Target API level requirements — Android Developers](https://developer.android.com/google/play/requirements/target-sdk)
- [Testing requirements for new personal developer accounts — Play Console Help](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- [Android developer verification, 30 Sept 2026 — Malaysian Wireless](https://www.malaysianwireless.com/2026/06/google-android-developer-verification-sept-30/)

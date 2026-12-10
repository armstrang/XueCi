# AUTO-CHECKPOINT — XueCi

24 November 2026 (Asia/Makassar), ChatGPT/Codex.

## Tujuan proyek

XueCi Mandarin adalah aplikasi Android Flutter untuk belajar Mandarin. Bicara BCT melatih percakapan bisnis luring. Mesin perlu memahami beberapa tindakan dalam satu ucapan serta membedakan janji, keputusan, permintaan, kutipan, dan dugaan. Skor singkat ditampilkan saat latihan dan koreksi kosakata di akhir. Target evaluasi terbaru adalah F1 minimal 97% dan salah terima di bawah 3% pada putaran yang sama.

## Titik lanjut di GitHub

- Repo `armstrang/XueCi`, branch `main`. Commit kode acuan `4895ce1`.
- Mesin dan model Bicara BCT sudah terintegrasi ke layar suara. Pintu masuk ada di halaman BCT. Layar memakai transkrip, kartu konfirmasi, dan laporan akhir. Baca `mobile/lib/ui/talk.dart`, `mobile/lib/ui/bct_study.dart`, dan `mobile/lib/app/talk/`.
- Model aktif berasal dari `content/talk/model/talk_model.json`. Aset Flutter digenerasi dengan `mobile/tool/make_assets.py`.
- Setelah sesi berganti, checkout yang tersedia hanya memuat perubahan lokal sampai v11. Patch, model, dan kode kandidat putaran berikutnya tidak ditemukan di checkout itu. Penyimpanan ini hanya memperbarui `AUTO-CHECKPOINT.md` dan memakai `[skip ci]`. Eksperimen ini belum dipasang di aplikasi. PR cleanup #2 dan #3 bukan tugas aktif.

## Hasil putaran verifikasi bukti ucapan

Putaran terakhir menambah 960 contoh sintetis berpasangan untuk membedakan konfirmasi langsung dari dugaan, rujukan ucapan orang lain, penyelidikan, dan penawaran yang belum diputuskan. Pelatihan memakai 17.179 transkrip sumber dan 8.741 varian homofon. Kelima set di bawah dikeluarkan dari pelatihan kandidat baru. Pengecekan setelah normalisasi menemukan nol transkrip yang cocok persis. Bobot kandidat v11 lama pernah melihat 493 dari 493 baris `blind_val`. Angka kalibrasi bobot v11 lama tidak dipakai sebagai bukti independen.

| Set historis | F1 kandidat | Salah terima |
|---|---:|---:|
| `blind4_all` | 91,9% | 0,0% (0/152) |
| `asr_sim_light` | 90,5% | 1,3% (2/152) |
| `asr_sim_heavy` | 88,7% | 1,3% (2/152) |
| `blind_val` (kalibrasi) | 85,6% | 2,6% (5/195) |
| `blind_final` (pembanding) | 84,0% | 7,5% (15/201) |

Pada `blind_final`, putaran sebelumnya melaporkan 11,4% (23/201). Aset aktif dengan kode lokal v11 menghasilkan F1 83,7% dan 16,9% salah terima (34/201). Profil eksperimental yang lebih ketat menghasilkan 3,5% salah terima (7/201), dengan F1 72,3%. Target belum tercapai. Pengurangan skor kepercayaan pada konteks berisiko juga membuang 16 tindakan yang benar pada pembanding, termasuk tujuh penjelasan sebab. Empat bingkai penyebab, empat pengakuan tanggung jawab, dan tiga permintaan maaf muncul di antara deteksi positif keliru yang masih tersisa.

Pada sesi uji tersebut, `dart analyze` bersih dan 231 tes lulus dari `test/talk_*_test.dart`, `test/i18n_test.dart`, dan `test/secret_test.dart`. Kedua set simulasi derau berasal dari teks korpus utama. Uji suara asli dari penutur baru di Android belum dilakukan. Tidak ada APK yang dibuat pada putaran pelatihan atau penyimpanan ini.

## Berkas eksperimen dan cara mereproduksi setelah dipulihkan

Putaran yang menghasilkan angka di atas mengubah `mobile/lib/app/talk/nlu.dart`, `mobile/tool/talk_eval.dart`, dan `mobile/test/talk_verification_test.dart`. Perbaikan homofon melindungi `致歉` (meminta maaf) agar tidak terbaca `之前` (sebelumnya). Mode bukti diterapkan per klausa dan aktif hanya untuk eksperimen. Contohnya, konfirmasi pengiriman terpisah dapat diterima ketika pengembalian dana masih bersyarat.

Berkas tambahan yang perlu dipulihkan adalah `mobile/tool/make_talk_evidence_corpus.py`, `content/talk/corpus/evidence_train.jsonl`, dan `mobile/tool/talk_risk_eval.dart`. Nama patch terakhir `XueCi-Uji-Salah-Terima-BCT.patch`. Nama bobot kandidat `xueci-evidence-candidate.json` dengan SHA-256 `a8579a533807c52f2a453b5b901f42ea8434cb5acca8c06237ae90f4090d2138`. Kedua artefak belum tersimpan di GitHub.

- Data latih: `train5_all`, `context_v5_train`, `billing_v8_train`, `composition_v9_train`, `scope_v10_train`, `verification_v11_train`, dan `evidence_train` di `content/talk/corpus/`.
- Latih dengan `mobile/tool/make_talk_model.py`, opsi `--full --scope-features --min_df 3 --C 5 --prune .14 --asr-augment .06`. Keluarkan kelima set evaluasi melalui `--exclude` dan simpan probabilitas antarlipatan melalui `--oof`.
- Ekspor keluaran aturan dengan `mobile/tool/talk_rules_dump.dart` dan kalibrasi bobot dengan `mobile/tool/fit_talk_stack.py` memakai probabilitas antarlipatan dan data latih. Baca `content/talk/ADJUDICATION.md` untuk aturan evaluasi.
- Profil `guard+new_weights` menimbang mesin dengan aset aktif 55% dan kandidat 45%, keduanya dengan pemeriksaan bukti. Bingkai yang absen memakai kepercayaan 0,37 saat digabung. Penalti sebesar 0,25 berlaku pada bingkai positif di ucapan yang memuat tanda risiko seperti pengandaian, kutipan, pertanyaan, atau negasi. Penalti dipilih pada `blind_val`. Jalankan `STRICT=1 dart run tool/talk_risk_eval.dart KANDIDAT.json` dari `mobile/` setelah alat dipulihkan.

## Keputusan menuju rilis final

- Pengguna menunda pelatihan lanjutan dan memilih memakai kandidat terbaru jika berhasil dipulihkan. Target lanjutan tetap F1 minimal 97% dan salah terima di bawah 3%.
- Pengguna melaporkan pengenal suara cukup baik pada uji sendiri. Versi APK yang diuji belum diidentifikasi, sehingga hasil tersebut belum mengonfirmasi bobot kandidat 7,5%.
- Tahap rilis mencakup pemulihan kandidat, commit dan push sumber ke GitHub, lalu build APK dan AAB bertanda tangan. Artefak untuk GitHub dan Play Console harus berasal dari commit rilis yang sama.
- Patch dan bobot 7,5% masih belum ditemukan. Checkout berisi perubahan lokal sampai v11. Verifikasi kembali kandidat sebelum membuat APK atau AAB rilis agar versi yang dipilih pengguna dapat dipastikan.

## Rekaman dan rincian skor Bicara BCT

Paket gabungan sebelumnya dipulihkan di checkout terpisah berbasis `7284f3f`. Kontrol audio menampilkan gelombang dan timeline, putar/jeda, rekam ulang, serta kirim. Setelah memilih level, satu skenario tetap ditarik dari 10 skenario A atau 10 skenario B. Perekam berhenti saat tap kedua atau 30 detik. Pada Android yang mendukung input audio ke pengenal luring, jawaban baru diproses saat dikirim. Jika pengenal gagal membaca rekaman, pengguna dapat beralih ke Bicara langsung. HSKK memakai jalur lama. Rekaman sementara dihapus setelah pemrosesan sukses, rekam ulang, atau keluar. Laporan memberi skor /10 untuk ungkapan yang memiliki aturan evaluasi berdasarkan transkrip, bukan pengukuran pelafalan untuk setiap kata.

Berkas baru `mobile/android/app/src/main/kotlin/com/armstrang/xueci/TalkRecording.kt`. Perubahan terpusat di `MainActivity.kt`, `Listen.kt`, `mobile/lib/app/native.dart`, `mobile/lib/ui/talk.dart`, `mobile/lib/app/talk/coach.dart`, tes coach dan layar Bicara, serta `docs/privacy/index.html`. Analyzer, 234 tes terarah, enam tes layar terpilih, dan kompilasi Kotlin dengan dependensi Android/Flutter lulus. APK belum dibuat. Uji perangkat untuk izin mikrofon, bunyi, playback, seek, pengiriman rekaman, dan fallback masih menunggu. GitHub masih tertahan oleh penolakan unggahan dua berkas inti dari paket awal. Bobot aktif tidak diganti. Target F1 97% dan salah terima di bawah 3% tetap ditunda. Terapkan patch gabungan ini pada `7284f3f` dan tunggu otorisasi sebelum build atau rilis.

## Paket gabungan BCT

Paket ini mempertahankan tampilan Claude dan memuat perbaikan splash, navbar Bicara, pemilih BCT A/B dengan 10 skenario per tingkat, batas rekam 30 detik, filter kosakata, statistik, tombol beranda dan kartu, serta kuis ala HSK dengan Arti, Recall pilihan Hanzi, Dengar, Tone, dan Sentence. Opsi Ketik Pinyin di HSK dihapus. Durasi ujian HSKK tetap memakai jalur lama. Generator teks memuat teks konfirmasi transkrip dari berkas publik tersendiri.

Berkas inti: `mobile/lib/ui/{shell,splash,talk,bct_study,bct_words,bct_stats,run_view}.dart`, `mobile/lib/app/talk/{dialog,practice,coach}.dart`, `mobile/lib/app/app.dart`, dan `mobile/android/app/src/main/kotlin/com/armstrang/xueci/Listen.kt`. Analyzer bersih, 232 tes Flutter terarah lulus, dan Kotlin pengenal suara berhasil dikompilasi. Kontrol timeline, penyimpanan sementara audio, pemutaran ulang, kirim, dan penilaian angka per kosakata belum selesai. Uji bunyi mikrofon pada perangkat belum dilakukan.

Model aktif tetap memakai bobot lama. Target F1 97% dan salah terima di bawah 3% ditunda sesuai arahan. Kandidat 7,5% masih belum dipulihkan. Commit ini memakai `[skip ci]` karena pengguna meminta push dan instruksi build tetap terpisah. Jangan menyatakan APK atau rilis tersedia sebelum verifikasi.

## Metode kerja untuk sesi berikutnya

1. Mulai dari `main` terbaru dan baca checkpoint ini. Acuan kode paket gabungan Bicara BCT adalah `29c973a`. Cocokkan kode dengan daftar keputusan, termasuk pembahasan sebelum pesan terakhir.
2. Sebelum implementasi, build, push, atau rilis, rangkum seluruh cakupan dan tunggu konfirmasi pengguna. Izin untuk satu tindakan tidak sekaligus mengizinkan tindakan lain. Pisahkan pekerjaan yang selesai, tertunda, dan belum teruji.
3. Setelah perubahan penting, perbarui checkpoint dengan daftar berkas, hasil tes yang benar-benar dijalankan, bug tersisa, langkah berikutnya, dan instruksi handoff. Simpan sumber lengkap pada commit GitHub yang dapat diambil kembali. Bila push tertahan, simpan patch lengkap dengan commit basis dan bagikan tautannya. Workspace sementara dapat kembali ke versi lama.
4. Jika ChatGPT tertahan saat push, gunakan paket lengkap yang telah diverifikasi untuk handoff ke sesi Claude yang punya akses GitHub. Setelah Claude push, cek HEAD dan isi commit di GitHub sebelum menandai pekerjaan tersimpan. Kasus acuan `29c973a` memuat seluruh paket, dengan symlink lokal `node_modules` dikeluarkan.
5. Build harus memakai commit yang sudah diverifikasi dan mencakup semua fitur yang dikonfirmasi. Catat versi, tanda tangan, tautan APK atau AAB, dan status uji perangkat. Push dengan `[skip ci]` ketika pengguna hanya mengizinkan penyimpanan atau push.
6. Pertahankan desain Claude dan jalur ujian HSKK panjang. Model aktif tetap dipakai. Target F1 97% dan salah terima di bawah 3% tetap ditunda sampai pengguna meminta pelatihan dilanjutkan.

## Langkah berikutnya

1. Baca `CLAUDE.md`, periksa HEAD dan file lokal, dan pulihkan artefak jika salinannya ditemukan. Jangan mengulang pelatihan sebelum memastikan eksperimen terdahulu tersedia.
2. Perbaiki pembedaan antara penyebab yang sudah dipastikan dan alasan yang sedang diselidiki. Prioritaskan juga pengakuan tanggung jawab ketika ucapan hanya mengutip atau menyangkal pendapat pihak lain.
3. Siapkan transkrip dan audio dari penutur baru. Pisahkan data latihan, kalibrasi, dan uji penerimaan berdasarkan penutur dan keluarga kalimat. Laporkan kedua metrik pada uji baru dan pertahankan angka historis sebagai pembanding.
4. Tunggu **Simpan** sebelum commit/push dan **build sekarang** sebelum membuat APK. Pertahankan aturan proyek, termasuk data pengguna dan konten yang dirahasiakan.

## Aturan kolaborasi pengguna (ChatGPT dan Claude)
1. Lanjutkan progres AI sebelumnya dan jangan ulang pekerjaan yang selesai.
2. Pertahankan struktur proyek dan kode yang sudah dibuat.
3. Jika menemukan bug, perbaiki dalam lingkup tugas dan jelaskan perubahan.
4. Jangan mengklaim diuji tanpa benar-benar menjalankannya.
5. Setelah setiap fitur/perubahan penting, buat AUTO-CHECKPOINT: tujuan, fitur selesai, file dibuat/diubah, bug tersisa, langkah berikutnya, instruksi pengganti. Tambahkan branch/commit serta status tes.
6. Saat pengguna mengetik HANDOFF, buat ringkasan lengkap dengan kode atau referensi file untuk melanjutkan.
7. Gunakan checkpoint AI lain bila diberikan, sambil mencocokkannya dengan Git terkini.
8. AI lain tidak dapat diasumsikan membaca percakapan. Semua konteks penting harus tertulis di checkpoint atau referensi yang dapat diakses.
9. Hanya klaim tersimpan setelah operasi simpan berhasil. Pekerjaan yang hanya lokal atau ada di chat harus diberi status jelas.
10. Checkpoint berkala mengurangi kehilangan progres; tidak menjamin ada kesempatan menulis setelah limit mendadak tercapai.

## Instruksi praktis bagi AI pengganti
Baca file ini dan CLAUDE.md terlebih dahulu. Periksa branch, HEAD, perubahan belum di-commit, dan checkpoint yang lebih baru. Hormati kunci progres, migrasi, package Android, desain dan aturan konten proyek. Jangan membocorkan konten yang sengaja disembunyikan lewat dokumentasi pengguna. Jangan merilis resmi, menghapus branch/tag/rilis, atau menggabungkan PR cleanup hanya karena tercantum di sini. Balas pengguna dalam bahasa Indonesia. Perbarui file ini setelah perubahan penting, lalu berikan tautan file/commit yang benar-benar berhasil disimpan.

## AUTO-CHECKPOINT · 25 November 2026 · Umpan balik BCT
- Tujuan: memperbaiki latihan BCT sambil mengikuti tampilan XueCi yang sudah dipakai.
- Basis Git: `4d6e03f` dari `main`, perubahan ini masih di worktree tanpa commit. APK yang memberi umpan balik dibangun dari `29c973a`.
- Selesai: beranda BCT menampilkan jadwal FSRS tujuh hari untuk buku yang dipilih dengan tunggakan masuk ke hari ini. Daftar memakai kartu bergaya HSK dengan pencarian dan kategori BCT. Bicara BCT menampilkan Hanzi hasil pengenal sebelum kirim dan skor. Saat pengenal gagal membaca berkas, rekaman masih bisa diputar dan Bicara langsung bisa dipakai untuk mencoba lagi.
- File: `mobile/lib/app/bct_prog.dart`, `mobile/lib/ui/{bct_study,bct_words,talk}.dart`, `mobile/test/{screens_test,talk_recognition_screen_test}.dart`, `docs/privacy/index.html`, dan checkpoint ini.
- Verifikasi: `dart analyze` bersih. 235 tes terarah lulus, serta dua tes layar BCT lulus dengan acuan visual lokal yang dibuat ulang. Belum diuji di HP yang menolak transkripsi berkas.
- Berikutnya: untuk melanjutkan dari basis Git, terapkan patch inkremental `XueCi-BCT-Jadwal-Kartu-Transkrip.patch` dan cek status. Tunggu persetujuan build dan push, lalu uji alur rekaman dan alur Bicara langsung di HP pengguna. Target model F1 97% dan salah terima di bawah 3% tetap ditunda.

## AUTO-CHECKPOINT · 25 November 2026 · Revisi tata letak BCT
- Tujuan: dekatkan empat kotak tindakan ke grafik dan buat Daftar dari beranda BCT menjadi halaman penuh seperti Daftar HSK.
- Selesai: Daftar, Kartu, Kuis, dan Tata Bahasa kini mengikuti kartu jadwal dengan spasi 14 dp. Halaman Daftar memiliki tombol kembali, pilihan A/B dan kategori, pencarian, dan daftar kartu yang dimuat saat digulir. Tautan referensi dari mode ujian masih memakai panel agar sesi ujian tetap terbuka. Tampilan Bicara BCT mengikuti revisi sebelumnya.
- File tambahan yang diubah: `mobile/lib/ui/bct_study.dart`, `mobile/lib/ui/bct_words.dart`, serta checkpoint ini.
- Verifikasi: analisis Dart UI bersih. Tes widget Flutter memeriksa jarak kotak, pembukaan halaman tanpa panel, dan penggantian BCT A ke B. Screenshot diambil dengan jadwal contoh. Belum ada build APK.
- Lanjutan: gunakan patch kumulatif `XueCi-BCT-UI-Revisi.patch` pada basis `4d6e03f` atau tinjau diff sebelum menerapkan bila patch sebelumnya sudah masuk. Tunggu persetujuan terpisah untuk build atau push.

## AUTO-CHECKPOINT · 25 November 2026 · Latihan terjadwal dan kontrol kaca BCT
- Tujuan: buka latihan ulang langsung dari grafik beranda BCT dan samakan kontrol Daftar dengan gaya kaca XueCi.
- Selesai: tombol Ulangi menghitung kata yang jatuh tempo pada level aktif, memakai jadwal FSRS BCT. Sesi kartu dimulai dari tenggat terlama, menyimpan jawaban dengan alur BCT yang sudah ada, dan kembali ke jadwal yang dihitung ulang. Grafik tetap mencakup jadwal tujuh hari, termasuk kata yang belum jatuh tempo saat ini. Pemilih level, filter kategori, dan pencarian halaman penuh memakai komponen Glass.
- File perubahan putaran ini: `mobile/lib/app/bct_prog.dart`, `mobile/lib/ui/bct_study.dart`, `mobile/lib/ui/bct_words.dart`, dan checkpoint.
- Verifikasi: `dart analyze lib` bersih. Tes widget memeriksa pemisahan A/B, urutan tunggakan, pembaruan setelah latihan, dan merender dua screenshot dengan data contoh. Bicara BCT tetap mengikuti revisi sebelumnya.
- Lanjutan: pakai patch kumulatif `XueCi-BCT-Jadwal-Glass.patch` pada basis `4d6e03f`. Verifikasi patch yang sudah terpasang sebelum menimpa perubahan. Tunggu konfirmasi build atau push dan uji di perangkat setelah APK tersedia.

## AUTO-CHECKPOINT · 25 November 2026 · Alpha BCT
- Tujuan: rilis uji Android dari main dengan jadwal ulang BCT, daftar kaca layar penuh, dan pratinjau Hanzi sebelum pengiriman.
- Perubahan yang diuji sebelum penggabungan: alur pengulangan, pemisahan A/B, grafis dan kontrol Daftar, serta pengenalan suara tiruan. Sembilan tes Flutter lulus dan analisis Dart kode aplikasi bersih.
- Rilis: push yang disetujui pengguna memicu workflow Flutter untuk pre-release alpha. Tempatkan hasil verifikasi commit, workflow, dan APK di laporan penyerahan. Versi Play Store dan pelatihan model tetap di luar rilis uji ini.
- Lanjutan: uji pengenal suara rekaman di HP yang sebelumnya gagal membacanya dan pastikan progres BCT tetap tersimpan setelah pemasangan.

## AUTO-CHECKPOINT · 25 November 2026 · Final v1.13
- Tujuan: rilis APK final dan bundel upload Play setelah memperbaiki alur Kartu dan Bicara BCT.
- Kartu BCT membuka Hanzi dan audio dahulu. Cek arti/nada pada sebagian klaim, umpan balik dan tombol Lanjut, serta satu pengulangan dalam sesi untuk tiap kata yang salah. FSRS memberi bobot berbeda pada jawaban diperiksa dan klaim. Data BCT lama tetap kompatibel.
- Bicara BCT menilai setiap transkrip yang dikirim pada skala 0–10. Alur aplikasi mencegah pertanyaan yang sama muncul kembali, menyelesaikan percakapan yang buntu, dan menampilkan laporan akhir.
- Perubahan kode ada di `mobile/lib/{app/bct_prog.dart,app/talk/dialog.dart,ui/bct_study.dart,ui/talk.dart}`. Tes regresi ada di `mobile/test/{screens,talk_dialog,talk_recognition_screen}_test.dart`. Catatan versi dan pemisahan CI final ada di `CHANGELOG.md` dan workflow GitHub.
- Basis: `c9cfbd1`. Analisis Dart bersih. Verifikasi set tes penuh, status rilis, aset APK, dan bundel terenkripsi sesuai hasil workflow.
- Handoff: finalisasi hanya untuk versi v1.13 yang diizinkan. Periksa commit di main dan jalankan rilis `Build APK` hanya bila run final belum ada. Ambil bundel dari `aab-out` memakai prosedur enkripsi repo. Unggahan atau publikasi Google Play memerlukan instruksi tersendiri.

## AUTO-CHECKPOINT · 25 November 2026 · Perbaikan kontras rilis
- Tes lengkap lokal menemukan tiga kegagalan kontras HSK. Perbaikan di `mobile/lib/ui/shell.dart` dan `mobile/lib/ui/tests.dart` membuat 51 tes kontras lulus.
- Kandidat final v1.13.1 menyertakan perbaikan ini di atas v1.13. Rilis sebelumnya dipertahankan. Verifikasi commit, APK, dan AAB terenkripsi dari run v1.13.1.

## AUTO-CHECKPOINT · 26 November 2026 · Audit audio dan penghapusan suara latar
- Tujuan: audit XueCi berbasis `main` (`b79fe82`), hilangkan suara latar, dan tinjau penyebab transkrip Speak BCT meleset.
- Selesai: pilihan Suara latar, setting lama, pemutar Android, channel, pengait lifecycle, generator, dan delapan aset OGG dihapus. Setting lama diabaikan. Pelafalan, prompt HSKK dan jalur rekam/putar tetap ada. Catatan Speak BCT di empat bahasa menyebut bahwa pengenal dalam Bicara langsung mungkin memerlukan internet.
- File: `mobile/lib/app/{app,native}.dart`, `mobile/lib/ui/{settings,shell}.dart`, `mobile/lib/i18n/keys.g.dart`, `content/i18n/{id,en,th,vi}.js`, `MainActivity.kt`, penghapusan `Bgm.kt`, aset `res/raw/bgm_*.ogg`, dan `art/make_bgm.py`. `CLAUDE.md` dan `CHANGELOG.md` diperbarui.
- Temuan: cek ketersediaan ASR rekaman bersifat umum dan belum membuktikan dukungan input berkas Mandarin. Android dapat memilih jalur berbeda untuk rekaman dan Bicara langsung. Flutter menampilkan kandidat pertama yang dipilih pengenal tanpa pemilih alternatif. Penyebab transkrip yang meleset belum direproduksi pada HP pengguna. Penilaian BCT dan model yang dipakai di main tetap berlaku.
- Verifikasi: analisis Dart bersih, kompilasi Kotlin Android berhasil, tes pembentukan kandidat ASR lulus, dan 14 tes terarah Speak BCT, i18n, serta backup lulus. Suite Flutter `--update-goldens`: 518 lulus, 130 dilewati.
- Handoff: terapkan `XueCi-Audit-Hapus-Suara-Latar.patch` pada basis di atas setelah cek status main. Uji rekaman dan Bicara langsung dengan kalimat referensi yang sama di HP pengguna. Kumpulkan hasil mentah transkrip sebelum kirim untuk menentukan apakah masalah ada pada audio, layanan, atau pemilihan kandidat. Tunggu izin terpisah untuk push dan build paket.

## AUTO-CHECKPOINT · 26 November 2026 · Optimasi desain XueCi
- Tujuan: menindaklanjuti audit desain lintas layar dan menggabungkan penghapusan suara latar serta perbaikan efek jawaban dari patch sebelumnya.
- Speak BCT: kartu level besar di tengah yang bertumpuk saat ruang sempit, alternatif transkrip dipilih sebelum Kirim bila pengenal menyediakan lebih dari satu, tombol Putar/Rekam ulang/Kirim berlabel, prompt berhenti saat mikrofon aktif, serta halaman hasil yang bisa kembali ke riwayat. Teks pratinjau dipakai langsung sehingga tidak menjalankan NLU ulang setiap pembaruan posisi audio. Penilaian dilakukan pada transkrip pilihan pengguna.
- Layar lain: kelompok Simulasi dan Progres Ranah di Ujian, indikator siap diulang terpisah dari prakiraan BCT, statistik inti tampil lebih awal, filter Daftar menyesuaikan lebar, kartu merespons ukuran layar dan teks, judul HSKK dapat membungkus, pengaturan Bahasa dan Cadangan lebih awal. Beranda HSK, tata bahasa, splash, akses cadangan, dan tema diperiksa melalui tes layar/fungsi yang tersedia.
- Patch gabungan menghapus Suara latar dari UI dan Android. Efek jawaban Tes Penempatan, Tes Ranah, dan kuis dibetulkan. Perubahan terdapat di `mobile/lib/ui/`, jembatan Android `MainActivity.kt`, lokalisasi empat bahasa, dan tes layar/suara.
- Verifikasi: suite Flutter dengan pembaruan golden mencatat 521 tes lulus dan 130 dilewati. Pemeriksaan kontras mencatat 51 tes lulus. Analisis Dart bersih dan kompilasi Kotlin Android berhasil.
- Handoff: basis `b79fe82`. Terapkan `XueCi-Optimasi-Desain.patch` dan cek perbedaan bila salah satu patch lama telah masuk. Jalankan tes dan build rilis hanya setelah persetujuan. Belum ada pengukuran jangkauan jempol atau akurasi pengenal asli di HP pengguna.

## AUTO-CHECKPOINT · 26 November 2026 · Rilis v1.13.2
- Tujuan: menyiapkan APK final dan AAB bertanda tangan Play dari optimasi desain yang telah diverifikasi.
- Perubahan rilis: catatan versi di `CHANGELOG.md`. Setelah CI mendeteksi kontras rendah pada Statistik HSK tema gelap dan hitam, `mobile/lib/ui/stats.dart` menambahkan dasar gelap di bawah pemilih level dan meningkatkan kontras ringkasan serta teks band.
- Handoff: gunakan workflow `Build APK` pada commit persis rilis ini. Verifikasi hasil workflow, APK yang diterbitkan, dan checksum AAB dari transport terenkripsi sebelum mengirim. Belum ada validasi pengenal suara di perangkat pengguna. Publikasi ke Google Play memerlukan instruksi terpisah.

## AUTO-CHECKPOINT · 1 Desember 2026 · Perbaikan R8 Release Build & Dokumentasi Build (Antigravity)
- Sedang dikerjakan oleh: *(kosong — selesai, siap digabung ke `main`)*
- Tujuan: memperbaiki kegagalan R8 pada build rilis v1.14 (`build-apk.yml` run `46770629391`, missing Play Core classes dari embedding deferred components Flutter), mengaudit semua risiko R8 `fullMode`, memperbaiki `flutter.yml` agar tidak gagal push APK >100 MB ke cabang git `ci-out/`, serta mendokumentasikan `Android release build` di `CLAUDE.md`.
- Cabang & commit: cabang `antigravity/fix-r8-rules` (di atas `main` `108a3f5`; push langsung ke `main` diblokir kebijakan sandbox `HTTP 403`):
  - `1e64682` — `[Antigravity] fix(android): R8 rules for Play Core and release build`
  - `1f3da23` — `[Antigravity] fix(ci): keep release APK out of ci-out git branch and capture R8 missing_rules`
- File yang berubah:
  - `mobile/android/app/proguard-rules.pro`: tambah `-dontwarn com.google.android.play.core.{splitcompat,splitinstall,tasks}.**` (terverifikasi lewat `jdeps -v flutter.jar`), perketat `@android.webkit.JavascriptInterface` menjadi `-keepclasseswithmembers` + `-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod` untuk R8 `fullMode`, tambah `-keepclasseswithmembernames,includedescriptorclasses` untuk `native <methods>` di `sherpa-onnx`.
  - `.github/workflows/flutter.yml`: simpan APK rilis di root workspace (`XueCiMandarin-alpha.apk`) agar `ci-out/<branch>` hanya memuat log/screenshot (tidak menabrak batas file git 100 MB GitHub), serta catat ukuran APK di `summary.txt` dan `missing_rules.txt` di `build.txt`.
  - `CLAUDE.md`: tambah bagian `## Android release build`.
  - `mobile/assets/legal/licenses.txt`: sudah memuat lisensi Apache-2.0 untuk `sherpa-onnx`, `vits-icefall-zh-aishell3`, dan `sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23` (tidak perlu diubah).
  - File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`) tidak disentuh.
- Hasil CI:
  - Workflow `flutter.yml` run `46774912600` (https://github.com/armstrang/XueCi/actions/runs/46774912600) pada `antigravity/fix-r8-rules` (`1f3da23`): **HIJAU (success, 9m25s)**.
  - Ringkasan `ci-out/antigravity/fix-r8-rules:summary.txt`: `assets: success`, `pub: success`, `analyze: success`, `test: success` (`+541 ~226: All tests passed!`), `apk: success`.
  - Ukuran APK rilis `arm64-v8a` dengan R8 `fullMode`: **173 MiB (`181.096.588 bytes` / 181,1 MB)**.
  - Catatan: `build-apk.yml` (rilis resmi) tidak dijalankan dan tidak ada tag dibuat (menunggu Claude).
- Uji perangkat: **belum diuji di perangkat** (VM ini tidak memiliki perangkat/emulator Android dan tidak punya akses internet ke Maven/GitHub releases).
- Risiko yang tersisa & langkah berikutnya:
  1. Gabungkan PR `antigravity/fix-r8-rules` → `main` (oleh Josh atau Claude) agar `flutter.yml` berjalan di `main` dan menerbitkan pre-release `v1.0-alpha-N` untuk uji perangkat Josh, sebelum Claude menjalankan ulang `build-apk.yml` v1.14.
  2. Uji APK rilis hasil R8 `fullMode` di HP Josh: buka aplikasi, putar suara offline `NeuralTts`, rekam & transkripsi di Bicara BCT (`NeuralAsr`), pasang `XueciWidget` & `XueciWordWidget`, buka sheet donasi (`Donate.kt`), dan buka latihan tulis Hanzi (`田字格`).
  3. Ukuran APK `arm64-v8a` mencapai 173 MiB (181,1 MB) terutama karena model TTS `vits-icefall-zh-aishell3` (~203,6 MB terekstrak). Masih di bawah batas unduhan 200 MB per perangkat Google Play untuk AAB split-ABI, namun mendekati ambang — patut dipantau untuk rilis berikutnya.

## AUTO-CHECKPOINT · 2 Desember 2026 · Pengemasan `.tar.xz` Ekstraksi Sekali Jalan + Pemangkasan Ukuran APK/AAB (Antigravity)
- Sedang dikerjakan oleh: *(kosong — selesai, siap digabung ke `main`)*
- Tujuan: memangkas ukuran APK (sebelumnya 181,1 MB) dan AAB Play (sebelumnya 168,8 MB, gagal push ke `aab-out` karena >100 MB dan mendekati batas unduhan 200 MB Play) dengan dua perbaikan tuntas:
  1. Mengemas model suara offline `sherpa-onnx` ke arsip `.tar.xz` deterministik yang diekstrak **sekali saja per pemasangan/pembaruan** di dalam aplikasi ke `noBackupFilesDir/sherpa/`.
  2. Memperbaiki kebocoran ABI di `build.gradle.kts` (plugin Gradle Flutter menimpa `ndk.abiFilters`, sehingga `sherpa-onnx.aar` sempat memasukkan `lib/x86_64/*` 37,4 MB + `lib/armeabi-v7a/*` 23,1 MB ke APK `arm64-v8a`, serta `libsherpa-onnx-c-api.so`/`cxx-api.so` 5,3 MB per ABI yang tidak dipakai Kotlin JNI).
- Cabang & commit: cabang `antigravity/compress-sherpa-models` (berbasis `origin/main` `91d6886`; push langsung ke `main` diblokir sandbox `HTTP 403`, sehingga dikirim lewat PR):
  - `f39679a` — `[Antigravity] perf(android): pack sherpa-onnx models as .tar.xz for one-time in-app extraction`
  - `2e6c9d8` — `[Antigravity] chore(ci): log APK and sherpa-onnx.aar entry sizes in build.txt`
  - `ff2926a` — `[Antigravity] perf(android): exclude unused ABI slices and sherpa C/C++ API libs from APK/AAB`
- File yang berubah:
  - `mobile/tool/fetch_sherpa.py`: mengemas file TTS inti (`model.onnx`, `lexicon.txt`, `tokens.txt`, `phone/date/number/new_heteronym.fst` — 31,2 MB mentah, membuang `rule.far`) ke `tts.tar.xz` (**24,6 MiB**) + `tts.sha256`, dan ASR int8 (24,2 MB mentah) ke `asr.tar.xz` (**16,6 MiB**) + `asr.sha256` (USTAR + LZMA preset 6).
  - `mobile/android/app/src/main/kotlin/com/armstrang/xueci/SherpaPack.kt` *(baru)*: ekstraktor `.tar.xz` atomik & *thread-safe* sekali jalan ke `noBackupFilesDir/sherpa/<name>/` dengan cap `.ready` SHA-256 (peluncuran berikutnya <1 md, bersih jika gagal/storage penuh, aman dari Android Auto Backup).
  - `mobile/android/app/src/main/kotlin/com/armstrang/xueci/NeuralTts.kt`, `NeuralAsr.kt`, `MainActivity.kt`: memakai `SherpaPack.ensureExtracted(...)` dan memuat model dari disk lewat `newFromFile` (`assetManager = null`), dengan fallback aset lama; `MainActivity` memicu ekstraksi paket ASR di latar tanpa memuat bobot ONNX ASR ke RAM sebelum mikrofon ditekan.
  - `mobile/android/app/build.gradle.kts`: tambah `androidResources { noCompress += "xz" }`, dependensi `org.tukaani:xz:1.10`, dan `packaging { jniLibs { excludes += ... } }` untuk membuang ABI di luar `targetAbis` serta `libsherpa-onnx-{c,cxx}-api.so`.
  - `mobile/assets/legal/licenses.txt`: tambah pemberitahuan lisensi 0BSD / Public Domain untuk XZ for Java (`org.tukaani:xz`).
  - `.github/workflows/flutter.yml`: catat 30 entri terbesar APK dan verifikasi `readelf -d` `DT_NEEDED` pada `libsherpa-onnx-jni.so` di `build.txt`.
  - `CLAUDE.md` & `AUTO-CHECKPOINT.md`: dokumentasi pembaruan build rilis & checkpoint.
  - File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - Lokal: `python3 -m py_compile mobile/tool/fetch_sherpa.py` + uji round-trip USTAR `.tar.xz` deterministik lulus.
  - CI `flutter.yml` run `46790487747` (https://github.com/armstrang/XueCi/actions/runs/46790487747) pada `ff2926a`: **HIJAU (success, 8m53s)** — `assets: success`, `pub: success`, `analyze: success`, `test: success` (`+541 ~226`), `apk: success`.
  - Ukuran APK rilis `arm64-v8a` dengan R8 `fullMode`: turun dari **181,1 MB (173 MiB)** → **104,2 MB (100 MiB / `104.241.436 bytes`)** (**−76,9 MB / −42,4%**).
  - Verifikasi ELF `readelf -d` pada `lib/arm64-v8a/libsherpa-onnx-jni.so`: hanya membutuhkan `libandroid.so`, `liblog.so`, `libonnxruntime.so`, `libm.so`, `libdl.so`, `libc.so` (nol ketergantungan pada `c-api`/`cxx-api`).
  - Proyeksi AAB Play 2-ABI (`arm64-v8a` + `armeabi-v7a`, DEFLATE): turun dari **168,8 MB** → **~91 MB** (**di bawah batas 100 MB git GitHub `aab-out`**), dengan unduhan Play per perangkat `arm64-v8a` sekitar **~74 MB** (jauh di bawah batas 200 MB).
  - `build-apk.yml` (rilis resmi) tidak dijalankan dan tidak ada tag dibuat (menunggu Claude).
- Uji perangkat: **belum diuji di perangkat** (ekstraksi `.tar.xz` pertama kali, `NeuralTts`, `NeuralAsr`, Bicara BCT, widget, donasi, dan tulis Hanzi masih perlu diuji di HP Josh setelah PR digabung dan alpha `v1.0-alpha-N` terbit).
- Langkah berikutnya:
  1. Gabungkan PR `antigravity/compress-sherpa-models` → `main` (oleh Josh atau Claude) agar `flutter.yml` berjalan di `main` dan menerbitkan pre-release `v1.0-alpha-N` (~104 MB) untuk diuji Josh di HP.
  2. Setelah Josh mengonfirmasi ekstraksi pertama kali, TTS offline, dan ASR Bicara BCT berjalan mulus di HP, Claude dapat menjalankan ulang `build-apk.yml` untuk rilis resmi v1.14 (ukuran AAB sekarang diperkirakan ~91 MB, bahkan di bawah 100 MB).

## AUTO-CHECKPOINT · 2 Desember 2026 · Perbaikan Tulis Hanzi, System TTS, Upgrade ASR `multi-zh-hans`, & i18n 4 Bahasa Bicara BCT (Antigravity)
- Sedang dikerjakan oleh: *(kosong — selesai & CI hijau, menunggu persetujuan `"Simpan"` dari Josh sebelum merge ke `main`)*
- Tujuan: menindaklanjuti 4 temuan uji perangkat Josh pada `v1.0-alpha-51`:
  1. **Tulis Hanzi (`write_sheet.dart` + `sheet.dart`)**: mencegah modal tertutup saat menggambar goresan ke bawah (`draggable: false` pada `openWriteSheet` + `GestureDetector` menyerap *vertical drag* di area kanvas).
  2. **Hapus TTS bawaan robotik & optimalkan Suara Sistem HP**: menghapus `NeuralTts.kt` & model `vits-icefall-zh-aishell3` (Female 1–2 / Male 1–2), membersihkan cache lama `noBackupFilesDir/sherpa/tts`, meningkatkan pemilihan otomatis `SpeechEngine.kt` (prioritas `zh-CN`/`Hans` offline → suara sistem online → fallback `zh-TW`/`zh-SG` Mandarin), migrasi preferensi lama `neural:*`/`system` ke default sistem (`null`), dan menghapus popup paksa unduh TTS saat startup (`goal.dart`, `screens.dart`).
  3. **Upgrade ASR offline ke `sherpa-onnx-streaming-zipformer-multi-zh-hans-int8-2023-12-13` (Apache-2.0, 14.000 jam)** + optimasi audio & decoding (`NeuralAsr.kt`, `fetch_sherpa.py`, `talk.dart`): auto-deteksi `modelType = ""` (`zipformer2`), filter DC-blocker 1-pole, normalisasi gain lembut untuk suara pelan, padding hening awal 250 ms & akhir 500 ms, beam `maxActivePaths = 6`, aturan endpoint lebih ramah pembelajar, hotword kontekstual per skenario BCT (`hotwordsScore = 1.5f`), serta decoding ganda (dengan hotword + mentah) untuk rekaman Bicara BCT agar menampilkan 2 pilihan transkrip bila berbeda.
  4. **Lengkapi terjemahan 4 bahasa (`id`, `en`, `th`, `vi`) di Bicara BCT**: menerjemahkan semua 62 baris dialog klien utama (`dialog_i18n.dart` + `dialog.dart`) dan semua 20 skenario latihan + petunjuk kosakata (`practice.dart`), membuka terjemahan balon klien BCT A untuk semua 4 bahasa di `talk.dart`, memperbarui `talkNote` di `content/i18n/{id,en,th,vi}.js` agar jujur menyebut pengenalan suara & penilaian offline di HP, serta menambah tes otomatis anti-kebocoran bahasa Indonesia di `en`/`th`/`vi`.
- Cabang & commit: cabang `antigravity/fix-write-tts-asr-i18n` (berbasis `origin/main` `b728e4f`):
  - `526e031` — `[Antigravity] Fix Hanzi write sheet drag, use system TTS, upgrade offline ASR to multi-zh-hans, and localize Bicara BCT across 4 languages`
  - `2b7bf5a` — `[Antigravity] Guard _zhe(0) in TalkDialog._formatLine and fix openWriteSheet widget test`
- File yang berubah:
  - `mobile/lib/ui/{sheet,write_sheet,goal,screens,settings,talk}.dart`, `mobile/lib/app/app.dart`
  - `mobile/lib/app/talk/{dialog,practice}.dart`, `mobile/lib/app/talk/dialog_i18n.dart` *(baru)*
  - `mobile/android/app/src/main/kotlin/com/armstrang/xueci/{MainActivity,SpeechEngine,NeuralAsr}.kt`, hapus `NeuralTts.kt`
  - `mobile/tool/fetch_sherpa.py`, `mobile/assets/legal/licenses.txt`
  - `content/i18n/{id,en,th,vi}.js`
  - `mobile/test/audit_optimizations_test.dart`, `CLAUDE.md`, `AUTO-CHECKPOINT.md`
  - File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - CI `flutter.yml` run `46810081374` (https://github.com/armstrang/XueCi/actions/runs/46810081374) pada `2b7bf5a`: **HIJAU (success, 9m48s)** — `assets: success`, `pub: success`, `analyze: success` (0 error, 0 warning), `test: success` (`+544 ~226: All tests passed!`), `apk: success`.
  - Ukuran paket model ASR `assets/sherpa/asr.tar.xz`: **55,5 MiB (58,2 MB / `58.179.316 bytes`)** dari 72,8 MB mentah (`multi-zh-hans-int8-2023-12-13`), tanpa `tts.tar.xz`.
  - Ukuran APK rilis `arm64-v8a` dengan R8 `fullMode`: **114 MiB (`119.195.432 bytes` / 119,2 MB)**.
  - `build-apk.yml` tidak dijalankan dan tidak ada tag dibuat.
- Uji perangkat: **belum diuji di perangkat** (perlu uji langsung di HP Josh setelah PR digabung ke `main` dan `v1.0-alpha-52` terbit: goresan turun di latihan tulis Hanzi, suara sistem otomatis tanpa popup startup, akurasi ASR `multi-zh-hans` di HSKK & Bicara BCT, serta tampilan bahasa Thai/Inggris/Vietnam di Bicara BCT).
- Langkah berikutnya:
  1. Menunggu konfirmasi `"Simpan"` dari Josh untuk menggabungkan PR `antigravity/fix-write-tts-asr-i18n` → `main` (yang akan otomatis memicu `flutter.yml` di `main` untuk menerbitkan `v1.0-alpha-52`). *(Selesai — PR #6 digabung di `5983d89`, `v1.0-alpha-52` terbit.)*

## AUTO-CHECKPOINT · 2 Desember 2026 · Offline ASR Speaking Suite (+60 Percakapan Harian HSK 1–6, Shadowing, Full BCT Speaking, Grammar Shadowing, 30 Bicara BCT) (Antigravity)
- Sedang dikerjakan oleh: *(kosong — selesai & CI hijau, menunggu persetujuan `"Simpan"` dari Josh sebelum merge PR ke `main`)*
- Tujuan: memaksimalkan model ASR offline `multi-zh-hans` (55,5 MiB) yang sudah terpasang di aplikasi (+0 MB ukuran model, hanya +102 KB data teks terkompresi) ke seluruh materi XueCi tanpa mengubah `xc_schema`, tanpa mengubah kunci progres `xc_*`, dan tanpa menambah kepadatan halaman Beranda:
  1. **Universal `PhraseMic` & `openSpeakPhrase` (`word_ui.dart`)**: modal cek pelafalan serbaguna berbasis `SpeakArea` + `SpokenText` (skor per karakter hijau/merah + ketuk karakter merah untuk dengar ulang) untuk kata maupun kalimat di seluruh aplikasi.
  2. **Full BCT Speaking (`bct_engine.dart`, `bct_words.dart`, `bct_study.dart`)**: tombol mikrofon di seluruh 4.579 kata BCT A/B, kalimat contoh `BctExample`, sisi belakang kartu BCT, dan mode kuis baru `BctQuizKind.speak` ("Ucapkan") yang terhubung langsung ke jadwal FSRS `BProg` (tanpa mengubah skema penyimpanan).
  3. **Grammar Shadowing (`grammar.dart`)**: tombol `PhraseMic` tersusun rapi di bawah tombol speaker pada seluruh 3.036 kalimat contoh tata bahasa HSK 1–6 (451 poin) serta baris hasil latihan tata bahasa.
  4. **Sentence Shadowing Station (`shadowing.dart`, diakses dari tab `Bicara` / `hskk.dart`)**: latihan shadowing bebas offline (tidak mengubah FSRS/skema) untuk 5.334 kalimat HSK 1–6 serta 1.100 kalimat BCT A/B (300 A + 800 B), lengkap dengan skor per karakter, rata-rata sesi, dan kartu ringkasan.
  5. **Perluasan Percakapan Interaktif 4 Bahasa (`id`, `en`, `th`, `vi`)**:
     - **Bicara BCT**: diperluas dari 20 → **30 skenario** (`practice.dart`: 15 BCT A + 15 BCT B, masing-masing 2 varian detail acak, 4 bahasa).
     - **Percakapan Harian HSK 1–6 (`daily_talk.json` → `daily_talk.bin` 102 KB, `daily_talk.dart`, `ui/daily_talk.dart`, diakses dari `hskk.dart`)**: **60 skenario terkurasi** (tepat 10 topik per tingkat HSK 1–6 × 3 babak = 180 babak, 4 bahasa penuh, nol kebocoran bahasa Indonesia, nol bocor rahasia HSK), memakai alur rekam → putar ulang & pilih transkrip → kirim seperti Bicara BCT (dengan fallback otomatis ke live offline ASR) dan latihan bebas tanpa menyentuh FSRS.
- Cabang & commit: cabang `antigravity/asr-speaking-suite` (berbasis `origin/main` `5983d89`):
  - `6015aa9` — `[Antigravity] Add offline ASR Speaking Suite (BCT, Grammar, Shadowing, 60 HSK Daily Conversations, +10 Bicara BCT)`
  - `7399e05` — `[Antigravity] Fix nullable Word.zp handling in shadowing and grammar PhraseMic`
  - `d40d1b2` — `[Antigravity] Reset dailyTalkActive on route change and fix HskkScreen viewport scroll in test`
  - `2f5013f` — `[Antigravity] Initialize DailyTalkScreen synchronously from cached bank`
- File yang dibuat / diubah:
  - Baru: `content/speak/daily_talk.json`, `mobile/lib/app/daily_talk.dart`, `mobile/lib/app/speaking_i18n.dart`, `mobile/lib/ui/daily_talk.dart`, `mobile/lib/ui/shadowing.dart`, `mobile/test/speaking_suite_test.dart`
  - Diubah: `mobile/tool/make_assets.py`, `mobile/lib/app/{app,bct_engine}.dart`, `mobile/lib/app/talk/practice.dart`, `mobile/lib/ui/{word_ui,bct_words,bct_study,grammar,hskk,shell}.dart`, `mobile/test/talk_practice_test.dart`, `AUTO-CHECKPOINT.md`
  - File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - CI `flutter.yml` run `46828808181` (https://github.com/armstrang/XueCi/actions/runs/46828808181) pada `2f5013f`: **HIJAU (success, 10m38s)** — `assets: success` (`daily_talk.bin 102 KB`, 0 secret leaks), `pub: success`, `analyze: success` (0 error, 0 warning baru), `test: success` (`+548 ~226: All tests passed!` termasuk `speaking_suite_test.dart`, `talk_practice_test.dart`, `contrast_test.dart`, `a11y_test.dart`, `secret_test.dart`, `screens_test.dart`), `apk: success`.
  - Ukuran APK rilis `arm64-v8a`: **114 MiB (`119.431.226 bytes` / 119,4 MB)** — hanya +0,2 MB dibanding `v1.0-alpha-52` (`119,2 MB`).
  - `build-apk.yml` tidak dijalankan dan tidak ada tag dibuat.
- Uji perangkat: **belum diuji di HP fisik** (perlu uji langsung di HP Josh setelah PR digabung ke `main` dan `v1.0-alpha-53` terbit: `PhraseMic` di BCT & Grammar, kuis `BctQuizKind.speak`, `ShadowingScreen` HSK 1–6 & BCT A/B, 30 skenario Bicara BCT, serta 60 Percakapan Harian HSK 1–6 alur rekam → putar ulang → kirim).
- Langkah berikutnya:
  1. Menunggu konfirmasi `"Simpan"` dari Josh untuk menggabungkan PR `antigravity/asr-speaking-suite` → `main` (yang akan otomatis memicu `flutter.yml` di `main` untuk menerbitkan `v1.0-alpha-53`). *(Selesai — PR #7 digabung di `e5b960d`, `v1.0-alpha-53` terbit dan diuji Josh di HP.)*

## AUTO-CHECKPOINT · 2 Desember 2026 · Speaking v2 (120 Percakapan HSK + AI Lokal + Tanpa Pinyin HSK 4–6 + Pisah BCT Shadowing), Statistik Lanjutan di Lautan Jiwa, & Widget Streak (Antigravity)
- Sedang dikerjakan oleh: *(kosong — selesai & CI hijau, menunggu persetujuan `"Simpan"` dari Josh sebelum merge PR ke `main`)*
- Tujuan: menindaklanjuti 5 masukan uji perangkat Josh pada `v1.0-alpha-53`:
  1. **Tingkat kesulitan bertahap HSK 1–6 & BCT A/B (`daily_talk.dart`, `ui/daily_talk.dart`, `ui/shadowing.dart`)**:
     - HSK 1–2 & BCT A: Hanzi + Pinyin + Terjemahan langsung tampil.
     - HSK 3: Hanzi + Pinyin tampil; Terjemahan ketuk-intip (*Tap to peek*).
     - **HSK 4–6 & BCT B: Hanzi murni (TANPA Pinyin)** + Terjemahan ketuk-intip + kata kunci tanpa pinyin di HSK 4–6 + standar penilaian kelengkapan kalimat lebih ketat per level.
  2. **Perluasan variasi Percakapan Harian HSK 1–6 & Pelatih AI Lokal (`content/speak/daily_talk.json` → `daily_talk.bin` 300 KB, `daily_talk.dart`, `ui/daily_talk.dart`)**:
     - Diperluas dari 60 → **120 skenario** (tepat **20 topik per tingkat HSK 1–6** × **4 babak** = **480 babak**, 4 bahasa penuh `id`/`en`/`th`/`vi`, nol bocor bahasa Indonesia, nol bocor rahasia HSK) + **240 varian detail acak** (harga, waktu, menu, lokasi, dll. berganti tiap sesi).
     - **Pelatih AI Lokal (100% offline di HP)**: memanfaatkan `TalkNlu` (`talk_model.json`) + `TalkNlu.repair` + *homophone sound-folding* (`TalkNlu.fold`) + 1x klarifikasi kontekstual alami saat jawaban melenceng + jembatan respon adaptif NPC + penilaian 3 dimensi (**Relevansi**, **Kelengkapan**, **Kesopanan**), chip kata kunci cocok (`✓`), dan saran spesifik per babak dalam 4 bahasa.
  3. **Pemisahan Shadowing HSK vs BCT (`hskk.dart`, `talk.dart`, `shadowing.dart`, `shell.dart`)**:
     - **Shadowing Kalimat HSK** (5.334 kalimat HSK 1–6 saja) tetap di tab **HSKK**.
     - **Shadowing Kalimat BCT** (1.100 kalimat BCT A/B saja) dipindahkan ke halaman **Bicara BCT** (`talk.dart`, route `'bctshadow'`).
  4. **Statistik Lanjutan langsung di dalam Lautan Jiwa (`soul.dart`, `stats.dart`, `stats_analytics.dart`, `stats_adv.dart`)**:
     - Segmen tab atas di **Lautan Jiwa**: **`Lautan Jiwa | Statistik`** (4 bahasa, kontras WCAG lulus tema terang/gelap/hitam).
     - Menambahkan 4 kartu **Analitik Lanjutan** berbasis data lokal (nol ubah `xc_schema`): Peta Aktivitas 12 Minggu (84 hari + Streak aktif, Rekor terbaik, Hari aktif, Jam fokus utama), Tren 14 Hari (volume + akurasi + kecepatan median), Stabilitas Memori FSRS (5 kategori) + Proyeksi Beban Ulang 7 Hari, serta Peta Penguasaan Lintas Mode (HSK 1–6, Tata Bahasa 451 poin, BCT 4.579 kata, HSKK).
  5. **Widget Streak Android (`XueciStreakWidget.kt`, `widget_streak_{compact,wide}.xml`, `widget_streak_info.xml`, `AndroidManifest.xml`, `MainActivity.kt`, `app.dart`)**:
     - Responsif **`2×2`** (kompak) hingga **`4×2`** (lebar dengan strip lingkaran 7 hari terakhir `S S R K J S M` + rekor terbaik + target hari ini).
     - Tema ekspresif otomatis berubah antara **Menyala / Lit** (gradien hangat api oranye-emas) dan **Pengingat / At Risk** (latar indigo tenang dengan bingkai amber), lengkap dengan deteksi pergantian hari tengah malam lokal (`litDay`) secara otomatis walau aplikasi belum dibuka.
- Cabang & commit: cabang `antigravity/speaking-v2-stats-streak` (berbasis `origin/main` `e5b960d`):
  - `01d72e9` — [Antigravity] Speaking v2 (120 HSK Daily Talk + Local AI + no-pinyin HSK 4-6 + BCT Shadowing split), Soul Sea Advanced Stats & the study streak widget
  - `9de3f45` — `[Antigravity] Fix WCAG contrast on Soul/Stats, remove fixed-height bigtext overflow in AdvStats, and update BCT A finder`
  - `e8c1c50` — `[Antigravity] Balance Speak BCT picker top padding on small phones`
  - `737467c` — `[Antigravity] Center Speak BCT cards cleanly on small phones (top padding 84)`
- File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - CI `flutter.yml` run `46896623899` (https://github.com/armstrang/XueCi/actions/runs/46896623899) pada `737467c`: **HIJAU (success, 9m4s)** — `assets: success` (`daily_talk.bin 300 KB`, 0 secret leaks), `pub: success`, `analyze: success` (0 error/warning baru), `test: success` (**`+550 ~226: All tests passed!`** termasuk `speaking_suite_test`, `contrast_test`, `bigtext_test`, `a11y_test`, `secret_test`, `screens_test`), `apk: success` (Kotlin + XML Streak Widget kompilasi bersih).
  - Ukuran APK rilis `arm64-v8a`: **115 MiB (`119.709.177 bytes` / 119,7 MB)** (+0,27 MB dari `v1.0-alpha-53`).
  - `build-apk.yml` tidak dijalankan dan tidak ada tag dibuat.
- Uji perangkat: **belum diuji di HP fisik** (menunggu persetujuan `"Simpan"` dari Josh untuk merge PR ke `main` agar `v1.0-alpha-54` terbit).
- Langkah berikutnya:
  1. Menunggu konfirmasi `"Simpan"` dari Josh untuk menggabungkan PR `antigravity/speaking-v2-stats-streak` → `main` (memicu `flutter.yml` di `main` untuk menerbitkan `v1.0-alpha-54`). *(Selesai — PR #8 digabung di `01c7e67`, `v1.0-alpha-54` terbit dan diuji Josh di HP.)*

## AUTO-CHECKPOINT · 2 Desember 2026 · Pre-Flight v1.14 / Play Store Audit: Unified Soul Sea Stats, Interactive Charts, RAM/Storage Safety & 16 KB ELF Audit (Antigravity)
- Sedang dikerjakan oleh: *(kosong — PR #9 digabung ke `main` atas persetujuan `"Simpan dan push"` dari Josh)*
- Tujuan: menindaklanjuti hasil wawancara `/grill-me` pra-rilis publik v1.14 / Google Play Store:
  1. **Hapus halaman ganda Statistik (`app.dart`, `shell.dart`, `screens.dart`, `soul.dart`)**:
     - Route `'stats'` kini membuka **Lautan Jiwa → tab Statistik** (`app.soulTab = 1`) sehingga pintasan dari kartu Penguasaan di Beranda langsung menuju satu halaman statistik terpadu tanpa duplikasi.
     - Stempel ranah (`SoulOrbButton`) ikut aktif di `'stats'` (mengetuknya dari tab Statistik kembali ke tab Lautan Jiwa), dan navigasi balik menghormati `app.prevScreen`.
  2. **Statistik Lanjutan Interaktif & Collapsible Word Map (`stats_adv.dart`, `stats.dart`, `speaking_i18n.dart`)**:
     - **Heatmap 12 Minggu**: sumbu hari sesuai kalender, sumbu bulan tanpa tumpuk, legenda intensitas (*Sedikit → Banyak*), serta ketuk sel untuk melihat tanggal + jumlah jawaban (dengan label TalkBack `Semantics`).
     - **Tren 14 Hari**: sumbu tanggal (awal/tengah/hari ini), legenda warna akurasi (`≥80%`, `60–79%`, `<60%`), dan ketuk batang untuk detail harian.
     - **Peta Kata HSK**: dibungkus akordeon `_Fold` agar tab Statistik tetap ringkas.
  3. **Hemat RAM, Low-Storage, Baterai & Audit 16 KB Play Store (`NeuralAsr.kt`, `SherpaPack.kt`, `MainActivity.kt`, `flutter.yml`)**:
     - `MainActivity.onTrimMemory()` melepas bobot ONNX (~70–90 MB native RAM) via `NeuralAsr.unloadRecognizer()` (aman thread dengan `liveActiveCount` + `recognizerLock`) saat app di background/RAM rendah.
     - `MainActivity.onResume()` memperbarui `enableHighRefreshRate()` secara adaptif saat Battery Saver diubah.
     - `SherpaPack.ensureExtracted()` memeriksa sisa storage via `StatFs` (margin 110 MB) dan `NeuralAsr` tidak menonaktifkan ASR permanen saat gagal sementara karena storage penuh.
     - Audit otomatis **16 KB ELF page-size alignment** (`readelf -lW`) ditambahkan di `.github/workflows/flutter.yml`.
- Cabang & PR: PR #9 (`antigravity/v114-preflight-polish`, berbasis `origin/main` `01c7e67`, commit `16f7fce` + `db3e401`).
- File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - CI `flutter.yml` run `46991580901` (https://github.com/armstrang/XueCi/actions/runs/46991580901) pada `db3e401`: **HIJAU (success, 10m21s)** — `assets: success`, `pub: success`, `analyze: success`, `test: success` (**`+550 ~226: All tests passed!`** termasuk `a11y_test`, `contrast_test`, `bigtext_test`, `rotate_test`, `secret_test`, `screens_test`, `speaking_suite_test`), `apk: success` (`115 MiB` / `119.709.177 bytes`).
  - **Audit 16 KB ELF Google Play (`arm64-v8a`)**: **ALL PASS (`>= 0x4000`)** — `libapp.so (0x10000)`, `libflutter.so (0x10000)`, `libonnxruntime.so (0x4000)`, `libsherpa-onnx-jni.so (0x4000)`.
- Catatan Handoff v1.14 untuk Claude (sebelum menjalankan `build-apk.yml` untuk rilis resmi Play Store):
  1. `docs/privacy/index.html` (baris 96): perbarui klaim "model suara offline tertanam" → pelafalan memakai TTS sistem HP (sedangkan ASR offline tetap tertanam di perangkat), plus sebutkan Widget Streak baru.
  2. `CHANGELOG.md` (`## v1.14`) & `store/listing.md` (4 bahasa): selaraskan narasi ASR offline + TTS sistem HP, serta tambahkan 120 Percakapan Harian HSK + AI Lokal, Shadowing HSK/BCT, Statistik Lanjutan Lautan Jiwa, dan Widget Streak.
  3. `.github/workflows/build-apk.yml` (step `Seal the Play bundle`): AAB 2-ABI diproyeksikan ~106–112 MB (melebihi batas blob 100 MiB GitHub di branch `aab-out`) — disarankan pecah `XueCiMandarin.aab.enc` dengan `split -b 80m` sebelum `git push aab-out`.
  4. Jalankan ulang `store_device_test` untuk memperbarui screenshot `8-stats`.
- Uji perangkat: **belum diuji di HP fisik** (menunggu `v1.0-alpha-55` selesai dibangun dari `main`).

## AUTO-CHECKPOINT · 4 Desember 2026 · Desain v14 (Fase 0–6) di Flutter, semua putaran prototipe (Claude)

Status: **belum di-commit**. Josh menyetujui "fase 0 sampai 6 kerjakan sekarang" lalu "Terapkan semuanya" untuk sisa daftar. Commit dan push menunggu kata **Simpan**. Build menunggu **build sekarang**.

Yang dikerjakan (semua di `mobile/lib/ui/`, catatan arsitektur di `CLAUDE.md` › *Look and motion* › v14):
- **Fondasi gerak** `motion.dart`: pegas gaya SwiftUI (`Spr`), `SpringValue`, `TapOrigin`, mode gerak ringan.
- **Langit lukis** `sky.dart` + `sky_pal.dart`: tema `pagi` (light), `sore`, `malam` (dark), `giok`, `giokm`, `black`, auto menurut jam/sistem.
- **Panggung layar** `stage.dart`: geser antar-tab, halaman tumbuh dari tombol, tepi kiri untuk kembali. `sheet.dart` lembar berpegas.
- **Home** `home14.dart` (ponsel dan sekarang juga tablet, kolom tengah + penguasaan kata), bola kata `orb.dart` dengan tip kata yang ikut berputar di Lautan Jiwa, bola Home terbang ke Lautan Jiwa (`flight.dart`), pindah dunia lewat kabut (`world_shift.dart`).
- **Dunia BCT**: menara peringkat + lembar Jalan niaga + chip "+n kata kuat" + morf menara→kota (`bct_tower.dart`); 商海 lengkap (`word_city.dart`: gedung per topik, panel gedung, air, perahu, tahan-geser, latih per gedung); sempoa niaga dan buku besar (`niaga.dart`); Bicara BCT gaya chat (bilah kesabaran, langkah baik, chip petunjuk, stempel 好); Ujian BCT (`_BctHero`).
- **Pembuka** tinta (`splash.dart`) + Pengaturan › Putar pembuka / versi singkat; judul besar melipat (`FoldTitle`); pilihan tema bergambar; mikrofon pil; kartu simulasi berdering kesiapan.
- **Huruf UI** Hanken Grotesk 300–800 menggantikan Plus Jakarta Sans (+ Ma Shan Zheng untuk kuas, Newsreader untuk sapaan; semua OFL, lisensi di `assets/legal/licenses.txt`, skrip `mobile/tool/make_v14_fonts.py`). File `pjs-*.ttf` dihapus; skrip art ikut memakai `hg-*`.
- **Widget Android**: langit lukis dari app (`widget_sky.dart` → `files/widget_sky_{pagi,sore,malam}.png`), widget ranah 4×2 dengan nama ranah kuas dan tombol Mulai, versi 2×2 dengan cincin tahap. **Kotlin/XML belum dikompilasi** (hanya CI).
- **Fase 6**: upacara gerbang tersegel (`gate_rite.dart`). Teks di blok segel i18n. Tangkapan layarnya hanya dengan `GATE=1`, tidak di-commit.
- Donasi 护法 dan HSKK per jenis soal ternyata sudah versi v14 di basis kode sebelumnya, jadi tidak diubah.
- Dibersihkan: `SoulOrb`, `GlowBackground`, `DriftGlow`, `_HomeTall`/`_HomeWide`. Pangkat yang belum dicapai digambar dengan tinta.

Tes: `flutter analyze` bersih. Run penuh terakhir di versi final: 702 lulus, 226 dilewati, 0 gagal. `contrast_test` mencakup enam tema plus Statistik BCT, Home BCT dan Ujian BCT. `test/v14_test.dart` (pegas, gestur, penerbangan bola, judul melipat, 商海, sempoa, menara, morf, tablet, putar ulang pembuka, tip bola), `test/widget_sky_test.dart`, layar chat di `test/talk_recognition_screen_test.dart`. Tangkapan layar di `test/v14/` (di-ignore).

Belum teruji: semua di perangkat (kelancaran, widget, pembuka, huruf baru), dan kompilasi Kotlin widget.

## AUTO-CHECKPOINT · 4 Desember 2026 · v14 "100 %": prototipe Kabut Hidup diterapkan ke semua layar (Claude)

Status: **belum di-commit** (menunggu **Simpan**), tidak ada build (menunggu **build sekarang**). Josh menyetujui spesifikasi fase A–F dengan "ya".

- **Warna aksen ikut lukisan**: `Th.acc` = `SkyPal.primary` (pagi terakota, sore biru, malam/hitam peach, giok hijau, giok malam mint). Sapaan ikut lukisan yang dipilih (`App.dayPart`, auto = jam). Tombol Mulai widget ranah memakai `wr_go` (terakota siang, peach malam; Kotlin/XML belum dikompilasi).
- **Komponen bersama** `mobile/lib/ui/kit.dart`: judul layar Newsreader di atas langit, judul bagian, tombol Mulai berpil + riak tinta, tombol tonal, pil kecil, ubin pastel dengan angka hidup, segmen berlensa geser, kartu jenis, segel, chip kata yang bisa diintip (`peek.dart`), tombol bulat kabut, kertas, bilah isi, pinyin di atas hanzi.
- **Layar**: Home (ubin 卡问语词), Home BCT (Latihan kerja + ubin), menara BCT, kuis (bilah segmen, stempel 对/错, umpan balik di kertas), kartu (tag geser), HSKK (kartu jenis, pratinjau, mikrofon besar), Ujian (hero, grafik, kartu ranah/peringkat), Bicara BCT (kartu klien, gelembung suara), Lautan Jiwa (`soul_dial.dart`: cincin lima unsur yang berputar, panel unsur, perjalanan 14 hari; statistik lengkap lewat "Statistik lengkap"), **Lautan Niaga** (judul + 商海 kuas, kota dengan atap berbeda, penanda gedung, panah bulat, panel dengan segel dua huruf dan nama topik dari `mobile/lib/data/bct_topics.dart` untuk 98 topik × 4 bahasa, sempoa kayu dengan manik berlian + panel tiang yang bisa digeser dan tombol latihan, buku besar). Lembar: pegangan tarik, judul Newsreader, donasi dengan segel 护法 emas.
- **Huruf kuas** `brush.ttf` sekarang juga memuat segel topik dan 本时利信通海 (138 KB).
- **Tes**: run penuh 718 lulus, 226 dilewati, 0 gagal. `contrast_test` 0 temuan di enam tema (tes kini menganggap teks di bawah bilah tab sebagai tertutup). Gerbang dicek dengan `GATE=1` (gambar di `test/gate/`, tidak di-commit). Tes yang menyesuaikan UI baru: `screens_test` (BCT/Bicara), `speaking_suite_test` (statistik dari Lautan Jiwa), `v14_test` (商海), `talk_recognition_screen_test`.
- **Belum**: uji di HP (kelancaran pegas, sentuhan, widget), kompilasi Kotlin/XML (CI saja).

## AUTO-CHECKPOINT · 4 Desember 2026 · v14 "hidup": kuis instan, hub HSKK, grafik kemajuan, gerak (Claude)

Status: di-commit dan di-push ke `main` dengan `[skip ci]` setelah Josh bilang Simpan; tidak ada build. Josh menyetujui G1–G5 ("Ya G1-G5 kerjakan bergilir tanpa henti").

- **G1 Kuis & Kartu instan**:
  - Kuis langsung memakai semua unit di level: 10 soal (5/10/20). Kartu 15 (10/15/25).
  - Pil HSK, unit, dan jenis soal diganti satu baris `ScopeChip` yang membuka lembar Atur (`mobile/lib/ui/tune.dart`).
  - Layar hasil: cincin skor, stempel 好 dari 80%, perbandingan dengan ronde lalu (`xc_note.rq`), waktu, tombol "Ulangi yang salah" dan "n lagi".
  - Daftar kata: rel chip unit dan pembatas per unit. `unitBy` sekarang bawaannya 0 (semua).
- **G2 Hub HSKK**:
  - Tiga mode di atas: HSKK, Shadowing, Percakapan. Tiap mode punya satu mikrofon besar dan pratinjau kalimat atau situasi hari ini.
  - Bicara BCT memakai pola yang sama: Bicara klien dan Shadowing.
- **G3 Ujian**:
  - Kartu "Kemajuanmu" dengan tiga grafik yang menggambar diri dan bisa dibaca dengan jari:
    - Kata kokoh per minggu dari `Mem.k`, ditambah dua minggu putus-putus.
    - Simulasi dibanding batas 60.
    - Akurasi harian.
  - Kesiapan per bagian 听力/阅读/书写 di hero, jalur 初中后圆 dengan tanggal perkiraan 圆满.
  - Fungsi mesin baru `LM.solidTrend`, `LM.dailyAcc`, `LM.skillReady`, `LM.progressLevel` (tanpa kunci baru), diuji di `test/progress_test.dart`.
- **G4 Gerak**:
  - Segmen terisi saat dijawab, "+1" naik, tiga benar beruntun bersinar emas.
  - Kata yang tumbuh terbang ke segel Lautan Jiwa (`SealFlight`) dan segel membesar sekali.
  - Angka menghitung naik (`Count`/`RollNum`).
- **G5**: kontras tinta di atas lukisan, teks besar, label dobel dihapus.
- **Sisa yang diselesaikan** (Josh: "Kerjakan sisanya, kalau sudah selesai Simpan"):
  - Daftar: judul melayang menyebut unit yang sedang dilihat ("Daftar · Unit 03") saat semua unit tampil.
  - Hub HSKK: strip bicara 7 hari (jumlah jawaban dan rata-rata skor per hari). Disimpan di `xc_spk` sebagai `d` (30 hari, ikut cadangan). Kebijakan privasi menyebutnya.
  - Ujian BCT: kartu "Kemajuanmu" dengan tiga tab: pilar pangkat, latihan soal dibanding garis lulus pangkat berikutnya, buku besar 14 hari. Hanya data yang sudah ada.
  - Grafik: label garis lulus pindah ke sisi yang tidak ditempati titik terakhir.
- **Tes**: analyzer bersih. Run penuh 733 lulus, 226 dilewati, 0 gagal (termasuk kontras 6 tema, a11y, bigtext, secret).
- **Belum**: uji di HP, kompilasi Kotlin (tidak berubah di putaran ini).

## AUTO-CHECKPOINT · 7 Desember 2026 · Sistem Backup Fleksibel (`.huhulingo`), Log Jawaban Penuh, Smart Merge, Undo 1x & Google Drive Sync Gratis (Antigravity)
- Sedang dikerjakan oleh: *(kosong — PR #10 digabung ke `main` atas persetujuan Josh)*
- Tujuan: menindaklanjuti wawancara `/grill-me` tentang sistem backup `XUECI1` yang kurang fleksibel (berbasis `origin/main` `45f8d1e` / Huhulingo v2.0):
  1. **Format File `.huhulingo` (`HUHU2`) dengan Riwayat Jawaban Penuh (`backup.dart`, `learn.dart`)**:
     - `makeBackupBytes` menyimpan progres lengkap + `logR`/`logA` penuh dalam format biner terkompresi DEFLATE berheader `HUHU2\n`, sehingga Heatmap 12 Minggu, Tren 14 Hari, Jam Fokus, Kecepatan Median, kalibrasi FSRS-6, dan Look Back utuh 100% saat pindah HP.
     - `readBackupBytes` secara universal menerima `.huhulingo` (`HUHU2`) maupun file `.txt` berisi kode `XUECI1:`/`XUECI0:` lama (kompatibel penuh dengan `backup_test.dart` lama).
  2. **Smart Cross-Device Merge & Snapshot Pengaman Undo 1x (`backup.dart`)**:
     - `RestoreMode.merge` menggabungkan progres lintas perangkat (review FSRS terbaru per kata, deduplikasi log jawaban, union hari streak, HSKK, tata bahasa, BCT, hadiah/护法, Sharp Ear, Look Back, ujian simulasi, tanpa pernah menurunkan ranah/gerbang).
     - Snapshot pengaman lokal (`filesDir/pre-restore.huhulingo`, nol ubah kunci `xc_schema`) tersimpan otomatis sebelum restore untuk Undo 1 ketukan.
  3. **Native Android File SAF, Share & Open-With (`BackupFile.kt`, `MainActivity.kt`, `AndroidManifest.xml`)**:
     - Simpan ke File (`ACTION_CREATE_DOCUMENT`), Bagikan File (`FileProvider` + `ACTION_SEND`), Pulihkan dari File (`ACTION_OPEN_DOCUMENT`), serta buka langsung lewat *"Open with Huhulingo"* (`ACTION_VIEW` untuk `.huhulingo`).
  4. **Sinkronisasi Google Drive Opsional & Gratis (`DriveSync.kt`, `drive_sync.dart`, `build.gradle.kts`, `proguard-rules.pro`)**:
     - Tanpa server Huhulingo: memakai `play-services-auth:21.3.0` + panggilan HTTPS langsung ke Drive REST API v3 (`scope: drive.appdata`), menyimpan `huhulingo-sync.huhulingo` + 1 salinan sebelumnya (`huhulingo-prev.huhulingo`).
     - Jadwal sinkron hemat baterai: saat buka/kembali ke aplikasi (>15 mnt), setelah sesi belajar / masuk background bila ada perubahan, plus tombol *Sinkronkan Sekarang*.
     - Josh sudah mendaftarkan proyek Google Cloud Console (`External`, scope non-sensitive `drive.appdata`, Client Android Play Store & Alpha SHA-1 `AA:FE:57:86:78:E9:07:01:DC:EA:FA:5B:4A:A0:38:BA:FE:2D:83:9C`).
  5. **Layar Cadangan Baru Tanpa Kotak Teks `XUECI1` (`backup_sheet.dart`, `speaking_i18n.dart`, `screens.dart`, `shell.dart`)**:
     - UI ringkas 4 bahasa (`id`, `en`, `th`, `vi`): Kartu Google Drive Sync, File `.huhulingo` (Simpan / Bagikan / Pulihkan), Pratinjau Restore (*Gabung Progres (Disarankan)* vs *Timpa Penuh*), dan kartu *Batalkan Restore Terakhir (Undo)*.
- Cabang & PR: PR #10 (`antigravity/flexible-backup-drive-sync`, digabung ke `main` pada `ac81d84`).
- File milik Claude (`store/listing.md`, `docs/privacy/`, `CHANGELOG.md`, `.github/workflows/build-apk.yml`) **tidak disentuh**.
- Hasil verifikasi & CI:
  - CI `flutter.yml` di `main` run `47882519651` (https://github.com/armstrang/XueCi/actions/runs/47882519651) pada `ac81d84`: **HIJAU (completed: success)** — `assets: success`, `pub: success`, `analyze: success`, `test: success` (**`+804 ~229: All tests passed!`** termasuk unit & widget tes `backup_test.dart`, `contrast_test`, `bigtext_test`, `a11y_test`, `screens_test`, `secret_test`), `apk: success` (`120 MiB` / `125.275.468 bytes`, audit **16 KB ELF Google Play ALL PASS**).
  - Pre-release terbit: **`v1.0-alpha-72`** (https://github.com/armstrang/XueCi/releases/tag/v1.0-alpha-72).
- **Uji perangkat fisik (HP Android Josh):** **BERHASIL / PASS** pada `v1.0-alpha-72` (Google Drive Sync `drive.appdata` & File `.huhulingo` backup/restore/Smart Merge/Undo terverifikasi langsung di perangkat).
- **Handover untuk semua AI (Claude & ChatGPT):**
  - **Basis kode terkini (`main`):** `ac81d84` (Huhulingo v2.0 + PR #10 Sistem Backup Fleksibel & Google Drive Sync + `docs/index.html`).
  - **Tugas khusus Claude (file milik Claude, sebelum rilis resmi Play Store berikutnya):**
    1. Perbarui `docs/privacy/index.html` (ID & EN, bagian *Cadangan* & *Koneksi internet*): jelaskan format File `.huhulingo` (termasuk riwayat jawaban penuh) dan opsi **Sinkronisasi Google Drive (`drive.appdata`, opsional/opt-in, folder aplikasi tersembunyi milik user sendiri, tanpa server Huhulingo)**.
    2. Perbarui `CHANGELOG.md` & `store/listing.md` (4 bahasa) untuk menyoroti **File `.huhulingo`** (Simpan/Bagikan/Pulihkan + Gabung Progres / Timpa Penuh + Undo 1x) dan **Sinkronisasi Google Drive gratis**.
    3. Selaraskan deklarasi **Google Play Console → App content → Data safety** (Google Drive Sync opsional ke Drive pribadi user, *no data shared with third parties*).
  - **Catatan Google Cloud OAuth (sudah disiapkan Josh):** Proyek Google Cloud `External` aktif dengan scope non-sensitive `drive.appdata` + 2 Android OAuth Client (`com.armstrang.xueci`: SHA-1 Play Store App Signing Key & SHA-1 Alpha `AA:FE:57:86:78:E9:07:01:DC:EA:FA:5B:4A:A0:38:BA:FE:2D:83:9C`). Tinggal submit **Brand Verification** gratis di Verification Center bila belum, agar batas 100 user naik ke unlimited.
  - **Catatan ChatGPT / semua AI:** Jangan ubah kunci `xc_*` atau `xc_schema`; fungsi `makeCode`/`readCode`/`applyCode` tetap utuh untuk kompatibilitas mundur, sementara alur utama memakai `makeBackupBytes` (`HUHU2\n`), `readBackupBytes`, `applyRestore(..., mode: RestoreMode.merge|replace)`, dan `DriveSyncController` (`drive_sync.dart` + `DriveSync.kt`).



## AUTO-CHECKPOINT · 8 Desember 2026 · Dokumen untuk cadangan `.huhulingo` & Google Drive Sync (Claude)
- Menjalankan "Tugas khusus Claude" dari checkpoint Antigravity 7 Des (PR #10/#11). Commit `46e9266` (`[skip ci]`, tanpa build).
- `docs/privacy/index.html` (ID + EN, berlaku 8 Des 2026): bagian baru *File cadangan (`.huhulingo`)* dan *Sinkronisasi Google Drive (opsional)*: scope `drive.appdata`, mati sampai dinyalakan, isi = file cadangan lengkap dengan riwayat jawaban, `huhulingo-sync` + satu salinan sebelumnya, kapan sinkron, langsung HP → Google (HTTPS) tanpa server Huhulingo, yang disimpan di HP (waktu sinkron terakhir; email ditampilkan), cara memutus dan menghapus data tersembunyi di Drive. Juga `pre-restore.huhulingo` (Undo), koneksi internet, izin (akun Google lewat layanan Google Play), hapus data. Sudah tayang di GitHub Pages.
- `docs/terms/index.html`: cadangan = file `.huhulingo` atau Google Drive (opsional, akun Google pengguna sendiri).
- `docs/index.html`: kalimat "tidak dikirim ke mana pun" diganti (file cadangan / Drive milik sendiri, tanpa server).
- `CHANGELOG.md`: bagian `## v2.1` (file `.huhulingo`, Gabung/Timpa + Undo, Google Drive Sync). Belum dirilis.
- `store/listing.md`: deskripsi & catatan rilis **v2.1** empat bahasa (semua di bawah batas Play), izin dan catatan Data safety. Pasang di Play bersamaan dengan rilis v2.1; selama v2.0 tayang, pakai teks v2.0 di commit `45f8d1e`.
- `CLAUDE.md`: bagian Backup diperbarui (HUHU2, merge/replace, undo, Drive sync).
- Belum: Data safety di Play Console (Josh), Brand Verification Google Cloud (Josh), rilis v2.1 (`[release final 2.1]`, hanya atas izin Josh). Kode Drive Sync ditulis Antigravity dan diuji Josh di HP (alpha-72); Claude hanya membaca kodenya untuk dokumen, tidak mengujinya.

## AUTO-CHECKPOINT · 8 Desember 2026 · Tombol Cadangan yang mudah digapai (Claude)
- Permintaan Josh: tombol cadangan dipindah ke tempat yang mudah dijangkau. Pilihan Josh (setelah melihat mock): **ikon awan di kapsul Beranda** + **baris pertama Pengaturan**. Commit `[skip ci]` (Josh: push tanpa alpha).
- `ui/backup_sheet.dart`: `BkCloud` (ikon + titik kuning), `bkCloudIc()` (awan / awan+centang = tersinkron Drive / awan+panah = sedang sinkron), `bkCloudLabel()` (TalkBack: "Cadangan, <keadaan>"), `bkCloudSub()` ("5 menit lalu · email" saat Drive aktif, selain itu cadangan file terakhir).
- `ui/home14.dart` + `ui/home.dart` (HP pendek): awan di kapsul antara koin 护 dan gerigi; gerigi tidak lagi punya titik. `app.openBackupSheet` (didaftarkan di `screens.dart`).
- `ui/settings.dart`: grup **Cadangan & Sinkron** paling atas; baris cadangan lama di grup Data dihapus.
- `app/app.dart` `bkLastAt()`: memakai waktu sinkron Drive terakhir bila terhubung dan lebih baru dari `xc_bk` (kunci tidak berubah). `app/drive_sync.dart`: `debugState()` khusus tes.
- `ui/icons.dart`: `I.cloud`, `I.cloudOk`, `I.cloudUp`. `app/speaking_i18n.dart`: `bkGroup`, `bkDueAria`, `bkAgo()` (4 bahasa).
- Tes: `test/bk_cloud_test.dart` (keadaan, label, waktu relatif 4 bahasa, ketuk awan membuka lembar Cadangan, tangkapan layar `test/goldens/bk-*`). `CLAUDE.md` + `CHANGELOG.md` `## v2.1` diperbarui.
- Lokal: `flutter analyze` bersih, `flutter test --update-goldens` (cara CI) **+816 ~229 semua lulus** (termasuk contrast, a11y, bigtext). Belum diuji di HP Josh; tidak ada alpha (commit `[skip ci]`), jadi perubahan ini masuk alpha berikutnya atau rilis v2.1.

## AUTO-CHECKPOINT · 8 Desember 2026 · README baru + riwayat commit atas nama Josh (Claude)
- **Riwayat `main` ditulis ulang** atas permintaan Josh (grafik Contributors): semua 261 commit kini author dan committer `Sultan Jorgi <32195239+armstrang@users.noreply.github.com>`; commit yang dulu ditulis Claude diberi `Co-Authored-By: Claude` bila belum ada. Isi file sama persis (tree identik). Kode commit di checkpoint ini dan di `store/listing.md` sudah diganti ke kode baru.
- Riwayat lama disimpan di branch `backup/before-author-rewrite` (`f3da2ed`); tag rilis (v2.0, alpha, …) masih menunjuk commit lama. Tanda tangan commit lama (Verified) hilang di riwayat baru.
- **Untuk Antigravity / ChatGPT / sesi lain:** salinan lama harus disinkron ulang: `git fetch origin && git reset --hard origin/main` (simpan dulu pekerjaan sendiri). Jangan push riwayat lama kembali ke `main`.
- Mulai sekarang commit ke `main` atas nama Josh dengan baris `Co-Authored-By` untuk AI-nya (aturan di `CLAUDE.md` › Rules).
- `README.md` baru: ikon + tombol Google Play/APK + lencana + 4 screenshot HP (`store/listing/s26-id`), fitur ringkas, paragraf English, struktur repo dilipat, sumber data. Tanpa bagian pembuat (Josh). Kalimat "ditulis oleh Claude" tetap di Sumber data.
- Commit `[skip ci]` (tanpa alpha).

## AUTO-CHECKPOINT · 8 Desember 2026 · Semua rilis alpha dihapus (Claude)
- Atas permintaan Josh: 68 rilis pre-release `v1.0-alpha…v1.0-alpha-72` dan 72 tag alpha dihapus permanen lewat workflow sekali pakai di branch `cleanup/delete-alpha` (branch itu menghapus dirinya sendiri). Rilis resmi v1.0–v2.0 dan `dev-flutter-sdk` tetap.
- `flutter.yml`: nomor alpha berikutnya = tertinggi + 1, minimal **73** (nomor lama tidak dipakai ulang). `CLAUDE.md` › CI ikut diperbarui.

## AUTO-CHECKPOINT · 10 Desember 2026 · PR #14 silabus: perbaikan tampilan + isi (Claude)
Branch `antigravity/syllabus-roadmap-3d`, PR #14 (draft, belum di-merge). **Lanjutkan dari commit terbaru branch ini, bukan dari `4108486`.**

**Commit `1f464e3` (tampilan + tes):**
- `MedallionTrail` (huhu_art.dart) menggantikan `PathTrailPainter`: jalur putus-putus diukur setelah layout lewat setiap `Medallion3D`, jadi selalu menyambung ke bab (jarak tetap 106/112 px meleset di gerbang, pil, banner).
- Baris Tahap 0 memakai `_singleNodeRow` (baris tetap 100 px meluap 43 px).
- Ikon aplikasi sendiri (`I.lock/check/star/flame`, `_Glyph`) dan 破 di batu Uji Loncat; tinta medali terkunci tema terang `#4C5361` (kontras 5,0).
- Papan gerbang Pailou memakai font aplikasi (hanzi tampil kotak sebelumnya).
- Header silabus dan pil "Ketuk Orb · Laoshi Huhu" di Beranda: `Compact(max: 1.15)` untuk teks besar.
- `syllabus_test` menunggu timer start-up; `orb_peek_test` membuka peek dari chip di halaman polos (Beranda tidak lagi punya chip kata hari ini).

**Commit isi (setelah `1f464e3`):**
- **Kata per bab dari dialog bab sendiri.** `mobile/tool/make_syllabus_core.py` → `mobile/lib/app/syllabus_core.g.dart` (`syllabusDialogCore`: dailyId → hanzi). Sumber 1: kata level itu yang diucapkan di skenario `content/speak/daily_talk.json` bab tersebut (potong greedy longest-match atas seluruh daftar kata; kata yang muncul di ≥50 % dialog level dilewati). Sumber 2: arti Inggris (`em`) cocok dengan kata kunci topik `TOPICS` per bab. **Jalankan ulang tool setelah mengubah dialog, daftar kata, atau dailyId bab**; `syllabus_test` gagal bila ada bab tanpa daftar.
- `_buildHskLevel`: inti (daftar di atas; HSK 1–2 ditambah seed karakter) di depan, lalu kata umum level ("pelengkap") dibagi ke bab terkecil. Pass morfem lama dihapus (penyebab 之/与 di bab "Retur Barang"). `SyllabusChapter.core` = jumlah kata inti; `pillarWords` = inti, minimal 12 kata pertama. Tetap lossless (tes partisi lama lulus).
- Cakupan inti: HSK 1 77 %, HSK 2 44 %, HSK 3 40 %, HSK 4 33 %, HSK 5 25 %, HSK 6 20 % — dialog hanya 4 giliran, jadi sisanya kata pelengkap. **Pekerjaan konten berikutnya: dialog lebih panjang atau beberapa dialog per bab untuk HSK 3–6.**
- Pilar 1: 70 % `pillarWords` **kuat** (`levelOf ≥ 7`, `SyllabusEngine.strongLevel`), bukan sekadar pernah dilihat. Pilar 2: **semua** poin tata bahasa bab pernah dilatih. Migrasi misi tetap memakai rasio "pernah dilihat" ≥ 80 %.
- Tahap 0: urutan jawaban diputar per pelajaran (jawaban benar tidak selalu di atas); 0.3 jadi "Urutan Goresan & Cara Kerja Aksara" + kalimat urutan goresan (十: 一 lalu 丨) di 4 bahasa; teks Thai 0.3 dirapikan.
- Belum: modul BCT masih pembagian lama (tanpa dialog bisnis); pola tata bahasa masih dibagi menurut urutan buku (belum menurut dialog bab); bonus tulis masih "Tandai Selesai"; lembar silabus memakai `showModalBottomSheet` (belum `openSheet`) dan ketukan medali belum memakai `Hx`.
- Keputusan Josh yang ditunggu: chip kata hari ini (peek) hilang dari Beranda karena kartu kurikulum — kembalikan atau tidak.

## AUTO-CHECKPOINT · 10 Desember 2026 · PR #14 silabus: isi bab dan BCT selesai (Claude)
Branch `antigravity/syllabus-roadmap-3d`, PR #14 (draft, **belum di-merge**; merge hanya atas izin Josh). Commit sesudah `3b13873`:
- `4d9cd39` **Gulungan Lukisan** (pilihan Josh): peta jadi gulungan tangan (`ui/syllabus_scroll.dart`, `app/syllabus_content.dart`). Satu level = satu lukisan, empat fase = empat musim, tiap bab berdiri di tempat yang cocok dengan topiknya (13 tempat), bab selesai = segel merah, catatan budaya per fase, gerbang di ujung. `Medallion3D`, `MedallionTrail`, `LacqueredChest`, `PailouGate` dihapus.
- `e4b91a7` **isi bab**: tata bahasa per bab menurut kalimat dialog dan contohnya (`syllabusGrammar`), kata inti tambahan `HAND` (≥12 per bab HSK 2–6), 60 catatan bahasa HSK 4–6 (`app/syllabus_tips.dart`), 16 dialog misi BCT (`content/speak/bct_missions.py`), bonus tulis membuka lembar 田字格.
- Commit berikutnya (ini):
  - **Penutup dialog**: 60 dialog (h1…h6, nomor 01–10) yang berakhir dengan salah satu dari 8 pertanyaan penutup umum kini berakhir dengan pertanyaan yang cocok dengan adegannya (`content/speak/closing_turns.py`; jalankan pada `daily_talk.json` yang bersih dari git). Sekalian 12 hanzi di luar subset font diganti kata lain (刘海, 双刃剑, 噱头, 推诿, 沦为, 愧疚, 草莓, 氟 …; yang hanya ada di regex `re` boleh). Tes: kalimat terakhir unik, semua teks yang tampil ada di font.
  - **Kata inti lebih bersih** (`mobile/tool/make_syllabus_core.py`, sekarang perlu jieba): satu-hanzi yang hanya potongan kata lain tidak dihitung (`PIECES`: 熊 di 熊猫, 海 di 上海; `NOT_SAID` untuk kata baru yang jieba pun tidak kenal: 内卷, 网红, 端侧 …), juga kata yang melintasi batas kata jieba (有时 di 有时间, 天上 di 天天上; kecuali `SAID_ANYWAY`). Kata topik dari arti Inggris dicocokkan sebagai kata utuh (car ≠ care/card) dan `NOT_TOPIC` membuang yang kebetulan mirip (茶叶 "tea leaves" bukan cuti, 演出 bukan performa laptop). Bab yang jadi <12 ditambah `HAND` (mis. tukar ukuran baju: 衬衫 短裤 裙子 上衣 短 胖 瘦 双).
  - **BCT seperti bab HSK**: kata inti modul dari dialog bisnisnya (`syllabusBctCore`, dilengkapi kata modul sampai ≥12), poin tata bahasa BCT dibagi per modul, misi selesai saat dialog diputar sampai habis. Pilar kata = 70 % kata inti kuat (level ≥7); progres lama tetap dihargai bila ≥80 % kata modul pernah dilihat. Tombol kata membuka kartu kata inti yang belum kuat (`app.bctPendingWords`).
  - Pilar tata bahasa (HSK dan BCT) selesai hanya bila semua poin yang bisa dilatih sudah dilatih (membuka tidak lagi menandai); misi HSK selesai hanya setelah dialog selesai.
  - Lembar silabus memakai `openSheet` (pegas, pegangan, getar `Hx.sheet`), tanpa kartu di dalam lembar. Motif 渡船 digambar ulang (lambung penuh, atap anyaman, galah, lentera, riak).
- Cakupan kata inti: HSK 1 75 %, 2 70 %, 3 46 %, 4 30 %, 5 21 %, 6 18 % (dialog hanya 4 giliran); kata lain level itu tetap punya bab sebagai kata pelengkap yang tidak diminta pilar. Tata bahasa: tiap bab ≥1 poin, tiap poin di satu bab.
- Lanjutan (commit sesudah `9739d51`):
  - **Catatan Bahasa Ibu HSK 1–3**: 36 bab kini punya catatan sendiri (id/en/th/vi) di `app/syllabus_tips.dart`, terkait topik dan kalimat dialognya (mis. 往前走 di Tanya Arah, 两 vs 二 di Belanja, 没看过 di Film). Enam catatan umum lama hanya cadangan. Tes: tiap bab HSK 1–6 punya catatan sendiri, tidak ada yang kembar per level, semua hanzi ada di font.
  - **Tata bahasa BCT per dialog**: `make_syllabus_core.py` → `syllabusBctGrammar` (poin buku BCT A/B dari `v: bct A/B`, urutan belajar aplikasi, ditempatkan dengan aturan yang sama seperti bab HSK: fungsi `place()`). BCT A 66/131 poin lewat kalimat modul sendiri + 42 lewat contoh kata intinya; BCT B 13/94 + 46. Sisanya urutan buku. `syllabus.dart` memakainya, tetap tiap poin satu modul.
  - Label bab/modul di gulungan sampai 4 baris (judul BCT tidak terpotong, juga dengan teks 160 %); lembar 3 Pilar BCT menampilkan jumlah pola.
- Perbaikan temuan (commit sesudah `7b9f1a5`):
  - **Judul bab disamakan dengan dialognya**: HSK 1 `h1-15` → "Hobi & Rencana Akhir Pekan" (兴趣·周末), HSK 2 `h2-09` → "Potong Rambut di Salon", `h2-12` → "Tukar Uang di Bank" (银行·换钱), `h2-15` → "Ajak Nonton Film" (电影·邀约), `h2-17` → "Barang Hilang di Kafe" (失物·咖啡; 咖啡 masuk tempat kedai teh). Empat bahasa, karakter benih (seed), `TOPICS` dan catatan `h2-17` (kata kerja + 在 + tempat) ikut diganti. Kata belajar/sekolah HSK 1 pindah ke bab perkenalan (dialognya bicara belajar 汉语 di sekolah).
  - **Kata inti HSK 2**: `HAND` dipilih ulang sesuai adegan (bank: 万 花 从 外国 离 近; salon: 一会儿 别动/动 比 过去; kafe: 别 可能 自己 回来 下面 外面; film: 有意思 笑 门口); kata umum lama (告诉 → Tanya Arah, 经常 → Gym, sisanya kata pelengkap). Benih yang menarik kata aneh dibuang (考试 di bab baju, 看病 di hobi, 高中 di film).
  - **Dialog BCT A lebih kaya**: jawaban contoh 5 modul pendek ditulis ulang dengan kata modulnya (预约 讨论 有空 会议 通知; 现货 仓库 空运 海运 公斤 交货; 会计 现金 总共; 着急 简单 重要 高兴; 我明白了 当然 一定 应该 辛苦了 请多关照), `re` ikut menerima kata itu. Kata dialog per modul BCT A sekarang ≥8 (dulu terendah 4).
- **Digabung ke `main`** (izin Josh, 10 Des 2026): merge commit `01d4b51`, lalu `CHANGELOG.md` `## v2.1` ditambah bagian silabus (Peta Silabus, bab dari percakapannya sendiri, modul BCT, kartu bab di Beranda, uji loncat). Push ini membuat alpha berikutnya (≥73).
- Belum: keputusan Josh soal chip kata hari ini di Beranda (diganti kartu kurikulum; tangkapan layar sebelum/sesudah sudah dikirim), uji di HP. Opsional: percakapan kedua per bab untuk HSK 3–6 (cakupan kata inti 46/30/21/18 %).

## AUTO-CHECKPOINT · 10 Desember 2026 · Progres Peta Silabus ikut cadangan (Claude)
- Temuan Josh (dari kode, belum diuji di HP): tanda silabus di `app.note['sy']` (`s0` pelajaran Tahap 0, `s0s` lewati, `g` tanda pola, `m` misi, `st` bonus tulis, `ch` catatan budaya, `to` uji loncat, `rj` Loncat Ranah terakhir) tidak ikut file `.huhulingo` maupun sinkron Drive, jadi di HP baru misi dan uji loncat bisa ditagih lagi.
- Perbaikan (`app/backup.dart`): payload selalu memuat `sy` (kosong pun ditulis, supaya Timpa Penuh dan Undo tepat); `cleanSyllabusMarks()` hanya menerima kunci yang dikenal dan id pendek; Gabung = semua daftar disatukan, `s0s` salah satu, `rj` yang terbaru (`mergeSyllabusMarks()`); Timpa = isi backup; backup lama tanpa `sy` tidak mengubah tanda di HP ini. Format tetap HUHU2, kunci progres tidak berubah.
- Tes: `backup_test` "the Syllabus Map's marks travel with the backup" (timpa, gabung, undo, backup lama, pembersihan). Kebijakan privasi (ID + EN, berlaku 10 Des 2026) menyebut progres Peta Silabus di data perangkat dan isi cadangan; CHANGELOG `## v2.1` dan `CLAUDE.md` (Backup) ikut.
- Commit `e9ad8b3` di `main`: 859 tes lulus (lokal dan CI). **Tanpa alpha** (Josh): APK di CI gagal karena Maven membalas 429 (bukan kode), ulangannya dibatalkan atas permintaan Josh, jadi belum ada alpha-75; perbaikan ini ikut alpha atau rilis berikutnya. Alpha terakhir: alpha-74 (`e9ad13f`, merge PR #14).

## AUTO-CHECKPOINT · 10 Desember 2026 · Sinkron Drive lebih aman (Claude)
- Temuan audit Josh di `bce9bf6`, dicek ulang di kode dan benar: (1) cadangan Drive yang tak terbaca atau gagal dipulihkan tetap ditimpa unggahan HP ini; (2) sinkron pertama memakai Timpa untuk `isNewbie()` (hanya kata/ranah/tes), jadi pelajar yang baru belajar tata bahasa, BCT, HSKK atau Tahap 0 kehilangan progres lokal, tanpa Undo; (3) pemicu `noteDriveDirty` hanya menghitung jumlah kata/log/kunci, jadi mengulang poin tata bahasa/BCT, HSKK, hadiah, dan tanda silabus tidak menandai perlu sinkron, dan progres selama unggahan kehilangan tanda menunggu.
- Perbaikan: `drive_sync.dart` selalu Gabung (Undo bila `App.hasAnyProgress()`), tidak mengunggah bila cadangan Drive tak terbaca (`cloud_unreadable`, teks 4 bahasa di `speaking_i18n.dart`) atau `applyRestore` gagal; `App.driveSig()` = `store.progressVer` + tanda `sy`; snapshot dicatat sebelum unggah (`_gen`, `driveSynced`), progres selama unggahan tetap menunggu dan dijadwalkan ulang.
- Tes: `backup_test` "Drive sync merges a grammar-only learner, never uploads over a backup it cannot read, and notes every practice". Kegagalan `applyRestore` (gerbang tak bisa dibuka) hanya dicek lewat kode, tidak ada tesnya.
- Push `[skip ci]`, tanpa alpha (alpha terakhir tetap alpha-74). Belum diuji di HP.


## AUTO-CHECKPOINT · 10 Desember 2026 · Nama aplikasi lain keluar dari repo (Claude)
- Josh memutuskan nama Huhulingo tetap (tidak diganti). Jaga-jaga murah: nama aplikasi bahasa lain dihapus dari komentar kode dan catatan, karena repo ini publik ("…-style" bisa dibaca sebagai niat meniru).
- Diubah (hanya komentar/catatan, perilaku aplikasi sama): `XueciStreakWidget.kt`, `AndroidManifest.xml`, `app.dart`, `stats_analytics.dart`, `speaking_i18n.dart`, `reward_data.dart`, `art/badges.html`, dan tiga baris lama di file ini.
- Aturan tetap baru di `CLAUDE.md` › Rules, "Our own look, never another app's": jangan sebut aplikasi bahasa lain di kode, catatan, pesan commit, listing, kata kunci atau iklan; jangan tambah ciri khasnya (burung hantu, XP, hati/nyawa, liga, hijau terang sebagai warna merek). Tema giok tetap boleh.
- Pesan commit lama masih menyebutnya di riwayat Git; riwayat tidak ditulis ulang. Push `[skip ci]`, tanpa alpha.

## AUTO-CHECKPOINT · 10 Desember 2026 · Percakapan kedua per bab HSK 3–6 (Claude)
- Keputusan Josh: chip kata hari ini di Beranda **tetap dihapus** ("clean look"); kartu Hari Ini = kartu bab. Model bicara BCT ditunda (ukuran di main untuk catatan: blind_final F1 84,6 %, salah terima 13,4 %, 27/201).
- Tiap bab HSK 3–6 kini punya dua percakapan (76 bab): 4 bab HSK 3 memakai dialog bank yang belum punya bab (h3-12→bab h3-06, h3-15→h3-07, h3-19→h3-10, h3-11→h3-20), 72 ditulis baru: h3-21…h3-32, h4-21…40, h5-21…40, h6-21…40 di `content/speak/talk2_h3.py`…`talk2_h6.py` (4 giliran + penutup, 4 bahasa, 2 isian slot, tanpa pinyin dari HSK 4). `content/speak/talk2.py` membangun dan memeriksa (font, kata rahasia, jawaban contoh cocok `re`, omong kosong tidak cocok, kata kunci ada di jawaban, baris terakhir unik) lalu menulis `daily_talk.json` (sekarang 208 skenario) dan `mobile/lib/app/syllabus_talk2.g.dart`.
- Kata di atas level: HSK 5 dan 6 nol; HSK 3/4 masih ada beberapa kata satu level di atas (jauh lebih sedikit daripada dialog pertama bank: HSK 3 75 vs 453 kemunculan). 前台 diganti 服务台.
- Mesin: misi bab = kedua dialog dimainkan (`t2:<bab>` di daftar `m`); bab yang sudah tersegel dengan aturan lama tetap tersegel (langkah sekali `note['sy2']`, peta beku `syllabus_core_v1.g.dart` → daftar `dn`, ikut cadangan). Kartu bab: pil "Misi n/2", lembar 3 Pilar menulis (n/2), tombol misi membuka dialog yang belum dimainkan. `make_syllabus_core.py` membaca kedua dialog.
- Cakupan kata inti: HSK 3 46→60 %, 4 30→37 %, 5 21→28 %, 6 18→22 %.
- Tes: `syllabus_test` (bab punya dialog kedua, misi 1/2→2/2, tabrakan id h3-12, segel lama tetap), `speaking_suite_test` (jumlah per level 20 + dialog kedua, tiap jawaban contoh ≥7, omong kosong <5). Semua push `[skip ci]`, **tanpa alpha** (Josh: "jangan build alpha dahulu"). Belum diuji di HP.

## AUTO-CHECKPOINT · 11 Desember 2026 · Audit percakapan kedua (Claude)
- Josh: "audit dan kerjakan sekarang". Diaudit: 72 dialog baru (slot di 4 bahasa, kata ganti, nada Thai, pinyin HSK 3, kata di atas level) dan mesin misi/segel.
- **Celah mesin diperbaiki**: memulihkan cadangan dari versi sebelum dialog kedua (atau salinan Drive dari HP yang belum diperbarui) ke HP yang sudah dikonversi membuat misi kembali 1/2 dan bab yang dulu tersegel bisa terbuka lagi; sebaliknya HP baru yang memulihkan cadangan versi baru sebelum Beranda sempat jalan memberi dialog kedua gratis untuk setiap dialog pertama. Sekarang cadangan menulis `syv: 2`; `applyRestore` mengonversi tanda HP ini dulu (`SyllabusEngine.beforeRestore`), dan cadangan tanpa `syv` hanya dikonversi untuk misinya sendiri (`adoptOldMarks`: tanda `t2:` + segel lama ke `dn`). Tes baru di `syllabus_test`.
- **Isi**: suara pelajar di Thai disamakan dengan bank (ผม/ครับ; เรา di antara teman) di 14 dialog yang memakai ฉัน/ค่ะ; Vietnam h3-23 dan h5-31, Indonesia h6-36 dan h6-38 satu kata ganti per pembicara; pinyin HSK 3: 小林 → Xiǎo Lín, 一楼 → yī lóu, 能不能动 → 可以动吗, 再见一次 → 再约一次 (bukan "selamat tinggal"), tanpa spasi sebelum koma sesudah slot; HSK 4 tanpa kata dua level di atas lagi (发票, 人事, 付款/取款机, 这款/棉, 山顶, 香喷喷, 下单, 导师, 当天, 要紧, 网店/上网 diganti). Kata HSK 3/4 satu level di atas tetap (jauh di bawah dialog pertama bank).
- Push `[skip ci]`, tanpa alpha. Belum diuji di HP.

## AUTO-CHECKPOINT · 11 Desember 2026 · Rilis v2.0.5 (Claude)
- Josh: "build AAB", lalu "ganti versinya ke 2.0.5 aja jangan 2.1". Bagian CHANGELOG `## v2.1` menjadi `## v2.0.5`; `store/listing.md` dan `CLAUDE.md` ikut (rilis berikutnya sesudah v2.0 = 2.0.5).
- Kunci transport AAB baru (`.github/aab-public.pem`); kunci privatnya hanya di scratchpad sesi ini. Commit `[release final 2.0.5]` menjalankan `build-apk.yml` (APK + AAB bertanda tangan upload key, AAB terenkripsi ke `aab-out`, rilis GitHub v2.0.5 berisi APK saja) dan `flutter.yml` (alpha berikutnya).
- Isi rilis ini belum diuji di HP sejak alpha-74 (tanda silabus di cadangan, pengaman sinkron Drive, dua percakapan per bab, audit).
- Hasil: run `Build APK` 48622585535 sukses; rilis GitHub **v2.0.5** (APK, latest); AAB **versionCode 2068**, ditandatangani upload key (CN=Armstrang, SHA-256 0F:1E:F3:75…EB:3C), SHA-256 file cocok dengan `aab-out`, dikirim ke Josh di chat sebagai `Huhulingo-v2.0.5.aab` (155,6 MB, arm64-v8a + armeabi-v7a). Workflow alpha dilewati untuk commit rilis (tidak ada alpha baru).

## AUTO-CHECKPOINT · 11 Desember 2026 · Nama baru Huhu Chinese, v2.0.5 dibangun ulang (Claude)

- Josh: Huhulingo diganti nama menjadi **Huhu Chinese** (nama final). Paket `com.armstrang.xueci` tetap, repo tetap. Ekstensi cadangan `.huhulingo` dan nama file Drive tetap supaya cadangan lama tetap terbuka. Splash: baris kecil di bawah nama sekarang MANDARIN (bukan XUECI). Commit `e94c828`.
- Rilis v2.0.5 dibangun ulang di tempat (run `Build APK` 48627951389, `replace`): tag v2.0.5 pindah ke `e94c828`, APK diganti, AAB **versionCode 2069** (yang lama 2068 belum diunggah ke Play), ditandatangani upload key (CN=Armstrang, SHA-256 0F:1E:F3:75…EB:3C), SHA-256 file cocok dengan `aab-out`. Kunci transport AAB baru (publik di `.github/aab-public.pem`).
- Belum: feature graphic Play (`store/feature-*.png`) masih bertuliskan Huhulingo (perlu Playwright + screenshot perangkat); judul di Play Console diganti Josh sendiri.

# Re-Food

Re-Food adalah aplikasi Flutter lokal untuk berbagi makanan berlebih. Akun, makanan, pesanan, donasi, alamat, dan pengaturan disimpan di SQLite pada perangkat. Aplikasi belum memiliki backend atau sinkronisasi antarperangkat.

## Fitur saat ini

- Splash screen dan onboarding untuk pengguna tanpa sesi tersimpan.
- Registrasi dan login email/kata sandi lokal; email dinormalisasi ke huruf kecil. Kata sandi disimpan sebagai salt dan hash PBKDF2-HMAC-SHA256, bukan teks biasa.
- Pemisahan halaman pengguna dan admin berdasarkan role akun.
- Home dengan alamat utama, pintasan kategori, pencarian menuju Explore, dan panduan penggunaan.
- Explore dengan pencarian nama makanan, penyedia, atau lokasi, serta filter Siap saji, Sayur, Buah, dan Roti.
- Detail makanan dengan harga, stok, lokasi pengambilan, tanggal kedaluwarsa jika ada, pilihan jumlah, dan konfirmasi pesanan.
- Donasi dengan foto dari galeri, kategori, jumlah porsi, tanggal kedaluwarsa, lokasi, dan catatan opsional. Alamat tersimpan dapat disalin ke lokasi donasi.
- Activity dan profil dengan riwayat pesanan/donasi, filter status, detail, serta tindakan sesuai status.
- Ubah nama, email, dan telepon; kelola alamat pribadi dan satu alamat utama per akun.
- Pengaturan per akun: Ingat login dan ukuran teks 100%, 115%, 130%, atau 150%.
- Bantuan berupa FAQ lokal yang dapat dibuka/tutup; bukan kanal pengiriman laporan.
- Tema Material 3 hijau sage dan krem, digunakan halaman utama, autentikasi, profil, dan admin. Belum ada pemilih tema atau mode gelap.

Login Google dan pemulihan kata sandi sudah dihapus dari antarmuka; keduanya bukan fitur aktif.

## Akun admin dan alur lokal

Database menyiapkan akun demo berikut saat dibuka:

| Email | Kata sandi |
| --- | --- |
| `admin45@gmail.com` | `admin456` |

Akun ini ditujukan untuk prototipe lokal, bukan autentikasi produksi. Admin dapat melihat ringkasan, daftar pengguna biasa, semua makanan, semua pesanan, dan semua donasi pada database perangkat tersebut. Admin dapat menambah/mengubah/menghapus makanan, memproses donasi, serta menyelesaikan atau membatalkan pesanan.

Untuk mencoba persetujuan donasi, gunakan **HP/emulator dan instalasi aplikasi yang sama**: buat donasi sebagai pengguna, keluar, masuk sebagai admin, lalu proses donasi. Admin pada HP lain tidak menerima data tersebut.

### Aturan data

- Database `refood.db` memakai schema versi 4 dan foreign key. Pembuatan database baru mengisi empat makanan contoh dan akun admin. Migrasi v3 ke v4 menambahkan alamat, pengaturan, sesi, dan snapshot pesanan; migrasi ini memiliki test.
- Pesanan baru berstatus `pending`; stok dikurangi dalam transaksi SQLite. Jumlah tidak boleh melebihi stok, makanan harus tersedia dan belum kedaluwarsa.
- Pengguna dapat membatalkan pesanan miliknya yang masih `pending`. Admin dapat menyelesaikan atau membatalkannya. Pembatalan mengembalikan stok sekali; penyelesaian tidak mengembalikan stok. Status terminal tidak dapat dipindahkan ke status lain.
- Pesanan menyimpan snapshot nama, gambar, penyedia, dan lokasi makanan, beserta jumlah dan total harga. Perubahan katalog sesudahnya tidak mengganti detail pesanan lama. Snapshot hasil migrasi mencerminkan katalog pada saat migrasi, bukan detail historis yang sebelumnya tidak disimpan.
- Donasi baru berstatus `pending` dan belum muncul pada katalog pengguna. Persetujuan membuat makanan tersedia; penolakan atau pembatalan membuatnya tidak tersedia. Hanya donasi `pending` milik pengguna yang dapat diubah atau dibatalkan melalui riwayat. Foto lama tetap dipakai saat mengubah donasi.
- Katalog menyaring status, stok positif, dan kedaluwarsa. Tanggal kedaluwarsa dianggap berlaku sampai akhir hari menurut waktu lokal perangkat; makanan tanpa tanggal diperbolehkan oleh katalog, tetapi donasi wajib memiliki tanggal valid.
- Penghapusan makanan tanpa referensi menghapus baris. Makanan yang sudah memiliki pesanan/donasi diarsipkan agar referensi dan riwayat tetap ada. Riwayat donasi memakai data makanan terkait, bukan snapshot terpisah.
- Riwayat pengguna, alamat, dan pengaturan dipisahkan berdasarkan ID akun. Katalog makanan dibagi bersama semua akun lokal; admin melihat data lintas akun pada instalasi yang sama. Ini bukan otorisasi server.
- Ingat login aktif secara default. Aplikasi menyimpan satu ID akun untuk pemulihan sesi saat proses dimulai kembali. Menonaktifkannya menghapus sesi tersimpan, tetapi tidak langsung mengeluarkan pengguna dari proses yang sedang berjalan. Logout menghapus sesi, bukan data akun.
- Ukuran teks disimpan per akun, berlaku langsung, dan dimuat kembali saat login/pemulihan sesi. Skala ini mengganti skala teks dari sistem di dalam aplikasi; bukan pengali tambahan terhadap pengaturan sistem.
- Foto pilihan galeri disimpan sebagai teks `base64:` dalam SQLite, bukan diunggah ke server. Tidak diperlukan file galeri asal untuk menampilkan salinan yang tersimpan.
- Alamat adalah catatan pribadi dan label Home. Alamat tidak memfilter katalog berdasarkan jarak dan tidak menjadi alamat pengiriman. Pesanan diambil di lokasi penyedia yang tercatat saat pemesanan.

## Persyaratan dan setup

- Flutter stable dengan dukungan dependency yang terkunci di `pubspec.lock`: Flutter `>=3.47.0` dan Dart `>=3.13.0 <4.0.0`. Batas Dart pada `pubspec.yaml` lebih longgar daripada lockfile saat ini.
- Versi yang dipakai untuk menjalankan suite host pada review ini: Flutter `3.50.1`, Dart `3.14.0`.
- Android SDK, JDK 17 yang kompatibel dengan toolchain Android, dan emulator/perangkat Android.
- `adb` untuk pemeriksaan persistensi proses/reboot.
- Dependency utama: `sqflite`, `crypto`, `path`, `image_picker`, dan `sqflite_common_ffi_web`. Test host memakai `sqflite_common_ffi`.

Jalankan dari direktori `re_food_app/`:

```bash
flutter pub get
flutter doctor -v
flutter devices
flutter run -d <android-device-id>
```

Ganti `<android-device-id>` dengan ID dari `flutter devices`, misalnya `emulator-5554`. `android/local.properties` adalah konfigurasi SDK mesin lokal; jangan menyalin path Windows milik mesin lain. Jika memakai WSL dengan Flutter/Android SDK Windows, jalankan tool Windows dari shell Windows atau melalui `cmd.exe` dengan path SDK yang sesuai.

**Target yang diuji: Android.** Checkout menyediakan proyek Android. Direktori `web/` hanya berisi worker SQLite dan WASM, tanpa `index.html`; konfigurasi database web di `main.dart` bukan bukti web siap dijalankan. Proyek runner Windows/Linux/macOS/iOS belum tersedia. Test host berbasis FFI tidak berarti aplikasi desktop sudah didukung.

## Pengujian

### Suite host: 44 test

```bash
flutter test
flutter analyze
```

Atau jalankan kelompok tertentu:

```bash
flutter test test/database_test.dart
flutter test test/features_test.dart
flutter test test/widget_test.dart
flutter test test/admin_regression_test.dart
```

| Kelompok | Jumlah | Cakupan utama |
| --- | ---: | --- |
| `test/database_test.dart` | 19 | SQLite FFI dalam direktori sementara: schema/migrasi v3, profil, isolasi akun/path, alamat utama, sesi/pengaturan, snapshot, stok, pembatalan, donasi, kedaluwarsa, pesanan bersamaan, dan konsistensi moderasi admin |
| `test/features_test.dart` | 19 | Widget/interaksi: kategori pada dua ukuran layar, pencarian, profil, alamat, pengaturan, pesanan/donasi, konfirmasi, bantuan, auth, logout, Activity, dan foto dengan picker palsu |
| `test/widget_test.dart` | 1 | Smoke test aplikasi dan perpindahan splash/onboarding |
| `test/admin_regression_test.dart` | 5 | Tambah/edit/hapus makanan, ACC/tolak donasi, kategori lama, nilai nullable, dan refresh tab |

Suite fitur dan regresi admin: **44/44 lulus**. Test FFI dan widget tidak menggantikan pemeriksaan plugin Android asli atau QA manual seluruh layar/perangkat.

### Integration test Android dengan SQLite native

Gunakan emulator/perangkat uji yang datanya boleh berubah. Flutter test tooling dapat menghapus dan memasang ulang package; jangan memakai instalasi dengan data penting.

```bash
flutter test integration_test/local_flows_test.dart -d <android-device-id>
```

Mode default membuat akun/data uji, memeriksa auth, profil, alamat, pengaturan, donasi, stok, snapshot, pembatalan/penyelesaian pesanan, penutupan/pembukaan ulang DB, serta beberapa rute UI. Test memakai `sqflite` Android asli, bukan override FFI. Akun, makanan, dan riwayat uji tetap berada pada DB hasil test; teardown memulihkan baris sesi yang ada saat test dimulai.

Hasil eksekusi Android yang dilaporkan untuk pekerjaan ini: mode create **lulus**. Ini bukan klaim seluruh alur telah diuji manual.

**Jangan gunakan cabang `PERSISTENCE_CHECK` pada file ini sebagai prosedur verifikasi restart yang direkomendasikan.** Percobaan menjalankan test lagi dengan flag tersebut gagal karena `flutter test` menghapus package dan marker DB sebelum pemasangan ulang. Kegagalan itu tidak membuktikan kehilangan data saat restart aplikasi biasa. Menutup/membuka koneksi DB di satu test juga berbeda dari mematikan proses atau reboot emulator.

### Probe persistensi lintas proses dan reboot

`integration_test/persistence_probe.dart` adalah entrypoint aplikasi diagnostik, bukan test widget untuk `flutter test`. Pada peluncuran pertama, probe membuat akun, alamat, pengaturan, foto, donasi yang disetujui, pesanan, dan marker. Peluncuran selanjutnya memeriksa data tersimpan dan mencetak `PERSISTENCE_RESTART_PASS` atau `PERSISTENCE_RESTART_FAIL`.

1. Build probe, lalu pasang dengan penggantian yang mempertahankan data. Gunakan APK dengan application ID dan signing key yang sama dengan instalasi uji; jika key berbeda, gunakan emulator uji terpisah.

   ```bash
   flutter build apk --debug --target integration_test/persistence_probe.dart
   adb -s <android-device-id> install -r build/app/outputs/flutter-apk/app-debug.apk
   adb -s <android-device-id> logcat -c
   adb -s <android-device-id> shell am start -n com.example.re_food_app/.MainActivity
   adb -s <android-device-id> logcat -d -s flutter
   ```

   Tunggu sampai log menampilkan `PERSISTENCE_CREATED` pada DB yang belum memiliki marker probe.

2. Matikan proses, kemudian buka APK yang sudah terpasang tanpa menjalankan Flutter test atau uninstall.

   ```bash
   adb -s <android-device-id> shell am force-stop com.example.re_food_app
   adb -s <android-device-id> logcat -c
   adb -s <android-device-id> shell am start -n com.example.re_food_app/.MainActivity
   adb -s <android-device-id> logcat -d -s flutter
   ```

   Tunggu log `PERSISTENCE_RESTART_PASS`. Jika log belum muncul, baca log lagi setelah inisialisasi selesai.

3. Reboot emulator/perangkat uji dan buka APK yang sama setelah boot selesai.

   ```bash
   adb -s <android-device-id> reboot
   adb -s <android-device-id> wait-for-device
   adb -s <android-device-id> shell getprop sys.boot_completed
   ```

   Ulangi pemeriksaan `sys.boot_completed` sampai menghasilkan `1`, buka kunci perangkat bila perlu, lalu jalankan:

   ```bash
   adb -s <android-device-id> logcat -c
   adb -s <android-device-id> shell am start -n com.example.re_food_app/.MainActivity
   adb -s <android-device-id> logcat -d -s flutter
   ```

   Tunggu log `PERSISTENCE_RESTART_PASS` kembali.

Hasil yang dilaporkan untuk APK probe terpasang melalui `adb install -r`: **`PERSISTENCE_RESTART_PASS` setelah force-stop dan setelah reboot emulator**. Pemeriksaan ini mencakup akun, alamat, pesanan, status donasi, foto tersimpan, dan ukuran teks; bukan QA penuh, pengujian pemulihan sesi otomatis, atau jaminan backup. Probe menambah data uji permanen dan tidak membersihkannya otomatis.

## Build APK aplikasi

Target aplikasi normal adalah **`lib/main.dart`**, bukan probe. Build final perlu memakai target ini agar APK tidak berisi entrypoint diagnostik.

```bash
flutter build apk --debug --target lib/main.dart
flutter build apk --release --target lib/main.dart
```

Output utama: `build/app/outputs/flutter-apk/app-debug.apk` dan `app-release.apk`.

Untuk APK release terpisah berdasarkan arsitektur:

```bash
flutter build apk --release --target lib/main.dart --split-per-abi --target-platform android-arm,android-arm64,android-x64
```

Output pada direktori yang sama: `app-armeabi-v7a-release.apk`, `app-arm64-v8a-release.apk`, dan `app-x86_64-release.apk`. Pilih ABI yang sesuai dengan HP/emulator.

Konfigurasi `android/app/build.gradle.kts` masih memakai **debug signing key untuk build release**. APK tersebut untuk pengujian lokal, bukan rilis produksi/Play Store. Belum ada signing produksi yang dikonfigurasi. Build debug final telah berhasil untuk `android-x64,android-arm64`, dipasang dan dibuka pada emulator API 37. Output pengujian: `build/app/outputs/flutter-apk/app-debug.apk`.

## Batasan dan temuan review

- Tidak ada backend, verifikasi email/telepon, sinkronisasi, backup/restore dalam aplikasi, pembayaran/refund, kurir, GPS/peta, notifikasi server, atau layanan dukungan langsung. Harga dan jarak adalah data lokal; status lokal bukan konfirmasi dari penyedia di luar aplikasi.
- Data bertahan pada restart proses/reboot selama data aplikasi dipertahankan. Uninstall, clear data, atau penghapusan storage dapat menghilangkannya. `adb install -r` hanya mempertahankan data jika penggantian package berhasil dengan identitas/signing yang kompatibel.
- DB tidak dienkripsi oleh aplikasi; hash kata sandi tidak mengenkripsi profil, alamat, foto, riwayat, atau ID sesi. Akun admin bawaan dan role lokal bukan batas keamanan produksi.
- Daftar dimuat tanpa pagination; gambar base64 ikut disimpan dalam DB dan snapshot pesanan. Belum ada pengujian volume besar atau jaminan performa untuk banyak akun/foto/riwayat.
- Emulator dengan foto base64 besar dapat mengalami `Row too big to fit into CursorWindow`. Masalah ini teramati pada emulator; pengujian pemilik di HP berfungsi. Migrasi penyimpanan foto khusus masalah ini tidak termasuk perubahan ini.
- Temuan review diperbaiki: deskripsi donasi tetap opsional saat edit; editor makanan menolak publikasi donasi belum disetujui; gambar katalog mendukung asset, `base64:`, base64 mentah, dan data URI.
- Hasil Android di atas adalah hasil eksekusi yang dilaporkan, bukan pengulangan Android pada review dokumentasi ini. Belum ada klaim QA manual penuh, kompatibilitas semua perangkat, atau kesiapan produksi.

## Struktur utama

```text
lib/
├── main.dart                         # startup, navigasi, katalog, detail, donasi
├── database/database_helper.dart     # schema v4 dan operasi SQLite
├── screens/
│   ├── auth/                         # login, registrasi, widget auth
│   ├── admin/admin_shell.dart        # dashboard dan pengelolaan lokal
│   └── profile/                      # profil, riwayat, alamat, pengaturan, FAQ
├── theme/app_theme.dart              # warna, tema, preferensi runtime
└── widgets/local_food_image.dart     # gambar asset/base64 katalog
test/                                # 44 test host
integration_test/
├── local_flows_test.dart             # integration test Android native
└── persistence_probe.dart            # APK diagnostik lintas proses/reboot
assets/images/                       # logo dan ilustrasi lokal
android/                             # runner Android
```

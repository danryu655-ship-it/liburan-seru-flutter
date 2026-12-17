# Liburan Seru — APK Android

APK ini isinya **sama dengan versi web**
(https://danryu655-ship-it.github.io/itinerary-jastip-wisata/, repo
`danryu655-ship-it/itinerary-jastip-wisata`): Perjalananku (itinerary harian,
hotel, perlengkapan, dokumen PDF, Mode Photowalk, cetak/PDF, ekspor-impor
trip), Jastip + kurs, Jelajah & Tempatku, mode gelap, ID/EN.

Cara kerjanya: aset web disalin ke `assets/web/` dan disajikan dari server
lokal di dalam aplikasi (`http://localhost:18080`), jadi aplikasi jalan
offline dan data (localStorage + IndexedDB dokumen) tersimpan di HP.
Fitur yang butuh internet: perbarui kurs, peta photowalk (tile OSM),
hitung jarak dari peta, foto katalog destinasi, tautan Google Maps.

Data APK dan data web **terpisah** — samakan lewat Ekspor Trip (JSON) di
satu sisi lalu Impor Trip di sisi lain.

## Menyamakan dengan versi web terbaru

```bash
bash tool/sync_web.sh   # salin aset web terbaru + patch khusus APK
# naikkan version di pubspec.yaml, lalu build:
source ~/.bashrc
export GRADLE_USER_HOME=~/workspace/gradle-home
export JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true
export PATH=~/workspace/jdk17/bin:$PATH
flutter analyze && flutter test
flutter build apk --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk`
Verifikasi izin: `aapt dump permissions <apk>` harus menampilkan
`android.permission.INTERNET`.

## Catatan penting

- **Port 18080 jangan diganti** — data pengguna terikat origin
  `http://localhost:18080`; ganti port = data terlihat hilang.
- Release signing memakai keystore tetap di
  `~/workspace/keystore/liburan-seru-release.keystore` lewat
  `android/key.properties` (gitignored, jangan commit). Tanpa file itu
  build jatuh ke debug key — jangan rilis APK debug-signing.
- Versi 1.0.0+5 ke bawah adalah aplikasi Flutter lama (Pesanan/Travel/
  Itinerary sederhana, debug signing). Mulai 1.1.0+6 isinya versi web
  dengan keystore release — pengguna lama harus uninstall dulu sebelum
  install karena tanda tangannya beda.
- `lib/data/destinations.dart` adalah katalog aplikasi lama, sudah tidak
  dipakai (katalog sekarang di dalam aset web). Dibiarkan untuk riwayat.

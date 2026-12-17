#!/usr/bin/env bash
# Samakan aset web di APK dengan versi web (GitHub Pages).
# Sumber: ../itinerary-jastip-wisata-static (repo danryu655-ship-it/itinerary-jastip-wisata)
# Jalankan setiap kali versi web berubah, lalu naikkan versi di pubspec.yaml dan rebuild APK.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="../itinerary-jastip-wisata-static"
DST="assets/web"
mkdir -p "$DST/pdfjs"
cp "$SRC/index.html" "$DST/index.html"
cp "$SRC/photowalk-photos.js" "$DST/photowalk-photos.js"
cp "$SRC/logo-full.webp" "$DST/logo-full.webp"
cp "$SRC/logo-icon.webp" "$DST/logo-icon.webp"
cp "$SRC/manifest.json" "$DST/manifest.json"
cp "$SRC/pdfjs/pdf.min.js" "$DST/pdfjs/pdf.min.js"
cp "$SRC/pdfjs/pdf.worker.min.js" "$DST/pdfjs/pdf.worker.min.js"
# sw.js sengaja TIDAK disalin: di APK aset sudah lokal, service worker hanya
# berisiko menyajikan salinan lama setelah update aplikasi.
python3 - <<'PY'
import re
p = 'assets/web/index.html'
s = open(p, encoding='utf-8').read()
# 1) Matikan registrasi service worker di dalam APK.
s2 = re.sub(r"if\('serviceWorker' in navigator\)\{.*\}\n", "", s, count=1)
assert s2 != s, "baris service worker tidak ketemu — cek perubahan di versi web"
s = s2
# 2) Sesuaikan catatan kaki: ini aplikasi Android, data di HP (bukan browser).
s = s.replace(
    "Versi statis untuk GitHub Pages. Data tersimpan di browser kamu (localStorage).",
    "Versi aplikasi Android — sama dengan versi web. Data tersimpan di HP kamu.")
s = s.replace(
    "Static version for GitHub Pages. Data is stored in your browser (localStorage).",
    "Android app version — same as the web version. Your data is stored on your phone.")
open(p, 'w', encoding='utf-8').write(s)
print("patch OK:", len(s), "byte")
PY
echo "Aset web tersinkron ke $DST:"
du -sh "$DST"

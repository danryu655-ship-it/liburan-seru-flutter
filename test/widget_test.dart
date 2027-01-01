import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liburan_seru/main.dart';

void main() {
  testWidgets('Liburan Seru tampil', (WidgetTester tester) async {
    // WebView adalah platform view, tidak bisa dirender di widget test;
    // yang diuji di sini kerangka aplikasinya.
    await tester.pumpWidget(const LiburanSeruApp(enableWebView: false));
    expect(find.text('Liburan Seru'), findsOneWidget);
  });

  test('aset web versi terbaru ikut terbundel', () {
    // APK harus sama dengan versi web: index + foto photowalk + PDF.js.
    for (final path in [
      'assets/web/index.html',
      'assets/web/photowalk-photos.js',
      'assets/web/pdfjs/pdf.min.js',
      'assets/web/pdfjs/pdf.worker.min.js',
    ]) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path tidak ada');
      expect(file.lengthSync(), greaterThan(10000),
          reason: '$path mencurigakan kecil');
    }
    final html = File('assets/web/index.html').readAsStringSync();
    expect(html, contains('Mode Photowalk'));
    expect(html, contains('Perjalananku'));
    // Service worker web tidak boleh ikut: di APK aset sudah lokal.
    expect(html, isNot(contains('serviceWorker.register')));
    // Titik biru di bawah tab aktif navbar sudah dihapus (17 Des 2026).
    expect(html, isNot(contains('.dock-dot{')));
    // Kurs & Konverter paling bawah tab Jastip, di bawah Daftar Jastip.
    expect(html.indexOf('id="jastipList"'),
        lessThan(html.indexOf('id="rateList"')));
    // Tombol bahasa hanya di atas, tidak duplikat di navbar (20 Des 2026).
    expect(html, isNot(contains('langBtnNav')));
    expect(html, contains('id="langBtn"'));
    // Beranda gaya stay+alta (25 Des 2026): pass, chip, slider langit.
    expect(html, contains('id="homePass"'));
    expect(html, contains('pass-card'));
    expect(html, contains('id="homeChips"'));
    expect(html, contains('id="skyBox"'));
    // Travel Wrapped (25 Des 2026).
    expect(html, contains('id="homeWrappedWrap"'));
    expect(html, contains('wrappedOverlay'));
    // Photowalk persis reel Tokyo (27 Des 2026): label rute + ringkasan akhir.
    expect(html, contains('pw-route-label'));
    expect(html, contains('pwSummary'));
    // Detail sub-tab + sheet edit + catatan trip + geocode fallback (31 Des 2026).
    expect(html, contains('detail-tabs'));
    expect(html, contains('id="itemSheet"'));
    expect(html, contains('id="tripNotes"'));
    expect(html, contains('geocodeTry'));
    // Bahasa Chinese + Jepang (31 Des 2026).
    expect(html, contains('id="langMenu"'));
    expect(html, contains('data-lang-opt="zh"'));
    expect(html, contains('data-lang-opt="ja"'));
    // Rute hari ini + hitung semua jarak (31 Des 2026).
    expect(html, contains('openDayRoute'));
    expect(html, contains('calcDayDistances'));
    // Form jastip publik + sinkron pesanan (2 Jan 2027).
    expect(html, contains('landingGate'));
    expect(html, contains('syncJastipOrders'));
    // Tab switch Jastip/Kurs + kartu pesanan (2 Jan 2027).
    expect(html, contains('jkSwitch'));
    expect(html, contains('order-card'));
  });
}

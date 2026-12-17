import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

/// Liburan Seru APK — isinya SAMA dengan versi web
/// (https://danryu655-ship-it.github.io/itinerary-jastip-wisata/).
///
/// Aset web disalin ke `assets/web/` oleh `tool/sync_web.sh` dan disajikan
/// dari server lokal di dalam aplikasi, jadi aplikasi jalan offline dan
/// datanya (localStorage + IndexedDB dokumen) tersimpan di HP.
///
/// PENTING: port server lokal ini JANGAN diganti — data pengguna terikat
/// pada origin http://localhost:18080. Mengganti port = data terlihat hilang.
const int _kPort = 18080;
const String _kHomeUrl = 'http://localhost:$_kPort/index.html';

final InAppLocalhostServer _server = InAppLocalhostServer(
  port: _kPort,
  documentRoot: 'assets/web',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var serverReady = true;
  try {
    await _server.start();
  } catch (_) {
    serverReady = false;
  }
  runApp(LiburanSeruApp(serverReady: serverReady));
}

/// Jembatan JS yang dipasang sebelum halaman jalan:
/// - Unduhan blob (PDF itinerary, ekspor trip JSON, dokumen) diteruskan ke
///   Flutter untuk disimpan ke folder Download — WebView tidak bisa
///   mengunduh blob sendiri.
/// - window.print() diteruskan ke dialog cetak Android.
/// - Salin teks memakai clipboard Android.
const String _kBridgeScript = r'''
(function () {
  if (window.__liburanBridge) return;
  window.__liburanBridge = true;
  var blobs = {};
  var origCreate = URL.createObjectURL.bind(URL);
  URL.createObjectURL = function (obj) {
    var url = origCreate(obj);
    try { blobs[url] = obj; } catch (e) {}
    return url;
  };
  document.addEventListener('click', function (e) {
    var a = e.target && e.target.closest ? e.target.closest('a[download]') : null;
    if (!a) return;
    var href = a.getAttribute('href') || '';
    if (href.indexOf('blob:') !== 0) return;
    var blob = blobs[href];
    if (!blob) return;
    e.preventDefault();
    e.stopPropagation();
    var name = a.getAttribute('download') || 'unduhan';
    blob.arrayBuffer().then(function (buf) {
      var bytes = new Uint8Array(buf);
      var bin = '';
      var CHUNK = 0x8000;
      for (var i = 0; i < bytes.length; i += CHUNK) {
        bin += String.fromCharCode.apply(null, bytes.subarray(i, i + CHUNK));
      }
      window.flutter_inappwebview.callHandler(
        'saveFile', name, btoa(bin), blob.type || 'application/octet-stream');
    });
  }, true);
  window.print = function () {
    window.flutter_inappwebview.callHandler('printPage');
  };
  try {
    if (navigator.clipboard) {
      navigator.clipboard.writeText = function (text) {
        return window.flutter_inappwebview
          .callHandler('copyText', text)
          .then(function () { return undefined; });
      };
    }
  } catch (e) {}
})();
''';

class LiburanSeruApp extends StatelessWidget {
  const LiburanSeruApp({
    super.key,
    this.serverReady = true,
    this.enableWebView = true,
  });

  final bool serverReady;

  /// Dimatikan di widget test (platform view tidak tersedia di test).
  final bool enableWebView;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liburan Seru',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0E7C7B)),
        useMaterial3: true,
      ),
      home: enableWebView
          ? LiburanSeruHome(serverReady: serverReady)
          : const Scaffold(body: Center(child: Text('Liburan Seru'))),
    );
  }
}

class LiburanSeruHome extends StatefulWidget {
  const LiburanSeruHome({super.key, required this.serverReady});

  final bool serverReady;

  @override
  State<LiburanSeruHome> createState() => _LiburanSeruHomeState();
}

class _LiburanSeruHomeState extends State<LiburanSeruHome> {
  static const MethodChannel _filesChannel =
      MethodChannel('liburan_seru/files');

  InAppWebViewController? _controller;
  bool _loading = true;
  bool _loadFailed = false;
  late bool _serverReady = widget.serverReady;

  bool _isLocal(Uri uri) =>
      uri.host == 'localhost' || uri.host == '127.0.0.1';

  Future<void> _openExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _showMessage('Tidak bisa membuka tautan ini.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  Future<void> _saveFile(List<dynamic> args) async {
    final name = args.isNotEmpty ? '${args[0]}' : 'unduhan';
    final base64Data = args.length > 1 ? '${args[1]}' : '';
    final mime =
        args.length > 2 ? '${args[2]}' : 'application/octet-stream';
    try {
      final bytes = base64Decode(base64Data);
      final savedTo = await _filesChannel.invokeMethod<String>(
        'saveToDownloads',
        {'name': name, 'bytes': bytes, 'mime': mime},
      );
      _showMessage('Tersimpan di $savedTo');
    } catch (_) {
      _showMessage('Gagal menyimpan $name. Coba lagi ya.');
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    if (!_serverReady) {
      try {
        await _server.start();
        _serverReady = true;
      } catch (_) {
        if (mounted) setState(() => _loadFailed = true);
        return;
      }
    }
    await _controller?.loadUrl(
      urlRequest: URLRequest(url: WebUri(_kHomeUrl)),
    );
  }

  Future<void> _handleBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(_kHomeUrl)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  domStorageEnabled: true,
                  databaseEnabled: true,
                  supportZoom: true,
                  displayZoomControls: false,
                  useShouldOverrideUrlLoading: true,
                  javaScriptCanOpenWindowsAutomatically: true,
                  supportMultipleWindows: true,
                ),
                initialUserScripts: UnmodifiableListView<UserScript>([
                  UserScript(
                    source: _kBridgeScript,
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  ),
                ]),
                onWebViewCreated: (controller) {
                  _controller = controller;
                  controller.addJavaScriptHandler(
                    handlerName: 'saveFile',
                    callback: (args) async {
                      await _saveFile(args);
                      return true;
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'copyText',
                    callback: (args) async {
                      final text = args.isNotEmpty ? '${args[0]}' : '';
                      await Clipboard.setData(ClipboardData(text: text));
                      return true;
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'printPage',
                    callback: (args) async {
                      await _controller?.printCurrentPage();
                      return true;
                    },
                  );
                },
                shouldOverrideUrlLoading: (controller, navigationAction) async {
                  final uri = navigationAction.request.url;
                  if (uri == null) return NavigationActionPolicy.ALLOW;
                  if (_isLocal(uri) ||
                      uri.scheme == 'blob' ||
                      uri.scheme == 'data' ||
                      uri.scheme == 'about') {
                    return NavigationActionPolicy.ALLOW;
                  }
                  // Tautan keluar (Google Maps, situs resmi, dll.) dibuka
                  // di aplikasi/browser luar, bukan di dalam Liburan Seru.
                  await _openExternal(uri);
                  return NavigationActionPolicy.CANCEL;
                },
                onCreateWindow: (controller, createWindowAction) async {
                  final uri = createWindowAction.request.url;
                  if (uri != null) {
                    if (_isLocal(uri)) {
                      await controller.loadUrl(
                        urlRequest: URLRequest(url: uri),
                      );
                    } else {
                      await _openExternal(uri);
                    }
                  }
                  return false;
                },
                onDownloadStarting: (controller, request) async {
                  // Unduhan non-blob (tautan file langsung) lewat browser.
                  await _openExternal(request.url);
                  return null;
                },
                onProgressChanged: (controller, progress) {
                  if (progress >= 100 && mounted) {
                    setState(() => _loading = false);
                  }
                },
                onLoadStop: (controller, url) {
                  if (mounted) {
                    setState(() {
                      _loading = false;
                      _loadFailed = false;
                    });
                  }
                },
                onReceivedError: (controller, request, error) {
                  if (request.isForMainFrame == true && mounted) {
                    setState(() {
                      _loading = false;
                      _loadFailed = true;
                    });
                  }
                },
              ),
              if (_loading && !_loadFailed)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              if (_loadFailed)
                Positioned.fill(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset('assets/logo_icon.png', width: 96),
                            const SizedBox(height: 16),
                            const Text(
                              'Liburan Seru gagal dimuat.',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Datamu aman tersimpan di HP. '
                              'Coba muat ulang aplikasinya.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _retry,
                              child: const Text('Muat Ulang'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

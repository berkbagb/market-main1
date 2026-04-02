import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/features/pos/market_provider.dart';

class BarcodeRelayService extends StateNotifier<AsyncValue<String?>> {
  BarcodeRelayService() : super(const AsyncValue.data(null));

  ServerSocket? _server;
  StreamSubscription? _subscription;
  bool _isRunning = false;

  Future<void> startServer() async {
    if (_isRunning) {
      state = AsyncValue.data('Zaten çalışıyor');
      return;
    }

    try {
      state = const AsyncValue.loading();
      _server = await ServerSocket.bind(InternetAddress('0.0.0.0'), 8080);

      _isRunning = true;
      _subscription = _server!.listen((client) {
        client
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen((line) {
              state = AsyncValue.data(line.trim());
              client.destroy();
            });
      });
    } catch (e) {
      _isRunning = false;
      if (e.toString().contains('SocketException')) {
        state = AsyncValue.data('Port 8080 meşgul - Zaten çalışıyor?');
      } else {
        state = AsyncValue.error(e, StackTrace.current);
      }
    }
  }

  Future<void> stopServer() async {
    _isRunning = false;
    await _subscription?.cancel();
    await _server?.close();
    _server = null;
    _subscription = null;
    state = const AsyncValue.data(null);
  }

  @override
  void dispose() {
    stopServer();
    super.dispose();
  }
}

final barcodeRelayProvider =
    StateNotifierProvider<BarcodeRelayService, AsyncValue<String?>>((ref) {
      return BarcodeRelayService();
    });

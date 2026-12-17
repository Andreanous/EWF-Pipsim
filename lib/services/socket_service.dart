import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../core/config.dart';
import '../core/trial.dart';

class SocketService {
  late io.Socket socket;
  final Map<String, Function(dynamic)> _listeners = {};

  /// False selama masa uji habis: `socket` sengaja tidak pernah dibuat, jadi
  /// semua pemanggil harus berhenti lebih dulu (lihat [onPriceUpdate]).
  bool _ready = false;

  bool get isReady => _ready;

  void connect(String baseUrl) {
    // Masa uji habis: jangan buka koneksi harga sama sekali.
    if (TrialGate.expired) return;
    final url = baseUrl.replaceAll('/api', '');
    socket = io.io(url, io.OptionBuilder()
        .setTransports(['websocket'])
        // Auth ikut di handshake Socket.IO (aman untuk web — browser tidak
        // bisa kirim header custom saat WebSocket handshake).
        .setAuth({'appKey': AppConfig.appKey})
        .enableAutoConnect()
        .build());
    _ready = true;

    socket.onConnect((_) {
      debugPrint('Connected to socket: $url');
    });

    socket.onConnectError((err) => debugPrint('Socket Error: $err'));
  }

  void onPriceUpdate(String instrumentId, Function(dynamic) callback) {
    // Tanpa koneksi (mis. masa uji habis) tidak ada yang bisa didengarkan.
    if (!_ready) return;
    // `Socket.on()` MENAMBAH handler, bukan menggantikan. InstrumentsNotifier
    // memanggil ini ulang tiap refresh(); tanpa off() dulu, listener menumpuk
    // dan satu tick memicu N update state -> harga terasa tersendat, boros
    // rebuild, dan bocor memori. Lepas handler lama sebelum pasang yang baru.
    final event = 'price:$instrumentId';
    final previous = _listeners[instrumentId];
    if (previous != null) socket.off(event, previous);
    _listeners[instrumentId] = callback;
    socket.on(event, callback);
    // Server mengirim tick per room. Tanpa subscribe ini tidak ada harga
    // yang sampai ke aplikasi.
    socket.emit('subscribe', instrumentId);
  }

  void disconnect() {
    _listeners.clear();
    socket.disconnect();
    socket.dispose();
  }
}

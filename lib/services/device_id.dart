import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// ID perangkat yang stabil (Android: `Settings.Secure.ANDROID_ID`).
///
/// Dipakai untuk menahan masa uji di server: reinstall menghapus seluruh data
/// aplikasi (termasuk SharedPreferences), tetapi ANDROID_ID tetap sama selama
/// perangkat tidak di-reset total atau aplikasi tidak di-clone.
///
/// Nilainya `null` bila platform tidak menyediakannya (web/desktop/iOS) —
/// pemanggil harus punya cadangan, mis. `StorageService.clientId`.
class DeviceId {
  const DeviceId._();

  static const _channel = MethodChannel('ewf/device');
  static String? _cached;

  static Future<String?> get() async {
    if (_cached != null) return _cached;
    try {
      // Kanal platform bisa tidak menjawab sama sekali (mis. build tanpa
      // implementasi Android, atau lingkungan uji). Tanpa batas waktu, splash
      // akan menunggu selamanya — jadi menyerah cepat dan pakai cadangan.
      final id = await _channel
          .invokeMethod<String>('androidId')
          .timeout(const Duration(seconds: 2));
      final clean = (id ?? '').trim();
      if (clean.isNotEmpty) _cached = clean;
    } on TimeoutException {
      debugPrint('DeviceId: kanal tidak menjawab dalam 2 dtk');
    } on MissingPluginException {
      // Platform tanpa implementasi kanal (web/desktop).
    } on PlatformException catch (e) {
      debugPrint('DeviceId: kanal gagal (${e.code})');
    } catch (e) {
      debugPrint('DeviceId: $e');
    }
    return _cached;
  }
}

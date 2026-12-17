import 'dart:convert';

import 'package:analisis_market/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('satu baris jurnal rusak tidak menghapus baris lain', () async {
    final valid = {
      'id': 'oke',
      'instrument': 'xauusd',
      'direction': 'BUY',
      'entry': 3600,
      'exit': 3650,
      'lot': 1,
      'pointValue': 100,
      'createdAt': '2026-12-01T09:00:00.000Z',
      'closedAt': '2026-12-01T10:00:00.000Z',
    };
    final broken = {
      ...valid,
      'id': 'rusak',
      'pointValue': null, // dari schema lama -> fromJson throw
    };

    SharedPreferences.setMockInitialValues({
      'journal_v1': jsonEncode([valid, broken]),
    });
    final storage = await StorageService.init();

    final rows = storage.loadJournal();
    expect(rows.length, 1);
    expect(rows.first.id, 'oke');
  });

  test('jurnal kosong tetap list biasa, bukan const', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();
    final rows = storage.loadJournal();
    // loadJournal() memanggil sort(); list const akan melempar UnsupportedError.
    rows.sort((a, b) => a.id.compareTo(b.id));
    expect(rows, isEmpty);
  });
}

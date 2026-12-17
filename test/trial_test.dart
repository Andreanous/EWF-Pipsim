import 'package:flutter_test/flutter_test.dart';

import 'package:analisis_market/core/config.dart';
import 'package:analisis_market/core/trial.dart';

void main() {
  final start = DateTime(2026, 1, 1, 9);
  TrialStatus at(Duration elapsed) =>
      TrialStatus(startAt: start, checkedAt: start.add(elapsed));

  test('hari pertama: belum berakhir, sisa 30 hari', () {
    final t = at(Duration.zero);
    expect(t.isExpired, isFalse);
    expect(t.daysLeft, 30);
    expect(t.progress, 0);
  });

  test('hari ke-29 masih aktif, sisa 1 hari', () {
    final t = at(const Duration(days: 29));
    expect(t.isExpired, isFalse);
    expect(t.daysLeft, 1);
  });

  test('sisa kurang dari sehari dihitung 1 hari', () {
    final t = at(const Duration(days: 29, hours: 13));
    expect(t.isExpired, isFalse);
    expect(t.daysLeft, 1);
  });

  test('tepat 30 hari dianggap berakhir', () {
    final t = at(const Duration(days: 30));
    expect(t.isExpired, isTrue);
    expect(t.daysLeft, 0);
    expect(t.progress, 1);
  });

  test('lewat 30 hari tetap berakhir', () {
    expect(at(const Duration(days: 45)).isExpired, isTrue);
  });

  test('tanggal berakhir = mulai + 30 hari', () {
    expect(
      at(Duration.zero).expiresAt,
      start.add(const Duration(days: TrialPolicy.days)),
    );
  });

  test('tanggal server yang lebih longgar berlaku (perpanjangan)', () {
    final extended = TrialStatus(
      startAt: start,
      checkedAt: start.add(const Duration(days: 40)),
      serverExpiresAt: DateTime(2027, 6, 30),
    );
    expect(extended.isExpired, isFalse);
    expect(extended.expiresAt, DateTime(2027, 6, 30));
  });

  test('tanggal server yang lebih ketat tidak memotong masa uji lokal', () {
    final tighter = TrialStatus(
      startAt: start,
      checkedAt: start.add(const Duration(days: 5)),
      serverExpiresAt: start.add(const Duration(days: 2)),
    );
    expect(tighter.expiresAt, start.add(const Duration(days: 30)));
    expect(tighter.isExpired, isFalse);
  });

  test('build publik terkunci bila lokal atau server menyatakan habis', () {
    expect(
      resolveTrialLocked(
        internalBuild: false,
        localExpired: true,
        serverExpired: false,
      ),
      isTrue,
    );
    expect(
      resolveTrialLocked(
        internalBuild: false,
        localExpired: false,
        serverExpired: true,
      ),
      isTrue,
    );
    expect(
      resolveTrialLocked(
        internalBuild: false,
        localExpired: false,
        serverExpired: false,
      ),
      isFalse,
    );
  });

  test('build internal tidak pernah terkunci', () {
    expect(
      resolveTrialLocked(
        internalBuild: true,
        localExpired: true,
        serverExpired: true,
      ),
      isFalse,
    );
  });

  test('APK default (tanpa --dart-define) bukan build internal', () {
    expect(AppConfig.internalBuild, isFalse);
  });
}

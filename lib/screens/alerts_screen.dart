import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../models/user_data.dart';
import '../providers/providers.dart';

/// Alert harga: notifikasi in-app saat harga menyentuh level tertentu.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    final theme = Theme.of(context);
    final active = alerts.where((a) => !a.isTriggered).toList();
    final triggered = alerts.where((a) => a.isTriggered).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Alert Harga')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const _AlertForm(),
        ),
        icon: const Icon(Icons.add_alert),
        label: const Text('Alert Baru'),
      ),
      body: alerts.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Belum ada alert.\nBuat alert untuk diperingatkan saat harga '
                  'menyentuh level tertentu (cek otomatis tiap 30 detik saat aplikasi terbuka).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (active.isNotEmpty) ...[
                  Text('Aktif', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final a in active) _AlertTile(alert: a),
                  const SizedBox(height: 12),
                ],
                if (triggered.isNotEmpty) ...[
                  Text('Tercapai', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final a in triggered) _AlertTile(alert: a),
                ],
                const SizedBox(height: 80),
              ],
            ),
    );
  }
}

class _AlertTile extends ConsumerWidget {
  final PriceAlert alert;
  const _AlertTile({required this.alert});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final infos = ref.watch(instrumentsProvider).valueOrNull ?? [];
    String label = alert.instrument.toUpperCase();
    int decimals = 2;
    for (final i in infos) {
      if (i.id == alert.instrument) {
        label = i.label;
        decimals = i.quote?.decimals ?? 2;
      }
    }
    final up = alert.kondisi == 'above';
    final color = alert.isTriggered
        ? (up ? AppColors.up : AppColors.down)
        : theme.colorScheme.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          alert.isTriggered ? Icons.notifications_active : Icons.notifications_none,
          color: color,
        ),
        title: Text(
          '$label ${up ? 'naik ke' : 'turun ke'} ${Fmt.price(alert.value, decimals: decimals)}',
          style: TextStyle(fontWeight: FontWeight.w600, color: alert.isTriggered ? color : null),
        ),
        subtitle: Text(
          alert.isTriggered
              ? 'Tercapai ${Fmt.timeLocal(alert.triggeredAt, withDate: true)}'
              : 'Dibuat ${Fmt.timeLocal(alert.createdAt)}',
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () => ref.read(alertsProvider.notifier).remove(alert.id),
        ),
      ),
    );
  }
}

class _AlertForm extends ConsumerStatefulWidget {
  const _AlertForm();

  @override
  ConsumerState<_AlertForm> createState() => _AlertFormState();
}

class _AlertFormState extends ConsumerState<_AlertForm> {
  final _key = GlobalKey<FormState>();
  String _instrument = 'xauusd';
  String _kondisi = 'above';
  final _valueCtrl = TextEditingController();

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alert Harga Baru', style: theme.textTheme.titleLarge),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _instrument,
              decoration: const InputDecoration(labelText: 'Instrumen', border: OutlineInputBorder()),
              items: [
                for (final e in AppConfig.instrumentLabels.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _instrument = v ?? 'xauusd'),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'above', label: Text('Harga naik ke')),
                ButtonSegment(value: 'below', label: Text('Harga turun ke')),
              ],
              selected: {_kondisi},
              onSelectionChanged: (s) => setState(() => _kondisi = s.first),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _valueCtrl,
              decoration: const InputDecoration(
                labelText: 'Level harga',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              validator: (v) {
                if (v == null || v.isEmpty || double.tryParse(v.replaceAll(',', '')) == null) {
                  return 'Masukkan level harga';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Simpan Alert'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    final alert = PriceAlert(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      instrument: _instrument,
      kondisi: _kondisi,
      value: double.parse(_valueCtrl.text.replaceAll(',', '')),
      createdAt: DateTime.now(),
    );
    ref.read(alertsProvider.notifier).add(alert);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Alert dibuat')),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/trial.dart';
import '../providers/providers.dart';

/// Layar penutup setelah masa uji habis.
///
/// Tidak ada satu pun permintaan ke backend dari layar ini: aplikasi memang
/// dipakai sebagai alat prospek, jadi akses data pasar dihentikan sampai
/// lisensi diperpanjang. Data pengguna tetap utuh di perangkat.
class TrialExpiredScreen extends ConsumerStatefulWidget {
  const TrialExpiredScreen({super.key});

  @override
  ConsumerState<TrialExpiredScreen> createState() => _TrialExpiredScreenState();
}

class _TrialExpiredScreenState extends ConsumerState<TrialExpiredScreen> {
  late final TrialStatus _trial;
  late final String _clientId;

  @override
  void initState() {
    super.initState();
    final storage = ref.read(storageProvider);
    _trial = storage.loadTrial();
    _clientId = storage.clientId;
  }

  String get _waNumber =>
      AppConfig.trialContactWa.replaceAll(RegExp(r'[^0-9]'), '');

  Future<void> _openWhatsApp() async {
    if (_waNumber.isEmpty) return;
    final text = '${AppConfig.trialContactMessage}$_clientId';
    final uri = Uri.parse(
      'https://wa.me/$_waNumber?text=${Uri.encodeComponent(text)}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      _toast('Tidak bisa membuka WhatsApp. Hubungi ${AppConfig.trialContactName}.');
    }
  }

  Future<void> _copyId() async {
    await Clipboard.setData(ClipboardData(text: _clientId));
    if (mounted) _toast('ID perangkat disalin');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: BrandColors.greenDeep,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF8),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      color: BrandColors.orange.withValues(alpha: 0.13),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.hourglass_disabled_rounded,
                      size: 40,
                      color: BrandColors.orangeDark,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Masa uji berakhir',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.montserrat(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: BrandColors.greenDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Masa uji ${TrialPolicy.days} hari untuk perangkat ini '
                    'sudah selesai pada ${_trial.expiryLabel}. Akses data pasar '
                    'dan simulasi demo dihentikan sampai lisensi diperpanjang.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        _InfoRow(label: 'Mulai masa uji', value: _trial.startLabel),
                        const SizedBox(height: 10),
                        _InfoRow(
                          label: 'Berakhir',
                          value: _trial.expiryLabel,
                          emphasize: true,
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1, color: Color(0xFFEEF1F4)),
                        ),
                        _InfoRow(
                          label: 'ID perangkat',
                          value: _clientId,
                          mono: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_waNumber.isNotEmpty)
                    FilledButton.icon(
                      onPressed: _openWhatsApp,
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: Text('Hubungi ${AppConfig.trialContactName}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: BrandColors.greenDark,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        textStyle: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    )
                  else
                    Text(
                      'Hubungi ${AppConfig.trialContactName} untuk '
                      'memperpanjang lisensi.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.greenDark,
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _copyId,
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Salin ID perangkat'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Data Anda aman. Jurnal trading, riwayat posisi demo, dan '
                    'pengaturan tetap tersimpan di perangkat ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: AppColors.muted.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;
  final bool emphasize;

  const _InfoRow({
    required this.label,
    required this.value,
    this.mono = false,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: mono ? 11 : 13,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w600,
              color: emphasize ? BrandColors.orangeDark : const Color(0xFF111827),
              fontFamily: mono ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }
}

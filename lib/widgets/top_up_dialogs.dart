import 'package:flutter/material.dart';

Future<void> showTopUpDialog(BuildContext context, Function(double) onConfirm) async {
  final controller = TextEditingController();
  await showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Top Up Saldo Demo'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Masukkan Nominal (USD)',
          prefixText: '\$ ',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(
          onPressed: () {
            final val = double.tryParse(controller.text) ?? 0;
            if (val > 0) {
              Navigator.pop(context);
              onConfirm(val);
            }
          },
          child: const Text('Top Up'),
        ),
      ],
    ),
  );
}

Future<void> showReceiptDialog(BuildContext context, double amount, String trxId) async {
  await showDialog(
    context: context,
    builder: (context) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 500),
              builder: (context, double scale, child) => Transform.scale(scale: scale, child: child),
              child: const Icon(Icons.check_circle, color: Colors.green, size: 80),
            ),
            const SizedBox(height: 16),
            const Text('Top Up Berhasil!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _infoRow('Trx ID', trxId),
            _infoRow('Nominal', '\$${amount.toStringAsFixed(2)}'),
            _infoRow('Status', 'Sukses'),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup')),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _infoRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );

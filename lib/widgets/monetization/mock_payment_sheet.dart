import 'package:flutter/material.dart';

import '../../art/palette.dart';
import '../../services/monetization/store_service.dart';
import '../game_button.dart';
import '../game_text.dart';

/// Pretend checkout used until a real payment gateway is connected.
/// Returns true when the player confirmed (after a short "processing" wait).
Future<bool> showMockPaymentSheet(
  BuildContext context,
  StoreProduct product, {
  Duration processing = const Duration(milliseconds: 900),
}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: const Color(0xFF0C2638),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: Color(0x8016C8E5)),
    ),
    builder: (_) => _PaymentSheet(product: product, processing: processing),
  );
  return r ?? false;
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.product, required this.processing});

  final StoreProduct product;
  final Duration processing;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  bool _busy = false;

  Future<void> _pay() async {
    setState(() => _busy = true);
    await Future<void>.delayed(widget.processing);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0x33FFB300),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFB300)),
              ),
              child: const GameText(
                'TEST STORE — no real money will be charged.',
                size: 13,
                color: Color(0xFFFFE082),
                align: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            GameText(
              p.title,
              size: 20,
              weight: FontWeight.w800,
              color: Palette.goldLight,
            ),
            GameText(p.description, size: 14, color: Colors.white70),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(child: GameText('Price', size: 16)),
                Text(
                  p.price,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_busy)
              const Column(
                children: [
                  CircularProgressIndicator(color: Palette.gold),
                  SizedBox(height: 8),
                  GameText('Processing payment…', size: 14),
                ],
              )
            else ...[
              GameButton(
                label: 'Buy (test)',
                icon: Icons.lock,
                tone: ButtonTone.green,
                height: 54,
                fontSize: 18,
                onPressed: _pay,
              ),
              const SizedBox(height: 8),
              GameButton(
                label: 'Cancel',
                icon: Icons.close,
                height: 46,
                fontSize: 16,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

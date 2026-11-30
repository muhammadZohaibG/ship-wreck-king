import 'dart:async';

import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../data/weapons_data.dart';
import '../services/audio_manager.dart';
import '../services/monetization/ad_service.dart';
import '../services/monetization/store_service.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/game_text.dart';
import '../widgets/monetization/ad_offer_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/toast.dart';

/// Coin packs and bundles, plus free coins for an optional ad. Payments and
/// ads run through mock gateways until real ones are connected.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  Services get _s => Services.instance;
  Timer? _tick;
  String? _buying;

  @override
  void initState() {
    super.initState();
    // Refresh the free-coins countdown.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _s.ads.freeCoinsWait > Duration.zero) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _buy(StoreProduct p) async {
    if (_buying != null) return;
    setState(() => _buying = p.id);
    final r = await _s.store.buy(context, p);
    if (!mounted) return;
    setState(() => _buying = null);
    if (r == PurchaseResult.success) _s.audio.playSfx(Sfx.treasureOpen);
    showToast(
      context,
      kPurchaseMessages[r]!,
      good: r == PurchaseResult.success,
    );
  }

  Future<void> _freeCoins() async {
    final got = _s.ads.claimFreeCoins();
    if (!mounted) return;
    setState(() {});
    if (got > 0) {
      _s.audio.playSfx(Sfx.coin);
      showToast(context, 'Free coins! +$got');
    }
  }

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return CoachOnFirstVisit(
      id: 'shop',
      steps: [
        CoachStep(
          'Free coins! Watch a short optional ad every few minutes. Ads are never forced.',
          target: _kFreeCoins,
        ),
        const CoachStep(
          'Coin packs and bundles are here too. Bundles with cannons can be bought only once.',
        ),
      ],
      child: ScreenFrame(
        title: 'Shop',
        child: ListenableBuilder(
          listenable: _s.profile,
          builder: (context, _) {
            final wait = _s.ads.freeCoinsWait;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
              children: [
                const _TestModeNotice(),
                const SizedBox(height: 10),
                if (_s.ads.offersEnabled) ...[
                  _Card(
                    key: _kFreeCoins,
                    icon: Icons.card_giftcard,
                    iconColor: Palette.turquoise,
                    title: 'Free Coins',
                    description:
                        '+${_s.ads.freeCoinsAmount} coins for watching a short ad. Every 5 minutes.',
                    action: AdOfferButton(
                      placement: AdPlacement.freeCoins,
                      label: wait > Duration.zero
                          ? 'Next free coins in ${_clock(wait)}'
                          : 'Get +${_s.ads.freeCoinsAmount} coins',
                      enabled: wait == Duration.zero,
                      tone: ButtonTone.green,
                      onRewarded: _freeCoins,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                for (final p in kStoreProducts) ...[
                  _Card(
                    icon: p.weaponIds.isNotEmpty
                        ? Icons.local_fire_department
                        : Icons.monetization_on,
                    iconColor: p.weaponIds.isNotEmpty
                        ? const Color(0xFFFF7043)
                        : Palette.gold,
                    title: p.title,
                    description: p.description,
                    badge: p.badge,
                    extras: [
                      if (p.coins > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CoinIcon(size: 16),
                            const SizedBox(width: 4),
                            DisplayText(formatNumber(p.coins), size: 15),
                          ],
                        ),
                      for (final w in p.weaponIds)
                        GameText(
                          '+ ${weaponById(w).name}',
                          size: 13,
                          color: const Color(0xFFFFAB91),
                        ),
                    ],
                    action: !_s.store.canBuy(p)
                        ? const GameText(
                            '✓ Owned',
                            size: 16,
                            color: Palette.health,
                            align: TextAlign.center,
                          )
                        : GameButton(
                            label: _buying == p.id ? 'Please wait…' : p.price,
                            icon: Icons.shopping_cart,
                            tone: ButtonTone.gold,
                            height: 48,
                            fontSize: 18,
                            enabled: _buying == null,
                            onPressed: () => _buy(p),
                          ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TestModeNotice extends StatelessWidget {
  const _TestModeNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x33FFB300),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFB300)),
      ),
      child: const Row(
        children: [
          Icon(Icons.science, color: Color(0xFFFFE082)),
          SizedBox(width: 8),
          Expanded(
            child: GameText(
              'Test mode: purchases and ads are simulated. No real money is charged.',
              size: 13,
              color: Color(0xFFFFE082),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.action,
    this.badge,
    this.extras = const [],
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final Widget action;
  final String? badge;
  final List<Widget> extras;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xE0213A55), Color(0xE0142638)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.gold.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconColor.withValues(alpha: 0.18),
                  border: Border.all(color: iconColor, width: 2),
                ),
                child: Icon(icon, color: iconColor, size: 30),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: GameText(
                            title,
                            size: 17,
                            weight: FontWeight.w800,
                            color: Palette.goldLight,
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Palette.danger,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: GameText(badge!, size: 11),
                          ),
                        ],
                      ],
                    ),
                    GameText(description, size: 13, color: Colors.white70),
                    if (extras.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(spacing: 10, runSpacing: 2, children: extras),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}

final GlobalKey _kFreeCoins = GlobalKey();

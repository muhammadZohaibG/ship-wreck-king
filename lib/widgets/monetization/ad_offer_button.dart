import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/monetization/ad_service.dart';
import '../../services/services.dart';
import '../game_button.dart';
import '../game_text.dart';
import '../ui/game_style.dart';
import '../toast.dart';

/// An optional "watch an ad for a reward" button. It first asks the ad
/// network whether an ad is available: if not, the button says so and no
/// reward is possible. [onRewarded] runs only after an ad was watched to
/// the end. Hidden entirely when the player turned ad offers off.
class AdOfferButton extends StatefulWidget {
  const AdOfferButton({
    super.key,
    required this.placement,
    required this.label,
    required this.onRewarded,
    this.icon,
    this.tone = ButtonTone.blue,
    this.height = 52,
    this.fontSize = 16,
    this.enabled = true,
    this.circular = false,
  });

  final AdPlacement placement;
  final String label;
  final FutureOr<void> Function() onRewarded;

  /// What the ad pays for; shown at the right. The left always carries the
  /// watch-an-ad TV logo.
  final IconData? icon;
  final ButtonTone tone;
  final double height;
  final double fontSize;

  /// False while the reward cannot be used (cooldown, nothing to repair).
  final bool enabled;

  /// A big round button (used to revive) instead of a wide one.
  final bool circular;

  @override
  State<AdOfferButton> createState() => _AdOfferButtonState();
}

enum _AdState { checking, ready, none, playing }

class _AdOfferButtonState extends State<AdOfferButton> {
  AdService get _ads => Services.instance.ads;
  _AdState _state = _AdState.checking;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _state = _AdState.checking);
    final ok = await _ads.check(widget.placement);
    if (mounted) setState(() => _state = ok ? _AdState.ready : _AdState.none);
  }

  Future<void> _watch() async {
    if (_state == _AdState.none) return _check();
    if (_state != _AdState.ready || !widget.enabled) return;
    setState(() => _state = _AdState.playing);
    final r = await _ads.watch(context, widget.placement);
    if (!mounted) return;
    switch (r) {
      case AdResult.rewarded:
        await widget.onRewarded();
      case AdResult.skipped:
        showToast(context, 'Ad closed early — no reward.', good: false);
      case AdResult.unavailable:
        showToast(
          context,
          'No ad available right now — no reward.',
          good: false,
        );
    }
    if (mounted) await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ads.offersEnabled) return const SizedBox.shrink();
    final (sub, on) = switch (_state) {
      _AdState.checking => ('Checking for an ad…', false),
      _AdState.playing => ('Playing ad…', false),
      _AdState.none => (
        _ads.underDailyLimit
            ? 'No ad available • tap to retry'
            : 'Daily ad limit reached',
        _ads.underDailyLimit,
      ),
      _AdState.ready => ('Watch a short ad (optional)', widget.enabled),
    };
    if (widget.circular) {
      return _CircleAdButton(
        label: widget.label,
        sublabel: sub,
        busy: _state == _AdState.checking || _state == _AdState.playing,
        ready: _state == _AdState.ready && widget.enabled,
        onPressed: on ? _watch : null,
      );
    }
    return GameButton(
      label: widget.label,
      sublabel: sub,
      icon: Icons.ondemand_video,
      trailingIcon: widget.icon,
      tone: _state == _AdState.ready && widget.enabled
          ? widget.tone
          : ButtonTone.wood,
      height: widget.height,
      fontSize: widget.fontSize,
      enabled: on,
      onPressed: on ? _watch : null,
    );
  }
}

/// Big round "watch an ad" button: a TV logo over the reward, pulsing while
/// an ad is ready.
class _CircleAdButton extends StatefulWidget {
  const _CircleAdButton({
    required this.label,
    required this.sublabel,
    required this.busy,
    required this.ready,
    required this.onPressed,
  });

  final String label;
  final String sublabel;
  final bool busy;
  final bool ready;
  final VoidCallback? onPressed;

  @override
  State<_CircleAdButton> createState() => _CircleAdButtonState();
}

class _CircleAdButtonState extends State<_CircleAdButton>
    with SingleTickerProviderStateMixin {
  static const double _size = 176;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);
  bool _down = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    final lit = widget.ready;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: !on
            ? null
            : () {
                try {
                  Services.instance.click();
                } catch (_) {}
                widget.onPressed!();
              },
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, child) {
            final glow = lit ? 0.25 + 0.35 * _pulse.value : 0.0;
            return AnimatedScale(
              scale: _down ? 0.94 : 1,
              duration: const Duration(milliseconds: 90),
              child: Opacity(
                opacity: on ? 1 : 0.6,
                child: Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.4),
                      radius: 1.0,
                      colors: lit
                          ? const [
                              Color(0xFF5BF0B5),
                              GameColors.emerald,
                              Color(0xFF0E9E63),
                            ]
                          : const [
                              GameColors.surfaceHigh,
                              GameColors.surface,
                              Color(0xFF0A1F2F),
                            ],
                    ),
                    border: Border.all(color: GameColors.gold, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: GameColors.emerald.withValues(alpha: glow),
                        blurRadius: 26,
                        spreadRadius: 4,
                      ),
                      const BoxShadow(
                        color: Colors.black54,
                        blurRadius: 10,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: child,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.busy)
                  const SizedBox(
                    width: 38,
                    height: 38,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: GameColors.gold,
                    ),
                  )
                else
                  Icon(
                    Icons.ondemand_video,
                    size: 46,
                    color: lit ? GameColors.navy : GameColors.white,
                  ),
                const SizedBox(height: 4),
                GameText(
                  widget.label,
                  size: 19,
                  weight: FontWeight.w900,
                  color: lit ? GameColors.navy : GameColors.white,
                  align: TextAlign.center,
                  maxLines: 2,
                  shadow: !lit,
                ),
                const SizedBox(height: 2),
                Text(
                  widget.sublabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    color: (lit ? GameColors.navy : GameColors.white)
                        .withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

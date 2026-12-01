import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/ship_25d_painter.dart';
import '../../models/faction.dart';
import '../../models/ship_definition.dart';
import '../../models/weapon_definition.dart';
import '../camera3d.dart';
import '../combat/damage_system.dart';
import '../ship_wreck_game.dart';
import 'ship_controller.dart';

/// Shared behaviour of every ship in the world: physics sync, collisions,
/// wake foam, damage smoke, hit flash and the sinking sequence.
abstract class ShipComponent extends PositionComponent
    with HasGameReference<ShipWreckGame> {
  ShipComponent({
    required this.style,
    required this.motion,
    required this.health,
    required this.uid,
    required this.faction,
    this.visualScale = 1,
  }) : super(priority: 5, anchor: Anchor.center);

  final ShipStyle style;
  final ShipMotion motion;
  final HealthState health;
  final int uid;
  final Faction faction;
  final double visualScale;

  /// Ships this one fights no matter what the factions say (an ally the
  /// player kept shooting turns on them).
  final Set<int> grudges = {};

  /// Uid of the ship that dealt the last hit, and of the one that sank us.
  int lastAttacker = 0;
  int killerUid = 0;

  /// True once the player has damaged this ship.
  bool damagedByPlayer = false;

  // Fire: armour-piercing damage over time.
  double burnTime = 0;
  double burnDps = 0;
  int burnBy = 0;
  double _burnTick = 0;

  // Chain shot: torn sails.
  double slowTime = 0;
  double slowAmount = 0;

  /// Muzzle-flash brightness per cannon direction, set when it fires.
  final Map<Mount, double> gunFlash = {};

  void flashGuns(Mount m) => gunFlash[m] = 1;

  /// Cannons drawn on deck, in ship space.
  List<CannonSpot> get cannonSpots => const [];

  /// Coat colour of the captain standing at the helm.
  Color get captainCoat => const Color(0xFF1E1E22);

  /// Seconds of protection after a revive.
  double invulnerable = 0;

  bool get burning => burnTime > 0;

  /// Deck height expressed on the squashed sea plane, for smoke and fire.
  double get _deckLift => Camera3D.groundRise(View25.hullHeight(style));

  /// Top-speed multiplier while the sails are torn.
  double get sailFactor =>
      (slowTime > 0 ? 1 - slowAmount : 1) *
      game.weather.speedFactorAt(motion.x, motion.y) *
      loadFactor;

  /// Top-speed multiplier from what the ship carries (cargo is heavy).
  double get loadFactor => 1;

  /// Sunken NPC ships leave the world; the player's hull stays for a revive.
  bool get removeWhenSunk => true;

  static const double sinkDuration = 2.4;
  double sinkTime = 0;
  double _hitFlash = 0;
  double _wakeTimer = 0;

  // Heel and spray: how fast the ship is turning and speeding up.
  double _lastHeading = double.nan;
  double _turn = 0;
  double _lastSpeed = 0;
  double _sprayTimer = 0;
  double time = 0;
  final Paint _layerPaint = Paint();

  double get radius => style.collisionRadius * visualScale;

  /// True when the point (x, y) touches the hull. The hull is an ellipse
  /// as long and wide as the ship, turned with its heading, so a ball
  /// hits anywhere along the ship and not only near its centre.
  bool hullContains(double x, double y, {double pad = 5}) {
    final dx = x - motion.x, dy = y - motion.y;
    final c = math.cos(motion.heading), s = math.sin(motion.heading);
    final along = dx * c + dy * s, across = -dx * s + dy * c;
    final a = style.length * 0.5 * visualScale + pad;
    final b = style.beam * 0.5 * visualScale + pad;
    return (along * along) / (a * a) + (across * across) / (b * b) <= 1;
  }

  /// Size the ship is drawn at; the player's flagship is drawn a little
  /// larger than its collision size so it stands out as the hero.
  double get drawScale => visualScale;
  bool get alive => health.isAlive;
  bool get sinkingDone => !alive && sinkTime >= sinkDuration;

  /// Steering/firing for a living ship.
  void controlUpdate(double dt);

  /// Called exactly once, on the hit that destroys the ship.
  void onKilled();

  @override
  void onMount() {
    super.onMount();
    position.setValues(motion.x, motion.y);
  }

  @override
  void update(double dt) {
    time += dt;
    if (invulnerable > 0) invulnerable -= dt;
    if (gunFlash.isNotEmpty) {
      gunFlash.updateAll((_, v) => v - dt * 5);
      gunFlash.removeWhere((_, v) => v <= 0);
    }
    if (slowTime > 0) slowTime -= dt;
    if (alive && burnTime > 0) _burn(dt);
    if (alive) {
      controlUpdate(dt);
      game.map.resolve(motion, radius * 0.8);
    } else {
      sinkTime += dt;
      motion.speed *= math.exp(-1.5 * dt);
      motion.update(dt);
      if (sinkTime < sinkDuration * 0.8 && visible) {
        game.fx.burning(
          motion.x + Camera3D.upX * _deckLift,
          motion.y + Camera3D.upY * _deckLift,
          1,
        );
      }
      if (sinkTime >= sinkDuration && removeWhenSunk) removeFromParent();
    }
    position.setValues(motion.x, motion.y);
    if (_hitFlash > 0) _hitFlash -= dt;

    // Turn rate, smoothed, for the heel into turns.
    if (_lastHeading.isNaN) _lastHeading = motion.heading;
    var dh = motion.heading - _lastHeading;
    dh = math.atan2(math.sin(dh), math.cos(dh));
    _lastHeading = motion.heading;
    if (dt > 0) _turn += (dh / dt - _turn) * math.min(1.0, dt * 6);

    // Wake foam from the stern while moving.
    final sp = motion.speed.abs();
    // Spray thrown off the bow when the ship surges forward.
    final surge = dt > 0 ? (sp - _lastSpeed) / dt : 0.0;
    _lastSpeed = sp;
    if (_sprayTimer > 0) _sprayTimer -= dt;
    if (alive && surge > motion.maxSpeed * 0.3 && _sprayTimer <= 0 && visible) {
      _sprayTimer = 0.12;
      final bow = style.length * 0.5 * visualScale;
      game.fx.foam(
        motion.x + math.cos(motion.heading) * bow,
        motion.y + math.sin(motion.heading) * bow,
        4 + style.beam * 0.15,
      );
    }
    if (sp > 18 && alive && visible) {
      _wakeTimer -= dt;
      if (_wakeTimer <= 0) {
        _wakeTimer = game.quality == 0 ? 0.11 : 0.06;
        final c = math.cos(motion.heading), s = math.sin(motion.heading);
        final back = style.length * 0.45 * visualScale;
        final side = style.beam * 0.3 * visualScale;
        final size = 2.5 + style.beam * 0.08 + sp * 0.01;
        game.fx.foam(
          motion.x - c * back - s * side,
          motion.y - s * back + c * side,
          size,
        );
        game.fx.foam(
          motion.x - c * back + s * side,
          motion.y - s * back - c * side,
          size,
        );
        if (game.quality > 0) {
          final bow = style.length * 0.5 * visualScale;
          game.fx.foam(motion.x + c * bow, motion.y + s * bow, size * 0.6);
        }
      }
    }
    // Smoke and flames when badly damaged.
    if (alive && visible) {
      if (health.fraction < 0.4) {
        game.fx.burning(
          motion.x + Camera3D.upX * _deckLift,
          motion.y + Camera3D.upY * _deckLift,
          0.4 - health.fraction,
        );
      }
      if (burning) {
        game.fx.burning(
          motion.x + Camera3D.upX * _deckLift,
          motion.y + Camera3D.upY * _deckLift,
          0.7,
        );
      }
    }
  }

  /// Whether the ship is on (or just off) the screen; effects are skipped
  /// for ships nobody can see.
  bool get visible => game.isOnScreen(motion.x, motion.y, style.length);

  void _burn(double dt) {
    burnTime -= dt;
    _burnTick += dt;
    if (_burnTick < 0.5 && burnTime > 0) return;
    final dmg = burnDps * _burnTick;
    _burnTick = 0;
    final r = hit(dmg, attacker: burnBy, pierce: true, flash: false);
    if (r.dealt > 0) game.onBurnDamage(this, r.dealt);
  }

  /// Applies a hit from the ship with uid [attacker] (0 = no one).
  DamageResult hit(
    double damage, {
    int attacker = 0,
    bool pierce = false,
    bool flash = true,
  }) {
    if (!alive || invulnerable > 0) return const DamageResult(0, false);
    final r = health.takeDamage(damage, pierce: pierce);
    if (flash) _hitFlash = 0.14;
    if (attacker != 0) lastAttacker = attacker;
    onDamaged(r, attacker);
    if (r.killed) {
      killerUid = attacker;
      burnTime = 0;
      motion.speed *= 0.4;
      onKilled();
    }
    return r;
  }

  /// Sets the ship on fire and/or tears its sails.
  void applyEffect(ShotEffect e, int attacker) {
    if (!alive || invulnerable > 0) return;
    if (e.burns) {
      final wasBurning = burning;
      burnTime = e.burnSeconds;
      burnDps = wasBurning ? burnDps.clamp(e.burnDps, 99.0) : e.burnDps;
      burnBy = attacker;
      if (!wasBurning) _burnTick = 0;
    }
    if (e.slows) {
      slowTime = e.slowSeconds;
      slowAmount = e.slow;
    }
  }

  /// Called after every hit that lands (including fire damage).
  void onDamaged(DamageResult r, int attacker) {}

  /// Brings a sunk ship back with [hp] hull points.
  void revive(double hp, {double protection = 3}) {
    health.revive(hp);
    sinkTime = 0;
    killerUid = 0;
    burnTime = 0;
    slowTime = 0;
    invulnerable = protection;
    motion.speed = 0;
  }

  @override
  void render(Canvas canvas) {
    if (invulnerable > 0 && (invulnerable * 8).floor().isOdd) return;
    final sinkT = alive ? 0.0 : (sinkTime / sinkDuration).clamp(0.0, 1.0);
    final sinking = sinkT > 0;
    final top = View25.topHeight(style) * drawScale;
    // Undo the sea plane's squash: the ship stands upright on its
    // waterline point.
    canvas.save();
    // Stand up off the sea, facing the camera.
    Camera3D.standUp(canvas);
    if (alive) {
      // Rock gently on the swell and heel over into turns.
      final pace = (motion.speed.abs() / motion.maxSpeed).clamp(0.0, 1.0);
      final heel = (-_turn * 0.05 * (0.4 + 0.6 * pace)).clamp(-0.05, 0.05);
      canvas.translate(0, math.sin(time * 1.7 + uid) * top * 0.01);
      canvas.rotate(heel + math.sin(time * 1.3 + uid) * 0.01);
    }
    if (sinking) {
      // Settle into the water, listing over, and fade.
      _layerPaint.color = Color.fromRGBO(255, 255, 255, 1 - sinkT);
      final r = style.length * drawScale + top;
      canvas.saveLayer(
        Rect.fromCircle(center: Offset(0, -top / 2), radius: r),
        _layerPaint,
      );
      // Everything below the waterline is hidden by the sea.
      canvas.clipRect(Rect.fromLTRB(-r, -r * 2, r, style.beam * 0.4));
      canvas.translate(0, sinkT * top * 0.7);
      canvas.rotate(sinkT * 0.35);
    }
    canvas.scale(drawScale);
    Ship25DPainter.paint(
      canvas,
      style,
      heading: motion.heading + Camera3D.yaw,
      billow: (motion.speed / motion.maxSpeed).clamp(0.0, 1.0),
      time: time,
      flash: _hitFlash > 0 ? _hitFlash / 0.14 : 0,
      glow: burning && alive ? 0.25 + 0.15 * math.sin(time * 22) : 0,
      cannons: cannonSpots,
      captain: alive ? captainCoat : null,
    );
    if (sinking) canvas.restore();
    // Overlays (health bar, flag pennant) float above the mast tops.
    if (alive) {
      canvas.translate(0, -top + style.length * 0.62 - 8);
      renderOverlay(canvas);
    }
    canvas.restore();
  }

  /// Unrotated decorations (health bars etc.).
  void renderOverlay(Canvas canvas) {}
}

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../art/story_scene_painter.dart';
import '../data/story_data.dart';
import '../models/mission_definition.dart';
import '../services/story_service.dart';
import '../widgets/game_text.dart';
import '../widgets/ui/game_style.dart';

/// Tells a part of the story: a painted picture, a few lines of text typed
/// out, tap to go on. The last page can end with the task that follows.
/// Pops with `true` when finished or skipped.
class StoryPlayerScreen extends StatefulWidget {
  const StoryPlayerScreen({
    super.key,
    required this.title,
    required this.pages,
    this.task,
    this.finishLabel = 'Set Sail!',
  });

  final String title;
  final List<StoryPage> pages;

  /// The mission this part leads into, shown after the last page.
  final MissionDefinition? task;
  final String finishLabel;

  @override
  State<StoryPlayerScreen> createState() => _StoryPlayerScreenState();
}

class _StoryPlayerScreenState extends State<StoryPlayerScreen>
    with SingleTickerProviderStateMixin {
  static const double _charsPerSecond = 46;

  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  final ValueNotifier<int> _shown = ValueNotifier(0);
  Duration _last = Duration.zero;
  double _typed = 0;
  int _page = 0;
  bool _closing = false;

  StoryPage get _current => widget.pages[_page];
  String get _text => StoryService.fill(_current.text);
  bool get _pageDone => _shown.value >= _text.length;
  bool get _lastPage => _page == widget.pages.length - 1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final dt = (d - _last).inMicroseconds / 1e6;
      _last = d;
      _time.value = d.inMicroseconds / 1e6;
      if (!_pageDone) {
        _typed += dt * _charsPerSecond;
        _shown.value = _typed.floor().clamp(0, _text.length);
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _shown.dispose();
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(true);
  }

  void _tap() {
    if (!_pageDone) {
      _typed = _text.length.toDouble();
      _shown.value = _text.length;
      return;
    }
    if (_lastPage) {
      _close();
      return;
    }
    setState(() {
      _page++;
      _typed = 0;
      _shown.value = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              child: ValueListenableBuilder<double>(
                key: ValueKey(page.scene),
                valueListenable: _time,
                builder: (_, t, _) => CustomPaint(
                  painter: StoryScenePainter(page.scene, t),
                  size: Size.infinite,
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: GameText(
                            widget.title,
                            size: 20,
                            display: true,
                            color: GameColors.goldLight,
                            outline: true,
                          ),
                        ),
                        TextButton(
                          onPressed: _close,
                          child: const GameText(
                            'Skip',
                            size: 16,
                            color: GameColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _textBox(page),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textBox(StoryPage page) {
    final task = _lastPage ? widget.task : null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      decoration: BoxDecoration(
        color: const Color(0xDD071827),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: GameColors.gold.withValues(alpha: 0.55),
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.speaker != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: GameText(
                page.speaker!,
                size: 15,
                display: true,
                color: GameColors.gold,
              ),
            ),
          ValueListenableBuilder<int>(
            valueListenable: _shown,
            builder: (_, n, _) {
              final text = _text;
              // The whole line is laid out (invisible) so the box does not
              // grow while the text is typed.
              return Stack(
                children: [
                  Opacity(
                    opacity: 0,
                    child: GameText(text, size: 17, weight: FontWeight.w500),
                  ),
                  GameText(
                    text.substring(0, n.clamp(0, text.length)),
                    size: 17,
                    weight: FontWeight.w500,
                    color: GameColors.white,
                  ),
                ],
              );
            },
          ),
          if (task != null)
            ValueListenableBuilder<int>(
              valueListenable: _shown,
              builder: (_, n, _) =>
                  n < _text.length ? const SizedBox.shrink() : _taskCard(task),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < widget.pages.length; i++)
                      Container(
                        width: i == _page ? 18 : 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(
                          color: i <= _page
                              ? GameColors.gold
                              : GameColors.muted.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ValueListenableBuilder<int>(
                    valueListenable: _shown,
                    builder: (_, n, _) => GameText(
                      n < _text.length
                          ? 'Tap to skip the text'
                          : _lastPage
                          ? widget.finishLabel
                          : 'Tap to continue',
                      size: 13,
                      color: GameColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _taskCard(MissionDefinition m) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: GameColors.gold.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: GameColors.gold.withValues(alpha: 0.6)),
    ),
    child: Row(
      children: [
        const Icon(Icons.flag_rounded, color: GameColors.gold),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GameText(
                'YOUR TASK',
                size: 12,
                color: GameColors.gold,
                weight: FontWeight.w800,
              ),
              GameText(m.title, size: 16, display: true),
              GameText(m.description, size: 14, color: GameColors.white),
            ],
          ),
        ),
      ],
    ),
  );
}

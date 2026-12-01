import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_tokens.dart';

/// Swipe-to-confirm. Replaces the old [Slider] on the reminder detail page.
///
/// Motion: zero-latency finger tracking during drag, progressive directional
/// chevrons, a subtle tactile tick when crossing the 88% commit threshold, and
/// a single-shot elastic snap-back when released early. Zero idle tickers.
class MemoSlideToConfirm extends StatefulWidget {
  final String label;
  final IconData icon;
  final Future<void> Function() onConfirm;
  final bool enabled;

  const MemoSlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirm,
    this.icon = Icons.check_rounded,
    this.enabled = true,
  });

  @override
  State<MemoSlideToConfirm> createState() => _MemoSlideToConfirmState();
}

class _MemoSlideToConfirmState extends State<MemoSlideToConfirm> {
  static const _height = 56.0;
  static const _inset = 4.0;
  static const _thumb = _height - _inset * 2;
  static const _threshold = 0.88;

  double _progress = 0;
  bool _dragging = false, _busy = false, _thresholdReached = false;

  Future<void> _confirm() async {
    if (_busy || !widget.enabled) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _progress = 1;
      _thresholdReached = false;
    });
    try {
      await widget.onConfirm();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0;
          _dragging = false;
          _thresholdReached = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.enabled && !_busy;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = (_dragging || reduced) ? Duration.zero : MemoMotion.base;
    final curve = _dragging ? Curves.linear : Curves.easeOutBack;

    return LayoutBuilder(builder: (context, box) {
      final maxDrag = (box.maxWidth - _height).clamp(1.0, double.infinity);
      final left = _inset + maxDrag * _progress;
      final armed = _dragging && _progress >= _threshold;
      final labelOpacity = (1 - _progress * 1.8).clamp(0.0, 1.0);

      return Semantics(
        button: true,
        label: widget.label,
        hint: '向右滑动',
        onTap: enabled ? _confirm : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: enabled
              ? (_) => setState(() {
                    _dragging = true;
                    _thresholdReached = false;
                  })
              : null,
          onHorizontalDragUpdate: enabled
              ? (d) {
                  final next = (_progress + d.delta.dx / maxDrag).clamp(0.0, 1.0);
                  final nowReached = next >= _threshold;
                  if (nowReached && !_thresholdReached) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() {
                    _progress = next;
                    _thresholdReached = nowReached;
                  });
                }
              : null,
          onHorizontalDragEnd: enabled
              ? (_) {
                  setState(() => _dragging = false);
                  if (_progress >= _threshold) {
                    _confirm();
                  } else {
                    setState(() {
                      _progress = 0;
                      _thresholdReached = false;
                    });
                  }
                }
              : null,
          onHorizontalDragCancel: enabled
              ? () => setState(() {
                    _dragging = false;
                    _progress = 0;
                    _thresholdReached = false;
                  })
              : null,
          child: Container(
            height: _height,
            decoration: BoxDecoration(
              color: enabled ? c.brand100 : c.canvas,
              borderRadius: BorderRadius.circular(MemoRadius.pill),
              border: Border.all(
                color: armed
                    ? c.brand500.withValues(alpha: 0.55)
                    : c.line.withValues(alpha: enabled ? 0.65 : 0.25),
                width: 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              AnimatedContainer(
                duration: duration,
                curve: curve,
                width: (left + _thumb + _inset).clamp(_height, box.maxWidth),
                height: _height,
                decoration: BoxDecoration(
                  gradient: enabled
                      ? LinearGradient(
                          colors: [
                            armed ? c.brand600 : c.brand500,
                            armed ? c.brand500 : c.brand400,
                          ],
                        )
                      : null,
                  color: enabled ? null : c.lineStrong,
                  borderRadius: BorderRadius.circular(MemoRadius.pill),
                ),
              ),
              Center(
                child: Opacity(
                  opacity: labelOpacity,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 22),
                      Text(
                        widget.label,
                        style: context.text.subtitle.copyWith(
                          color: enabled ? c.brand700 : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (enabled)
                Positioned(
                  right: 14,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1 - _progress * 1.4).clamp(0.0, 1.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (i) {
                          final alpha = (0.30 + i * 0.22 + _progress * 0.35).clamp(0.0, 0.95);
                          return Align(
                            widthFactor: 0.58,
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: c.brand700.withValues(alpha: alpha),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              AnimatedPositioned(
                duration: duration,
                curve: curve,
                left: left.clamp(_inset, _inset + maxDrag),
                top: _inset,
                child: AnimatedScale(
                  scale: _dragging ? (armed ? 1.06 : 1.04) : 1.0,
                  duration: reduced ? Duration.zero : MemoMotion.pressFast,
                  curve: MemoMotion.curve,
                  child: Container(
                    width: _thumb,
                    height: _thumb,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: armed ? c.brand400 : Colors.white,
                        width: armed ? 1.5 : 0.5,
                      ),
                      boxShadow: MemoShadow.card,
                    ),
                    child: _busy
                        ? Padding(
                            padding: const EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.brand500,
                            ),
                          )
                        : Icon(
                            widget.icon,
                            size: 24,
                            color: enabled
                                ? (armed ? c.brand600 : c.brand500)
                                : c.muted,
                          ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
    });
  }
}

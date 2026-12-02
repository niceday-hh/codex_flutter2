import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'design_tokens.dart';

/// A bounded RMS-amplitude history, updated by the existing PCM recorder at 10 Hz.
class RecordingMeter extends ChangeNotifier {
  final List<double> levels = List.filled(33, 0);
  bool active = false;
  double level = 0, dbfs = -90, peak = 0, transient = 0;
  int pulseStep = 0;

  void start() {
    active = true;
    _clear();
    notifyListeners();
  }

  void stop() {
    active = false;
    _clear();
    notifyListeners();
  }

  void _clear() {
    levels.fillRange(0, levels.length, 0);
    level = 0;
    dbfs = -90;
    peak = 0;
    transient = 0;
    pulseStep = 0;
  }

  void accept(dynamic event) {
    if (!active || event is! Map) return;
    final rms = event['dbfs'], top = event['peak'];
    if (rms is! num || top is! num || !rms.isFinite || !top.isFinite) return;
    dbfs = rms.toDouble().clamp(-90.0, 0.0).toDouble();
    peak = top.toDouble().clamp(0.0, 1.0).toDouble();
    // Expand human speech range (-54..-6 dBFS) with a gentle power curve so
    // normal speaking voices produce vivid, expressive bar motion while
    // preserving exact 0 at silence (-90 dBFS) and strict monotonicity.
    final linear = ((dbfs + 54) / 48).clamp(0.0, 1.0);
    final target = linear <= 0 ? 0.0 : math.pow(linear, 0.72).toDouble();
    final delta = (target - level).clamp(0.0, 1.0);
    transient = math.max(delta * 1.45, transient * 0.52).clamp(0.0, 1.0);
    level = target > level ? 0.78 * target + 0.22 * level : 0.40 * target + 0.60 * level;
    for (var i = 0; i < levels.length - 1; i++) {
      levels[i] = levels[i + 1];
    }
    levels[levels.length - 1] = level;
    pulseStep++;
    notifyListeners();
  }

  String get description => !active
      ? '波形显示实际录音音量'
      : peak >= 0.97
          ? '音量接近满幅，请稍离远一点'
          : dbfs < -45
              ? '声音偏小，请靠近麦克风'
              : dbfs > -15
                  ? '声音较大'
                  : '收音适中';
}

class RecordingWaveform extends StatefulWidget {
  final RecordingMeter meter;
  const RecordingWaveform({super.key, required this.meter});

  @override
  State<RecordingWaveform> createState() => _RecordingWaveformState();
}

class _RecordingWaveformState extends State<RecordingWaveform>
    with SingleTickerProviderStateMixin {
  static const _barCount = 33;
  late final AnimationController _stepAnim;
  final List<double> _fromBars = List.filled(_barCount, 0);
  final List<double> _targetBars = List.filled(_barCount, 0);
  final List<double> _peakCaps = List.filled(_barCount, 0);
  final List<int> _peakHold = List.filled(_barCount, 0);

  @override
  void initState() {
    super.initState();
    _stepAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 115),
    );
    widget.meter.addListener(_onMeter);
  }

  @override
  void didUpdateWidget(RecordingWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.meter != widget.meter) {
      oldWidget.meter.removeListener(_onMeter);
      widget.meter.addListener(_onMeter);
    }
  }

  @override
  void dispose() {
    widget.meter.removeListener(_onMeter);
    _stepAnim.dispose();
    super.dispose();
  }

  void _onMeter() {
    final m = widget.meter;
    if (!m.active) {
      _stepAnim.stop();
      _fromBars.fillRange(0, _barCount, 0);
      _targetBars.fillRange(0, _barCount, 0);
      _peakCaps.fillRange(0, _barCount, 0);
      _peakHold.fillRange(0, _barCount, 0);
      if (mounted) setState(() {});
      return;
    }

    final t = Curves.easeOutCubic.transform(_stepAnim.value);
    final half = (_barCount - 1) / 2.0;
    final phase = m.pulseStep * 0.68;

    for (var i = 0; i < _barCount; i++) {
      // Snapshot current interpolated height as new start for seamless 60fps bridging.
      _fromBars[i] = _fromBars[i] + (_targetBars[i] - _fromBars[i]) * t;

      final dist = (i - half).abs();
      final normDist = dist / half; // 0 at center, 1 at outer edges
      final histIdx = (m.levels.length - 1 - (dist * 0.75).round())
          .clamp(0, m.levels.length - 1);
      final bandBase = 0.62 * m.level + 0.38 * m.levels[histIdx];
      // Multi-harmonic center-symmetric modulation for organic music-equalizer bounce.
      final harmonic = 0.72 +
          0.22 * math.sin(phase + dist * 0.92) +
          0.16 * math.cos(phase * 1.45 - dist * 1.55);
      final burst = m.transient * (1.0 - normDist * 0.55) * 0.38;
      final centerBias = 0.42 + 0.58 * math.cos(normDist * math.pi * 0.5);
      final target = ((bandBase * harmonic + burst) * (0.48 + 0.52 * centerBias))
          .clamp(0.0, 1.0);
      _targetBars[i] = target;

      // Floating music-player peak cap: snaps up immediately, holds briefly, then drifts down.
      if (target >= _peakCaps[i]) {
        _peakCaps[i] = target;
        _peakHold[i] = 2;
      } else if (_peakHold[i] > 0) {
        _peakHold[i]--;
      } else {
        _peakCaps[i] = math.max(target, _peakCaps[i] - 0.085);
      }
    }

    // One-shot forward tween (never loops): bridges 10Hz samples smoothly at 60fps.
    _stepAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final auraPrimary = dark ? MemoColor.voiceAuraCyan : c.brand400;
    final auraSecondary = c.brand500;

    return Column(children: [
      const SizedBox(height: 6),
      Container(
        height: 60,
        width: double.infinity,
        decoration: BoxDecoration(
          color: dark
              ? c.surfaceAlt.withValues(alpha: 0.72)
              : c.brand50.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(MemoRadius.xl),
          border: Border.all(
            color: dark
                ? MemoColor.cardDarkRim
                : c.line.withValues(alpha: 0.8),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Static ambient aura inside RepaintBoundary: zero ticker, zero blur cost.
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.28, 0),
                        radius: 1.05,
                        colors: [
                          auraPrimary.withValues(alpha: dark ? 0.18 : 0.10),
                          auraSecondary.withValues(alpha: dark ? 0.14 : 0.06),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.52, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.36, 0),
                        radius: 0.95,
                        colors: [
                          auraSecondary.withValues(alpha: dark ? 0.22 : 0.10),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            RepaintBoundary(
              child: SizedBox(
                height: 54,
                width: double.infinity,
                child: CustomPaint(
                  painter: RecordingWavePainter(
                    widget.meter,
                    c.brand500,
                    lowColor: dark ? MemoColor.voiceAuraCyan : c.brand200,
                    peakColor: c.danger,
                    dark: dark,
                    stepAnim: _stepAnim,
                    fromBars: _fromBars,
                    targetBars: _targetBars,
                    peakCaps: _peakCaps,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      AnimatedBuilder(
        animation: widget.meter,
        builder: (_, child) => Text(
          widget.meter.description,
          style: TextStyle(
            color: widget.meter.active && widget.meter.peak >= 0.97 ? c.danger : c.muted,
            fontSize: 12,
          ),
        ),
      ),
    ]);
  }
}

class RecordingWavePainter extends CustomPainter {
  final RecordingMeter meter;
  final Color color;
  final Color? lowColor;
  final Color? peakColor;
  final bool dark;
  final Animation<double>? stepAnim;
  final List<double>? fromBars;
  final List<double>? targetBars;
  final List<double>? peakCaps;

  RecordingWavePainter(
    this.meter,
    this.color, {
    this.lowColor,
    this.peakColor,
    this.dark = false,
    this.stepAnim,
    this.fromBars,
    this.targetBars,
    this.peakCaps,
  }) : super(repaint: stepAnim != null ? Listenable.merge([meter, stepAnim]) : meter);

  @override
  void paint(Canvas canvas, Size size) {
    final count = meter.levels.length;
    final half = (count - 1) / 2.0;
    final step = ((size.width - 24) / count).clamp(0.0, 8.2);
    final edgeTone = lowColor ?? color.withValues(alpha: 0.45);
    final clipping = meter.active && meter.peak >= 0.97;
    final corePaint = Paint()..strokeCap = StrokeCap.round;
    final glowPaint = Paint()..strokeCap = StrokeCap.round;
    final capPaint = Paint();
    final t = stepAnim == null ? 1.0 : Curves.easeOutCubic.transform(stepAnim!.value);
    final midY = size.height / 2;
    final maxHalfHeight = midY - 4.5;

    for (var i = 0; i < count; i++) {
      final normPos = i / (count - 1);
      final normDist = (i - half).abs() / half;
      final envelope = 0.34 + 0.66 * math.cos(normDist * math.pi * 0.5);

      final double amp;
      if (fromBars != null && targetBars != null && meter.active) {
        amp = (fromBars![i] + (targetBars![i] - fromBars![i]) * t).clamp(0.0, 1.0);
      } else {
        amp = meter.levels[i];
      }

      final x = size.width / 2 + (i - half) * step;
      final height = (2.4 + amp * (maxHalfHeight - 2.4)).clamp(2.0, maxHalfHeight);

      final baseTone = dark
          ? Color.lerp(edgeTone, color, normPos)!
          : Color.lerp(edgeTone, color, (0.30 + 0.70 * amp).clamp(0.0, 1.0))!;
      final barColor = clipping && amp > 0.72 && peakColor != null
          ? Color.lerp(baseTone, peakColor, ((amp - 0.72) / 0.28).clamp(0.0, 1.0))!
          : baseTone;

      final alpha = meter.active
          ? (0.36 + 0.64 * envelope * (0.45 + 0.55 * amp)).clamp(0.0, 1.0)
          : 0.26 * envelope;

      // Cheap luminous outer halo stroke in dark mode (zero blur filter cost).
      if (dark && meter.active && amp > 0.08) {
        glowPaint
          ..color = barColor.withValues(alpha: (alpha * 0.24).clamp(0.0, 0.28))
          ..strokeWidth = 7.2 + amp * 1.6;
        canvas.drawLine(Offset(x, midY - height), Offset(x, midY + height), glowPaint);
      }

      corePaint
        ..color = barColor.withValues(alpha: alpha)
        ..strokeWidth = 3.0 + amp * 0.9;
      canvas.drawLine(Offset(x, midY - height), Offset(x, midY + height), corePaint);

      // Floating music-player peak caps above and below active bars.
      if (meter.active && peakCaps != null && peakCaps![i] > amp + 0.06 && peakCaps![i] > 0.14) {
        final capH = (2.4 + peakCaps![i] * (maxHalfHeight - 2.4)).clamp(3.0, maxHalfHeight);
        capPaint.color = (dark ? MemoColor.voiceAuraCyan : barColor)
            .withValues(alpha: (0.45 + 0.45 * envelope).clamp(0.0, 0.92));
        canvas.drawCircle(Offset(x, midY - capH - 1.5), 1.55, capPaint);
        canvas.drawCircle(Offset(x, midY + capH + 1.5), 1.55, capPaint);
      }
    }
  }

  @override
  bool shouldRepaint(RecordingWavePainter oldDelegate) =>
      oldDelegate.meter != meter ||
      oldDelegate.color != color ||
      oldDelegate.lowColor != lowColor ||
      oldDelegate.peakColor != peakColor ||
      oldDelegate.dark != dark ||
      oldDelegate.stepAnim != stepAnim;
}

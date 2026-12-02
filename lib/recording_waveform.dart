import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'design_tokens.dart';

/// A bounded RMS-amplitude + real multi-band FFT spectrum meter, updated by the
/// native PCM recorder at ~30 Hz (and compatible with legacy 10 Hz dbfs/peak events).
class RecordingMeter extends ChangeNotifier {
  static const int bandCount = 20;
  final List<double> levels = List.filled(33, 0);
  final List<double> bands = List.filled(bandCount, 0);
  bool active = false, hasRealBands = false;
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
    bands.fillRange(0, bands.length, 0);
    hasRealBands = false;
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
    final linear = ((dbfs + 54) / 48).clamp(0.0, 1.0);
    final target = linear <= 0 ? 0.0 : math.pow(linear, 0.72).toDouble();
    final delta = (target - level).clamp(0.0, 1.0);
    transient = math.max(delta * 1.45, transient * 0.55).clamp(0.0, 1.0);
    level = target > level ? 0.80 * target + 0.20 * level : 0.42 * target + 0.58 * level;
    for (var i = 0; i < levels.length - 1; i++) {
      levels[i] = levels[i + 1];
    }
    levels[levels.length - 1] = level;

    final rawBands = event['bands'];
    if (rawBands is List && rawBands.isNotEmpty) {
      hasRealBands = true;
      for (var i = 0; i < bandCount; i++) {
        final srcIdx = (i * rawBands.length / bandCount).floor().clamp(0, rawBands.length - 1);
        final v = rawBands[srcIdx];
        final raw = v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : 0.0;
        // Fast attack, smooth musical decay per frequency band.
        bands[i] = raw > bands[i] ? 0.82 * raw + 0.18 * bands[i] : 0.45 * raw + 0.55 * bands[i];
      }
    } else {
      hasRealBands = false;
    }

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

/// 360° radial rainbow circular audio spectrum visualizer.
///
/// When [child] is provided (e.g. the central circular microphone button on
/// VoicePage), renders a full uncramped circular spectrum ring radiating outward
/// around [child]. When [child] is null (standalone usage/tests), renders the
/// spectrum ring with the live volume status caption underneath.
class RecordingWaveform extends StatefulWidget {
  final RecordingMeter meter;
  final Widget? child;
  final double size;
  final double innerRadius;

  const RecordingWaveform({
    super.key,
    required this.meter,
    this.child,
    this.size = 248,
    this.innerRadius = 77,
  });

  @override
  State<RecordingWaveform> createState() => _RecordingWaveformState();
}

class _RecordingWaveformState extends State<RecordingWaveform>
    with SingleTickerProviderStateMixin {
  static const _barCount = 80;
  late final AnimationController _stepAnim;
  final List<double> _fromBars = List.filled(_barCount, 0);
  final List<double> _targetBars = List.filled(_barCount, 0);

  @override
  void initState() {
    super.initState();
    _stepAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 52),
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
      if (mounted) setState(() {});
      return;
    }

    final t = Curves.easeOutCubic.transform(_stepAnim.value);
    final half = _barCount ~/ 2;
    final phase = m.pulseStep * 0.45;

    for (var i = 0; i < _barCount; i++) {
      _fromBars[i] = _fromBars[i] + (_targetBars[i] - _fromBars[i]) * t;

      // Mirror spectrum cleanly left/right around the vertical axis (top = low/mid punch,
      // sides = mid/vocal richness, bottom = shimmering highs) just like circular music visualizers.
      final mirrorIdx = i < half ? i : (_barCount - 1 - i);
      final bandPos = (mirrorIdx / (half - 1)) * (RecordingMeter.bandCount - 1);
      final b0 = bandPos.floor().clamp(0, RecordingMeter.bandCount - 1);
      final b1 = (b0 + 1).clamp(0, RecordingMeter.bandCount - 1);
      final frac = bandPos - b0;

      final double energy;
      if (m.hasRealBands) {
        final interpolated = m.bands[b0] * (1 - frac) + m.bands[b1] * frac;
        // Blend real FFT band energy with a gentle micro-ripple so adjacent bars look crisp and organic.
        final ripple = 0.88 + 0.12 * math.sin(phase + mirrorIdx * 0.65);
        energy = (interpolated * ripple + m.transient * 0.18).clamp(0.0, 1.0);
      } else {
        final wave = 0.62 +
            0.24 * math.sin(phase + mirrorIdx * 0.52) +
            0.16 * math.cos(phase * 1.35 - mirrorIdx * 0.88);
        energy = (m.level * wave + m.transient * 0.22).clamp(0.0, 1.0);
      }
      _targetBars[i] = energy;
    }

    // One-shot forward tween (never loops): bridges 30Hz native FFT frames smoothly at 60fps.
    _stepAnim.duration = Duration(milliseconds: m.hasRealBands ? 48 : 110);
    _stepAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ring = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: RecordingWavePainter(
                    widget.meter,
                    c.brand500,
                    peakColor: c.danger,
                    dark: dark,
                    innerRadius: widget.innerRadius,
                    stepAnim: _stepAnim,
                    fromBars: _fromBars,
                    targetBars: _targetBars,
                  ),
                ),
              ),
            ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );

    if (widget.child != null) return ring;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ring,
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
      ],
    );
  }
}

class RecordingWavePainter extends CustomPainter {
  final RecordingMeter meter;
  final Color color;
  final Color? peakColor;
  final bool dark;
  final double innerRadius;
  final Animation<double>? stepAnim;
  final List<double>? fromBars;
  final List<double>? targetBars;

  RecordingWavePainter(
    this.meter,
    this.color, {
    this.peakColor,
    this.dark = false,
    this.innerRadius = 77,
    this.stepAnim,
    this.fromBars,
    this.targetBars,
  }) : super(repaint: stepAnim != null ? Listenable.merge([meter, stepAnim]) : meter);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerLimit = math.min(size.width, size.height) / 2 - 4.0;
    final baseR = math.min(innerRadius, outerLimit - 14.0).clamp(24.0, outerLimit - 8.0);
    final maxBarLen = (outerLimit - baseR).clamp(10.0, 56.0);
    final count = targetBars?.length ?? 80;
    final t = stepAnim == null ? 1.0 : Curves.easeOutCubic.transform(stepAnim!.value);
    final clipping = meter.active && meter.peak >= 0.97;

    final sweepColors = dark
        ? const <Color>[
            MemoColor.spectrumGold,
            MemoColor.spectrumPeach,
            MemoColor.spectrumPink,
            MemoColor.spectrumViolet,
            MemoColor.spectrumCyan,
            MemoColor.spectrumViolet,
            MemoColor.spectrumPink,
            MemoColor.spectrumGold,
          ]
        : const <Color>[
            MemoColor.spectrumGoldLight,
            MemoColor.spectrumPeachLight,
            MemoColor.spectrumPinkLight,
            MemoColor.spectrumVioletLight,
            MemoColor.spectrumCyanLight,
            MemoColor.spectrumVioletLight,
            MemoColor.spectrumPinkLight,
            MemoColor.spectrumGoldLight,
          ];

    final rect = Rect.fromCircle(center: center, radius: outerLimit);
    final sweepShader = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: math.pi * 1.5,
      colors: sweepColors,
    ).createShader(rect);

    final glowPaint = Paint()
      ..shader = sweepShader
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final barPaint = Paint()
      ..shader = sweepShader
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final corePaint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final clipPaint = Paint()
      ..color = peakColor ?? color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / count);
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      final double amp;
      if (fromBars != null && targetBars != null && meter.active) {
        amp = (fromBars![i] + (targetBars![i] - fromBars![i]) * t).clamp(0.0, 1.0);
      } else {
        amp = meter.active ? meter.level : 0.0;
      }

      // Resting baseline ticks around the circle + expressive outward surge when speaking.
      final minLen = meter.active ? 5.5 : 3.5;
      final barLen = minLen + amp * (maxBarLen - minLen);
      final p0 = Offset(center.dx + cosA * baseR, center.dy + sinA * baseR);
      final p1 = Offset(center.dx + cosA * (baseR + barLen), center.dy + sinA * (baseR + barLen));

      // Layer 1: soft luminous colored outer glow (zero BackdropFilter cost).
      if (meter.active && amp > 0.06) {
        glowPaint
          ..strokeWidth = (dark ? 6.2 : 5.0) + amp * 1.6
          ..color = Colors.white.withValues(alpha: dark ? 0.28 : 0.20);
        canvas.drawLine(p0, p1, glowPaint);
      }

      // Layer 2: crisp rainbow spectrum ray.
      if (clipping && amp > 0.78 && peakColor != null) {
        clipPaint.strokeWidth = 2.6 + amp * 0.6;
        canvas.drawLine(p0, p1, clipPaint);
      } else {
        barPaint.strokeWidth = 2.5 + amp * 0.65;
        canvas.drawLine(p0, p1, barPaint);
      }

      // Layer 3: bright luminous inner core filament (gives reference-image glowing sheen).
      if (meter.active && amp > 0.10) {
        final coreLen = barLen * 0.72;
        final pCore = Offset(center.dx + cosA * (baseR + coreLen), center.dy + sinA * (baseR + coreLen));
        corePaint
          ..color = Colors.white.withValues(alpha: dark ? (0.45 + 0.40 * amp) : (0.35 + 0.30 * amp))
          ..strokeWidth = 1.25;
        canvas.drawLine(p0, pCore, corePaint);
      }
    }
  }

  @override
  bool shouldRepaint(RecordingWavePainter oldDelegate) =>
      oldDelegate.meter != meter ||
      oldDelegate.color != color ||
      oldDelegate.peakColor != peakColor ||
      oldDelegate.dark != dark ||
      oldDelegate.innerRadius != innerRadius ||
      oldDelegate.stepAnim != stepAnim;
}

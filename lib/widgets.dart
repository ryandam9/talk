import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// Full-width warning banner shown when a session fails to connect or
/// authenticate (invalid key, no credits, network, mic, …).
class ConnectionWarning extends StatelessWidget {
  const ConnectionWarning({
    super.key,
    required this.error,
    required this.onDismiss,
    this.onFix,
  });

  final SessionError error;
  final VoidCallback onDismiss;
  final VoidCallback? onFix;

  IconData get _icon => switch (error.kind) {
    SessionErrorKind.auth => Icons.key_off_rounded,
    SessionErrorKind.quota => Icons.account_balance_wallet_outlined,
    SessionErrorKind.rateLimit => Icons.hourglass_bottom_rounded,
    SessionErrorKind.network => Icons.wifi_off_rounded,
    SessionErrorKind.permission => Icons.mic_off_rounded,
    SessionErrorKind.server => Icons.cloud_off_rounded,
    SessionErrorKind.unknown => Icons.error_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, color: AppColors.red, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error.title,
                  style: TextStyle(
                    color: AppColors.red,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  error.message,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (onFix != null) ...[
            const SizedBox(width: 12),
            _action('Open Settings', onFix!),
          ],
          const SizedBox(width: 4),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.textDim,
            splashRadius: 18,
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }

  Widget _action(String label, VoidCallback onTap) {
    return Material(
      color: AppColors.red.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.red,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashboard surface card.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.glow = false,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool glow;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: glow
              ? AppColors.cyan.withValues(alpha: 0.22)
              : AppColors.border,
        ),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.08),
                  blurRadius: 40,
                  spreadRadius: -8,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

/// Small uppercase muted label used above values.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Text(text.toUpperCase(), style: AppText.label);
    if (icon == null) return t;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.textDim),
        const SizedBox(width: 8),
        t,
      ],
    );
  }
}

/// Section header with a tinted icon chip + title (used inside cards).
class CardTitle extends StatelessWidget {
  const CardTitle({
    super.key,
    required this.icon,
    required this.title,
    this.iconColor,
    this.trailing,
  });
  final IconData icon;
  final String title;

  /// Accent colour for the icon chip; lets each card carry its own hue.
  /// Defaults to the active theme's primary accent.
  final Color? iconColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ic = iconColor ?? AppColors.cyan;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: ic.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: ic),
        ),
        const SizedBox(width: 11),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.text,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

/// Solid cyan call-to-action.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.expand = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expand;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final lightLabel = Text(
      label,
      overflow: expand ? TextOverflow.ellipsis : TextOverflow.clip,
      softWrap: false,
      style: const TextStyle(
        color: Color(0xFF06222A),
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    );
    final dangerLabel = Text(
      label,
      overflow: expand ? TextOverflow.ellipsis : TextOverflow.clip,
      softWrap: false,
      style: TextStyle(
        color: AppColors.red,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    );
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: const Color(0xFF06222A)),
          const SizedBox(width: 8),
        ],
        if (expand) Flexible(child: lightLabel) else lightLabel,
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            decoration: BoxDecoration(
              // Buttons use a single solid accent fill (no gradient).
              color: danger
                  ? AppColors.red.withValues(alpha: 0.16)
                  : AppColors.cyan,
              borderRadius: BorderRadius.circular(10),
              border: danger
                  ? Border.all(color: AppColors.red.withValues(alpha: 0.5))
                  : null,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: danger
                ? Row(
                    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: AppColors.red),
                        const SizedBox(width: 8),
                      ],
                      if (expand) Flexible(child: dangerLabel) else dangerLabel,
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// Outlined / ghost button.
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.active = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool active;

  /// When true the button fills its (bounded) width and the label ellipsizes
  /// rather than overflowing — used when placed in an Expanded slot.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final c = active ? AppColors.cyan : AppColors.text;
    final labelText = Text(
      label,
      overflow: expand ? TextOverflow.ellipsis : TextOverflow.clip,
      softWrap: false,
      style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 14),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: c),
                  const SizedBox(width: 8),
                ],
                if (expand) Flexible(child: labelText) else labelText,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Big metric (value + label + optional delta).
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.valueColor,
    this.delta,
  });

  final String label;
  final String value;
  final String? sub;
  final Color? valueColor;
  final String? delta;

  @override
  Widget build(BuildContext context) {
    final vc = valueColor ?? AppColors.text;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: vc,
                  letterSpacing: -1,
                ),
              ),
              if (delta != null) ...[
                const SizedBox(width: 8),
                Text(
                  delta!,
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(
              sub!,
              style: TextStyle(color: AppColors.textDim, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// Animated audio waveform — bars sampled from live mic level, with an idle
/// shimmer so it always feels alive.
class Waveform extends StatefulWidget {
  const Waveform({
    super.key,
    required this.levels,
    required this.active,
    this.color,
    this.height = 120,
  });

  final List<double> levels;
  final bool active;

  /// Base waveform colour; defaults to the active theme's primary accent.
  final Color? color;
  final double height;

  @override
  State<Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<Waveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _WaveformPainter(
            levels: widget.levels,
            t: _c.value,
            active: widget.active,
            color: widget.color ?? AppColors.cyan,
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.levels,
    required this.t,
    required this.active,
    required this.color,
  });

  final List<double> levels;
  final double t;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final n = levels.length;
    if (n == 0) return;
    const gap = 4.0;
    final barW = (size.width - gap * (n - 1)) / n;
    final mid = size.height / 2;
    const twoPi = 2 * math.pi;

    // Overall loudness from the recent mic history drives how hard the bars
    // dance; a small baseline keeps the field gently alive when idle.
    var amp = 0.0;
    for (final l in levels) {
      if (l > amp) amp = l;
    }
    final drive = active ? 0.22 + amp : 0.10;

    // Multiple hues the field glides through so it never reads as a flat
    // white/green band. The base [color] anchors it; the rest add life.
    final palette = <Color>[
      color,
      AppColors.violet,
      AppColors.amber,
      AppColors.green,
      AppColors.cyanBright,
    ];
    Color sample(double p) {
      p = (p % 1.0 + 1.0) % 1.0; // wrap into 0..1
      final scaled = p * palette.length;
      final i = scaled.floor() % palette.length;
      final j = (i + 1) % palette.length;
      return Color.lerp(palette[i], palette[j], scaled - scaled.floor())!;
    }

    for (var i = 0; i < n; i++) {
      final env = math.sin((i / (n - 1)) * math.pi); // taper at the edges
      // Two detuned oscillators per bar give an organic wobble in the size.
      final o1 =
          0.5 + 0.5 * math.sin(t * twoPi * (1.0 + (i % 6) * 0.22) + i * 0.7);
      final o2 = 0.5 + 0.5 * math.sin(t * twoPi * 2.3 - i * 0.5);
      final wobble = o1 * 0.6 + o2 * 0.4;
      final lvl = ((levels[i] * 0.6 + drive * wobble) * env).clamp(0.0, 1.0);
      // Each dot stays roughly circular; it grows a little with the level.
      final h = barW + lvl * size.height * 0.42;
      final x = i * (barW + gap);

      // A travelling sine wave lifts every dot up and down with its phase
      // shifting along the row, so the whole field undulates like a curve
      // instead of only pulsing in place.
      final phase = t * twoPi + (i / n) * twoPi * 2.4;
      final swing = size.height * 0.22 * (active ? 0.6 + amp * 0.5 : 0.5);
      final cy = mid + math.sin(phase) * swing * env;

      // Hue marches across the palette by position and drifts over time.
      final c = sample((i / n) + t * 0.6);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, cy - h / 2, barW, math.max(h, barW)),
        Radius.circular(barW),
      );
      // Soft glow under each dot, blooming with its level.
      canvas.drawRRect(
        rect,
        Paint()
          ..color = c.withValues(alpha: (active ? 0.45 : 0.22) + 0.25 * lvl)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, active ? 8 : 5),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = c.withValues(alpha: active ? 0.98 : 0.6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter old) => true;
}

/// A labelled chip used in footers (Session ID, Codec, Encryption, …).
class InfoChip extends StatelessWidget {
  const InfoChip({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Smoothly tweens to [value] whenever it changes so metrics count up/down
/// instead of snapping — a little life on the dashboard numbers.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 600),
  });

  final int value;
  final Widget Function(int value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => builder(v.round()),
    );
  }
}

/// A small status dot that gently pulses (scale + soft glow) while [active],
/// and sits still otherwise. Stays within its [size] box; the glow only
/// paints outward.
class PulseDot extends StatefulWidget {
  const PulseDot({
    super.key,
    required this.color,
    this.size = 7,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _dot(double glow) => Container(
    width: widget.size,
    height: widget.size,
    decoration: BoxDecoration(
      color: widget.color,
      shape: BoxShape.circle,
      boxShadow: glow <= 0
          ? null
          : [
              BoxShadow(
                color: widget.color.withValues(alpha: glow),
                blurRadius: widget.size,
                spreadRadius: widget.size * 0.25,
              ),
            ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return _dot(0);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final pulse = 0.5 + 0.5 * math.sin(_c.value * 2 * math.pi);
        return Transform.scale(
          scale: 0.9 + 0.2 * pulse,
          child: _dot(0.2 + 0.4 * pulse),
        );
      },
    );
  }
}

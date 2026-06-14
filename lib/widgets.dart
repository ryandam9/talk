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
                  style: const TextStyle(
                    color: AppColors.red,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  error.message,
                  style: const TextStyle(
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
            _action('Open Configuration', onFix!),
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
            style: const TextStyle(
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

/// Section header with an icon chip + title (used inside cards).
class CardTitle extends StatelessWidget {
  const CardTitle({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textDim),
        const SizedBox(width: 10),
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.textDim,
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
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: const Color(0xFF06222A)),
          const SizedBox(width: 8),
        ],
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF06222A),
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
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
              gradient: danger ? null : AppColors.accentGradient,
              color: danger ? AppColors.red.withValues(alpha: 0.16) : null,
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
                      Text(
                        label,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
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
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final c = active ? AppColors.cyan : AppColors.text;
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
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: c),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: c,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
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

/// Big metric (value + label + optional delta).
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.valueColor = AppColors.text,
    this.delta,
  });

  final String label;
  final String value;
  final String? sub;
  final Color valueColor;
  final String? delta;

  @override
  Widget build(BuildContext context) {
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
                  color: valueColor,
                  letterSpacing: -1,
                ),
              ),
              if (delta != null) ...[
                const SizedBox(width: 8),
                Text(
                  delta!,
                  style: const TextStyle(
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
              style: const TextStyle(color: AppColors.textDim, fontSize: 12),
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
    this.color = AppColors.cyan,
    this.height = 120,
  });

  final List<double> levels;
  final bool active;
  final Color color;
  final double height;

  @override
  State<Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<Waveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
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
            color: widget.color,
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
    final gap = 4.0;
    final barW = (size.width - gap * (n - 1)) / n;
    final mid = size.height / 2;
    final twoPi = 2 * math.pi;

    for (var i = 0; i < n; i++) {
      // Idle shimmer envelope so the bar field breathes when not speaking.
      final idle = 0.10 + 0.06 * (0.5 + 0.5 * math.sin(t * twoPi + i * 0.5));
      final env = math.sin((i / (n - 1)) * math.pi); // taper at the edges
      final lvl = math.max(levels[i], active ? idle : idle * 0.6);
      final h = (lvl * env).clamp(0.0, 1.0) * (size.height * 0.92);
      final x = i * (barW + gap);

      final dist = (i - n / 2).abs() / (n / 2);
      final c = Color.lerp(color, AppColors.violet, dist * 0.5)!;
      final paint = Paint()
        ..color = c.withValues(alpha: active ? 0.95 : 0.5)
        ..style = PaintingStyle.fill;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, mid - h / 2, barW, math.max(h, barW)),
        Radius.circular(barW),
      );
      if (active && lvl > 0.3) {
        canvas.drawRRect(
          rect,
          Paint()
            ..color = c.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawRRect(rect, paint);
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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

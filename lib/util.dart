// Formatting helpers shared across pages.

String fmtInt(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

/// Compact form: 1234 -> "1.2k", 14200000 -> "14.2M".
String fmtCompact(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) {
    final v = n / 1000;
    return '${_trim(v)}k';
  }
  final v = n / 1000000;
  return '${_trim(v)}M';
}

String _trim(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

String money(double v) => '\$${v.toStringAsFixed(v >= 1 ? 2 : 4)}';

String fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  String two(int x) => x.toString().padLeft(2, '0');
  if (h > 0) return '${two(h)}:${two(m)}:${two(s)}';
  return '${two(m)}:${two(s)}';
}

String fmtClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final s = t.second.toString().padLeft(2, '0');
  final ap = t.hour < 12 ? 'AM' : 'PM';
  return '$h:$m:$s $ap';
}

String fmtHoursLabel(Duration d) {
  final h = d.inMinutes / 60.0;
  if (h >= 10) return '${h.round()}h';
  return '${h.toStringAsFixed(1)}h';
}

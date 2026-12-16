/// Formatage français sans dépendance à `intl` (pas d'initialisation de locale).
abstract final class Fmt {
  static const _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// 14 mars 2027
  static String date(DateTime? d) =>
      d == null ? '—' : '${d.day} ${_months[d.month - 1]} ${d.year}';

  /// 14 mars 2027 · 09:30
  static String dateTime(DateTime? d) =>
      d == null ? '—' : '${date(d)} · ${_two(d.hour)}:${_two(d.minute)}';

  /// 14 mars → 2 avr. 2027
  static String period(DateTime? start, DateTime? end) {
    if (start == null && end == null) return 'Dates à définir';
    if (start == null) return "Jusqu'au ${date(end)}";
    if (end == null) return 'À partir du ${date(start)}';
    final sameYear = start.year == end.year;
    final s = sameYear ? '${start.day} ${_months[start.month - 1]}' : date(start);
    return '$s → ${date(end)}';
  }

  /// 12 / 12.5 (pas de « .0 » inutile).
  static String qty(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v
        .toStringAsFixed(v.abs() < 10 ? 2 : 1)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String percent(double ratio) => '${(ratio * 100).round()} %';

  static String distance(double km) =>
      km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(km < 10 ? 1 : 0)} km';

  /// « dans 3 jours », « aujourd'hui », « terminée depuis 2 jours »
  static String daysLeft(DateTime? end, DateTime now) {
    if (end == null) return '';
    final days = DateTime(end.year, end.month, end.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    if (days < 0) return 'Terminée';
    if (days == 0) return "Se termine aujourd'hui";
    if (days == 1) return 'Plus que 1 jour';
    return 'Plus que $days jours';
  }
}

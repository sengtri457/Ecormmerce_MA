class DateHelper {
  DateHelper._();

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "Dec 30, 2026" in the shopper's time zone, or nothing for no date.
  static String format(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    return '${_months[local.month - 1]} ${local.day}, ${local.year}';
  }

  /// "Dec 30, 2026, 14:05".
  static String formatWithTime(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${format(date)}, $hour:$minute';
  }

  /// For dates the backend sends as "2026-12-30". Text that is not a date is
  /// shown as it came.
  static String formatIso(String? raw) {
    final date = DateTime.tryParse(raw ?? '');
    return date == null ? raw ?? '' : format(date);
  }
}

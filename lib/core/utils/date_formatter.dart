/// Consistent Brazilian Portuguese date & time formatting without extra packages.
class AppDateFormatter {
  AppDateFormatter._();

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// Example: `09/12/2026 às 00:43`
  static String full(DateTime? dt) {
    if (dt == null) return '--/--/---- --:--';
    final local = dt.toLocal();
    return '${_two(local.day)}/${_two(local.month)}/${local.year} às ${_two(local.hour)}:${_two(local.minute)}';
  }

  /// Example: `09/12/2026 • 00:43`
  static String compact(DateTime? dt) {
    if (dt == null) return '--/-- • --:--';
    final local = dt.toLocal();
    return '${_two(local.day)}/${_two(local.month)}/${local.year} • ${_two(local.hour)}:${_two(local.minute)}';
  }

  /// Example: `09/12 às 00:43:15`
  static String withSeconds(DateTime dt) {
    final local = dt.toLocal();
    return '${_two(local.day)}/${_two(local.month)}/${local.year} às ${_two(local.hour)}:${_two(local.minute)}:${_two(local.second)}';
  }
}

import 'package:intl/intl.dart';

/// Vietnamese currency, date, file-size, and PII-masking formatting helpers.
class AppFormatters {
  AppFormatters._();

  static final NumberFormat _vndFormat = NumberFormat('#,##0', 'vi_VN');
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');

  /// Formats numeric amount into Vietnamese Dong, e.g. `195.000đ`.
  static String formatVnd(num amount) => '${_vndFormat.format(amount)}đ';

  /// Formats [DateTime] into `dd/MM/yyyy`.
  static String formatDate(DateTime value) => _dateFormat.format(value.toLocal());

  /// Formats [DateTime] into `dd/MM/yyyy HH:mm`.
  static String formatDateTime(DateTime value) =>
      _dateTimeFormat.format(value.toLocal());

  /// Masks sensitive bank account numbers so only the last 4 digits are shown.
  static String maskBankAccount(String rawAccount) {
    final trimmed = rawAccount.trim();
    if (trimmed.length <= 4) {
      return '****';
    }
    return '****${trimmed.substring(trimmed.length - 4)}';
  }

  /// Formats byte length into human-readable KB / MB.
  static String formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }
}

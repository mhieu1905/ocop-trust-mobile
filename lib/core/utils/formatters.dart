import 'package:intl/intl.dart';

/// Vietnamese currency and date formatting helpers.
class AppFormatters {
  AppFormatters._();

  static final NumberFormat _vndFormat = NumberFormat('#,##0', 'vi_VN');
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');

  /// Formats numeric amount into Vietnamese Dong, e.g. `195.000đ`.
  static String formatVnd(num amount) => '${_vndFormat.format(amount)}đ';

  /// Formats [DateTime] into `dd/MM/yyyy`.
  static String formatDate(DateTime value) => _dateFormat.format(value);

  /// Formats [DateTime] into `dd/MM/yyyy HH:mm`.
  static String formatDateTime(DateTime value) => _dateTimeFormat.format(value);
}

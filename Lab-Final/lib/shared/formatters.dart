import 'package:intl/intl.dart';

final NumberFormat _pkrFormat = NumberFormat('#,##0', 'en_US');
final DateFormat _dateShortFormat = DateFormat('EEE, d MMM yyyy');
final DateFormat _dateTimeFormat = DateFormat('EEE, d MMM • h:mm a');
final DateFormat _timeFormat = DateFormat('h:mm a');

/// Formats amounts in Pakistani Rupees matching the approved mockup style:
/// e.g. `Rs. 3,200`.
String formatPkr(num amount) => 'Rs. ${_pkrFormat.format(amount.round())}';

String formatDateShort(DateTime value) => _dateShortFormat.format(value);

String formatDateTime(DateTime value) => _dateTimeFormat.format(value);

String formatTime(DateTime value) => _timeFormat.format(value);

String formatCountdown(Duration remaining) {
  if (remaining.isNegative || remaining == Duration.zero) return 'Expired';
  final hours = remaining.inHours;
  final minutes = remaining.inMinutes.remainder(60);
  if (hours > 0) return '${hours}h ${minutes}m left';
  return '${minutes}m left';
}

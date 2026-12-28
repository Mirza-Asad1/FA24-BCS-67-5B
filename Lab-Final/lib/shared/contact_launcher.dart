import 'package:url_launcher/url_launcher.dart';

/// Launches external Call (`tel:`) and WhatsApp (`https://wa.me/`) links.
/// FixMate intentionally provides NO in-app chat in the initial release.
/// Calling or WhatsApp messaging does NOT confirm a booking.
abstract final class ContactLauncherService {
  static String normalizePkPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      return '92${digits.substring(1)}';
    }
    return digits;
  }

  static Future<bool> launchPhoneCall(String phone) async {
    final sanitized = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri(scheme: 'tel', path: sanitized);
    if (!await canLaunchUrl(uri)) return false;
    return launchUrl(uri);
  }

  static Future<bool> launchWhatsApp({
    required String phone,
    String? prefilledText,
  }) async {
    final normalized = normalizePkPhone(phone);
    final query = prefilledText != null && prefilledText.isNotEmpty
        ? '?text=${Uri.encodeComponent(prefilledText)}'
        : '';
    final uri = Uri.parse('https://wa.me/$normalized$query');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

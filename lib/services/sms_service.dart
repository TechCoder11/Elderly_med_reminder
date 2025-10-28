import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// SMS service that opens the platform SMS composer using a sms: URI.
class SmsService {
  /// Open the SMS composer with [phoneNumber] and [message].
  /// Shows error on web, else opens native SMS app.
  Future<void> sendSms({
    required String phoneNumber,  
    required String message,
  }) async {
    if (kIsWeb) {
      debugPrint('SMS functionality not available on web');
      return;
    }

    final encoded = Uri.encodeComponent(message);
    final uri = Uri.parse('sms:$phoneNumber?body=$encoded');

    if (!await canLaunchUrl(uri)) {
      debugPrint('No SMS app available to handle URI: $uri');
      return;
    }

    await launchUrl(uri);
  }
}

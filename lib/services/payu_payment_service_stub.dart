import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> startPayuPayment({
  required BuildContext context,
  required int amountInr,
  required void Function(String message) onFailure,
  bool membershipSignup = false,
  String firstName = '',
  String email = '',
  String phone = '',
  String referralCode = '',
  String? promoCode,
}) async {
  if (!membershipSignup) {
    onFailure('PayU checkout is available on the membership page.');
    return;
  }
  final uri = Uri.https('www.alliancematrimony.online', '/membership.html', {
    'name': firstName,
    'email': email,
    'phone': phone,
    'profile_completion': '1',
    if (referralCode.isNotEmpty) 'referral_code': referralCode,
  });
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    onFailure('Unable to open the membership payment page.');
  }
}

import 'package:flutter/widgets.dart';

import 'payu_payment_service_stub.dart'
    if (dart.library.html) 'payu_payment_service_web.dart'
    as platform;

/// Starts a PayU hosted-checkout payment. On web, PayU redirects the browser
/// to its payment page and the outcome is delivered later via the
/// `payment-result-screen` route. On Android/iOS, checkout runs in an in-app
/// WebView that intercepts the same redirect. `context` is only used by the
/// native path to push that WebView screen.
class PayuPaymentService {
  static const int premiumAmountInr = 1199;

  Future<void> pay({
    required BuildContext context,
    required void Function(String message) onFailure,
    bool membershipSignup = false,
    String firstName = '',
    String email = '',
    String phone = '',
    String referralCode = '',
    String? promoCode,
  }) {
    return platform.startPayuPayment(
      context: context,
      amountInr: premiumAmountInr,
      membershipSignup: membershipSignup,
      firstName: firstName,
      email: email,
      phone: phone,
      referralCode: referralCode,
      promoCode: promoCode,
      onFailure: onFailure,
    );
  }
}

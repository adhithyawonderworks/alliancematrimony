import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  try {
    final user = Supabase.instance.client.auth.currentUser;
    final response = await Supabase.instance.client.functions.invoke(
      'create-payu-order',
      body: {
        'amount': amountInr,
        'firstname': firstName.isNotEmpty
            ? firstName
            : user?.userMetadata?['full_name'] ?? 'Alliance Member',
        'email': email.isNotEmpty ? email : user?.email ?? '',
        'phone': phone,
        'membershipSignup': membershipSignup,
        'profileCompletion': membershipSignup,
        'referralCode': referralCode,
        'promoCode': promoCode,
      },
    );
    if (response.data is! Map) {
      onFailure('Unable to start payment. Please try again.');
      return;
    }
    final order = Map<String, dynamic>.from(response.data as Map);
    if (order['error'] != null) {
      onFailure(order['error'].toString());
      return;
    }
    // Redirects the browser to PayU's hosted checkout page.
    globalContext.callMethod('openPayuCheckout'.toJS, order.jsify());
  } catch (_) {
    onFailure('Unable to start payment. Please try again.');
  }
}

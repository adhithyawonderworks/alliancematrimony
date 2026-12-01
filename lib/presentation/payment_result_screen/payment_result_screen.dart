import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../routes/app_routes.dart';

import 'package:adithyamatrimony/theme/app_colors.dart';

class PaymentResultScreen extends StatelessWidget {
  const PaymentResultScreen({
    super.key,
    required this.success,
    this.paidSignup = false,
    this.completeProfile = false,
    this.email = '',
    this.referralCode = '',
  });

  final bool success;
  final bool paidSignup;
  final bool completeProfile;
  final String email;
  final String referralCode;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !completeProfile,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  success ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 64,
                  color: success
                      ? const Color(0xFF4CAF50)
                      : const Color(0xFFE57373),
                ),
                const SizedBox(height: 24),
                Text(
                  success ? 'Payment Successful' : 'Payment Failed',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  success && paidSignup
                      ? completeProfile
                            ? 'Your payment is confirmed. Continue to Alliance Matrimony.'
                            : 'Your payment is confirmed. Continue to create your account.'
                      : success
                      ? 'Your premium access has been activated via PayU.'
                      : 'The PayU payment could not be completed. Please try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    color: AppColors.muted,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      if (success && paidSignup) {
                        final query = <String, String>{
                          'paid': '1',
                          if (email.isNotEmpty) 'email': email,
                          if (referralCode.isNotEmpty)
                            'referral_code': referralCode,
                          if (completeProfile) 'complete_profile': '1',
                        };
                        context.go(
                          Uri(
                            path: AppRoutes.signUpLoginScreen,
                            queryParameters: query,
                          ).toString(),
                        );
                      } else if (completeProfile) {
                        context.go(
                          Uri(
                            path: AppRoutes.signUpLoginScreen,
                            queryParameters: const {'complete_profile': '1'},
                          ).toString(),
                        );
                      } else {
                        context.go(AppRoutes.browseProfilesScreen);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFC8556A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      success && paidSignup
                          ? completeProfile
                                ? 'Continue'
                                : 'Create account'
                          : completeProfile
                          ? 'Try again'
                          : 'Continue',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

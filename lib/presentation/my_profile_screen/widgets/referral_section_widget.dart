import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../referrals_screen/referrals_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class ReferralSectionWidget extends StatelessWidget {
  static const int minimumPayoutCredits = 500;

  final String referralCode;
  final int referralCount;
  final int referralCredits;

  const ReferralSectionWidget({
    super.key,
    required this.referralCode,
    required this.referralCount,
    required this.referralCredits,
  });

  @override
  Widget build(BuildContext context) {
    final canTransfer = referralCredits >= minimumPayoutCredits;
    final referralAccent = AppColors.isLight
        ? const Color(0xFF8A4B18)
        : const Color(0xFFE8A87C);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: AppColors.isLight
                  ? [const Color(0xFFFFF5E9), const Color(0xFFFFF9F2)]
                  : [
                      const Color(0xFF2D1A00).withAlpha(179),
                      const Color(0xFF1A1000).withAlpha(128),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: referralAccent.withAlpha(AppColors.isLight ? 80 : 64),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: referralAccent.withAlpha(38),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.card_giftcard_rounded,
                        size: 20,
                        color: referralAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Referral Programme',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Earn ₹100 when a referral becomes a Pro member',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Stats row
                Row(
                  children: [
                    _buildStatCard(
                      '$referralCount',
                      'Friends Referred',
                      Icons.people_outline_rounded,
                    ),
                    const SizedBox(width: 10),
                    _buildStatCard(
                      '₹$referralCredits',
                      'Credits Earned',
                      Icons.account_balance_wallet_outlined,
                      onTap: canTransfer
                          ? () => _openPayoutPage(context)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    _buildStatCard(
                      '₹100',
                      'Per Referral',
                      Icons.star_outline_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: canTransfer
                        ? () => _openPayoutPage(context)
                        : null,
                    icon: const Icon(Icons.currency_rupee_rounded, size: 18),
                    label: Text(
                      canTransfer
                          ? 'Transfer referral income'
                          : 'Transfer available at ₹500',
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE8A87C),
                      foregroundColor: const Color(0xFF24101F),
                      disabledBackgroundColor: AppColors.border,
                      disabledForegroundColor: AppColors.muted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (!canTransfer) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Earn ₹${minimumPayoutCredits - referralCredits} more to request a transfer.',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const ReferralsScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.group_rounded, size: 16),
                    label: const Text(
                      'Your Referrals',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: referralAccent.withAlpha(128),
                        width: 1,
                      ),
                      foregroundColor: referralAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Referral code box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.line5,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line10, width: 1),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.discount_outlined,
                        size: 16,
                        color: Color(0xFFE8A87C),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Your Code: ',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      Text(
                        referralCode,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: referralAccent,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: referralCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text(
                                'Referral code copied!',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                              backgroundColor: const Color(0xFF2D7A4F),
                              duration: const Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8A87C).withAlpha(38),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.copy_rounded,
                                size: 12,
                                color: Color(0xFFE8A87C),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Copy',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFE8A87C),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final link = Uri.https(
                        'www.alliancematrimony.online',
                        '/membership.html',
                        {'referral_code': referralCode},
                      ).toString();
                      Share.share(
                        'Join Alliance Matrimony using my referral code $referralCode. $link',
                        subject: 'Referral code for Alliance Matrimony',
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text(
                      'Share Referral Link',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: const Color(0xFFE8A87C).withAlpha(128),
                        width: 1,
                      ),
                      foregroundColor: const Color(0xFFE8A87C),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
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

  Future<void> _openPayoutPage(BuildContext context) async {
    await launchUrl(
      Uri.parse('https://www.alliancematrimony.online/payouts.html'),
      mode: LaunchMode.externalApplication,
    );
  }

  Widget _buildStatCard(
    String value,
    String label,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.line5,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line10, width: 1),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: const Color(0xFFE8A87C)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 9,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
    return Expanded(
      child: onTap == null ? card : GestureDetector(onTap: onTap, child: card),
    );
  }
}

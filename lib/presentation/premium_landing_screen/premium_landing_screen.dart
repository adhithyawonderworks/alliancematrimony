import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/premium_purchase_config.dart';
import '../../services/payu_payment_service.dart';
import '../../services/play_purchase_service.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class PremiumLandingScreen extends StatefulWidget {
  const PremiumLandingScreen({super.key});

  @override
  State<PremiumLandingScreen> createState() => _PremiumLandingScreenState();
}

class _PremiumLandingScreenState extends State<PremiumLandingScreen> {
  bool _isStartingPayment = false;
  final _play = PlayPurchaseService.instance;
  bool get _usePlay => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_usePlay) _play.loadProduct();
  }

  Future<void> _startPayment({String? promoCode}) async {
    setState(() => _isStartingPayment = true);
    void showMessage(String message) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }

    await PayuPaymentService().pay(
      context: context,
      promoCode: promoCode,
      onFailure: showMessage,
    );
    if (mounted) setState(() => _isStartingPayment = false);
  }

  Future<void> _openMembershipDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Membership details',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Five years of full access to member profiles, photos, and chat.',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  height: 1.5,
                  color: AppColors.textSoft,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _usePlay
                    ? 'Standard membership: 5 years  ·  ${_play.product?.price ?? 'Price unavailable'}'
                    : 'Standard membership: 5 years  ·  ₹1,199',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF5D76E),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    if (_usePlay) {
                      _play.buy();
                    } else {
                      _startPayment();
                    }
                  },
                  child: const Text('Continue to payment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusOnly(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppColors.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Account',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'This feature is not available on your account.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              color: AppColors.muted,
              height: 1.6,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kCanPurchasePremium) return _buildStatusOnly(context);
    if (_usePlay) {
      return AnimatedBuilder(
        animation: _play,
        builder: (context, _) => _buildPlans(context),
      );
    }
    return _buildPlans(context);
  }

  Widget _buildPlans(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppColors.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'View Plans',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFC8556A), Color(0xFFE8A87C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    size: 48,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Alliance Matrimony Premium',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Review the membership benefits and terms before continuing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    color: AppColors.muted,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.isLight
                        ? AppColors.surfaceHigh
                        : const Color(0xFF241923),
                    border: Border.all(
                      color: AppColors.isLight
                          ? AppColors.border
                          : const Color(0xFF765044),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A WOMEN-LED INITIATIVE BY',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.isLight
                              ? const Color(0xFF8A4B18)
                              : const Color(0xFFE8A87C),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Thejaswi T.',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.isLight
                              ? const Color(0xFF795300)
                              : const Color(0xFFF5D76E),
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        "Alliance Matrimony is the first-ever matrimony service fully designed by women, for women's empowerment. Every membership supports our future activities. Please support us.",
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  _usePlay
                      ? '5 YEARS OF FULL ACCESS  ·  ${_play.product?.price ?? 'Price unavailable'}'
                      : '5 YEARS OF FULL ACCESS  ·  ₹1,199',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isStartingPayment ||
                            (_usePlay && (_play.loading || _play.purchasing || _play.product == null))
                        ? null
                        : _openMembershipDetails,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFC8556A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isStartingPayment || (_usePlay && (_play.loading || _play.purchasing))
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'View membership details',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                if (_usePlay && _play.message != null) ...[
                  const SizedBox(height: 12),
                  Text(_play.message!, textAlign: TextAlign.center),
                ],
                if (_usePlay && _play.product == null && !_play.loading)
                  TextButton(
                    onPressed: _play.loadProduct,
                    child: const Text('Retry loading price'),
                  ),
                if (_usePlay)
                  TextButton(
                    onPressed: _play.retryPendingPurchases,
                    child: const Text('Retry pending purchases'),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

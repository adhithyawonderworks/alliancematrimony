import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/premium_purchase_config.dart';
import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class PremiumPurchasesScreen extends StatefulWidget {
  const PremiumPurchasesScreen({super.key});

  @override
  State<PremiumPurchasesScreen> createState() => _PremiumPurchasesScreenState();
}

class _PremiumPurchasesScreenState extends State<PremiumPurchasesScreen> {
  final SupabaseService _supabase = SupabaseService.instance;

  List<Map<String, dynamic>> _purchases = [];
  Map<String, dynamic>? _activePurchase;
  Map<String, dynamic>? _profile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _supabase.fetchPurchases(),
      _supabase.fetchActivePurchase(),
      _supabase.fetchProfile(),
    ]);
    if (mounted) {
      setState(() {
        _purchases = results[0] as List<Map<String, dynamic>>;
        _activePurchase = results[1] as Map<String, dynamic>?;
        _profile = results[2] as Map<String, dynamic>?;
        _isLoading = false;
      });
    }
  }

  String _formatDate(String? isoString) {
    if (isoString == null) return '—';
    try {
      final dt = DateTime.parse(isoString).toLocal();
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return '—';
    }
  }

  bool _isExpiringSoon(String? isoString) {
    if (isoString == null) return false;
    try {
      final dt = DateTime.parse(isoString);
      return dt.difference(DateTime.now()).inDays <= 90;
    } catch (_) {
      return false;
    }
  }

  bool _isExpired(String? isoString) {
    if (isoString == null) return false;
    try {
      return DateTime.parse(isoString).isBefore(DateTime.now());
    } catch (_) {
      return false;
    }
  }

  bool get _hasActiveMembership =>
      _activePurchase != null &&
      !_isExpired(_activePurchase?['valid_until'] as String?);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Expanded(
              child: _isLoading
                  ? _buildLoadingState()
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      color: const Color(0xFFC8556A),
                      backgroundColor: AppColors.surface,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                        children: [
                          _buildSubscriptionStatusCard(),
                          const SizedBox(height: 24),
                          if (!_hasActiveMembership)
                            _buildPurchaseHistorySection(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line10),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: AppColors.textSoft,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Membership Details',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              Text(
                'Your membership status and validity',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionStatusCard() {
    final isActive = _hasActiveMembership;
    final validUntil = _activePurchase?['valid_until'] as String?;
    final purchasedAt = _activePurchase?['purchased_at'] as String?;
    final expiringSoon = _isExpiringSoon(validUntil);
    const gold = Color(0xFFF5D76E);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isActive
              ? [const Color(0xFF5B4518), const Color(0xFF30230D)]
              : [AppColors.surfaceHigh, AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? const Color(0xFFD6AE43) : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isActive ? Icons.verified_rounded : Icons.lock_outline_rounded,
                color: isActive ? gold : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isActive ? 'You are a Pro Member' : 'No Active Subscription',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isActive ? gold : AppColors.textSoft,
                  ),
                ),
              ),
              if (isActive)
                Text(
                  expiringSoon ? 'EXPIRING SOON' : 'PRO MEMBER',
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: gold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isActive
                ? 'Full access to all profiles and chat'
                : 'No active membership on this account',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: AppColors.textSoft,
            ),
          ),
          if (isActive) ...[
            const SizedBox(height: 18),
            _buildInfoRow(Icons.calendar_today_rounded, 'From', _formatDate(purchasedAt), gold),
            const SizedBox(height: 10),
            _buildInfoRow(Icons.event_rounded, 'To', _formatDate(validUntil), gold),
            const SizedBox(height: 10),
            if (_activePurchase?['purchase_type'] == 'play_5_years')
              _buildInfoRow(Icons.access_time_rounded, 'Validity', '5 Years', gold),
          ] else if (kCanPurchasePremium) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => context.push(AppRoutes.premiumLandingScreen),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC8556A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('View membership details'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value,
    Color iconColor,
  ) {
    return Row(
      children: [
        Icon(icon, size: 14, color: iconColor),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            color: AppColors.muted,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSoft,
          ),
        ),
      ],
    );
  }

  Widget _buildPurchaseHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Purchase History',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const Spacer(),
            if (_purchases.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_purchases.length} ${_purchases.length == 1 ? 'record' : 'records'}',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    color: AppColors.muted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_purchases.isEmpty)
          _buildEmptyPurchases()
        else
          ...List.generate(_purchases.length, (i) {
            return _buildPurchaseCard(_purchases[i]);
          }),
      ],
    );
  }

  Widget _buildPurchaseCard(Map<String, dynamic> purchase) {
    final purchasedAt = purchase['purchased_at'] as String?;
    final validUntil = purchase['valid_until'] as String?;
    final isPlay = purchase['purchase_type'] == 'play_5_years';
    final amount = purchase['amount_inr'] as int? ?? 500;
    final invoiceNumber = purchase['invoice_number'] as String? ?? '';
    final isActive = purchase['is_active'] as bool? ?? false;
    final expired = _isExpired(validUntil);
    final statusColor = isActive && !expired
        ? const Color(0xFF4ADE80)
        : AppColors.muted;
    final statusLabel = isActive && !expired ? 'Active' : 'Expired';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive && !expired
              ? const Color(0xFF2D7A4F).withAlpha(80)
              : AppColors.surfaceHigh,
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
                    gradient: const LinearGradient(
                      colors: [Color(0xFFC8556A), Color(0xFFE8A87C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPlay ? 'Full Access — 5 Years' : 'Full Access',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      Text(
                        _formatDate(purchasedAt),
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor.withAlpha(80)),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh.withAlpha(120),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  _buildDetailRow('Amount Paid', isPlay ? 'See Google Play receipt' : '₹$amount'),
                  const SizedBox(height: 6),
                  _buildDetailRow('Valid Until', _formatDate(validUntil)),
                  if (invoiceNumber.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildDetailRow('Invoice No.', invoiceNumber),
                  ],
                ],
              ),
            ),
            if (invoiceNumber.isNotEmpty) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _downloadInvoice(purchase),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC8556A).withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFC8556A).withAlpha(80),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.download_rounded,
                        size: 14,
                        color: Color(0xFFC8556A),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Download Invoice',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFC8556A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            color: AppColors.muted,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSoft,
          ),
        ),
      ],
    );
  }

  Future<void> _downloadInvoice(Map<String, dynamic> purchase) async {
    final invoiceNumber = purchase['invoice_number'] as String? ?? '';
    final purchasedAt = purchase['purchased_at'] as String?;
    final validUntil = purchase['valid_until'] as String?;
    final amount = purchase['amount_inr'] as int? ?? 500;
    final email = _supabase.currentUserEmail ?? 'Not available';
    final phone = (_profile?['phone'] ?? '').toString().trim();
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Padding(
          padding: const pw.EdgeInsets.all(36),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'ALLIANCE MATRIMONY',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text('INVOICE', style: const pw.TextStyle(fontSize: 14)),
              pw.Divider(height: 28),
              _invoiceRow('Invoice No.', invoiceNumber),
              _invoiceRow('Purchase Date', _formatDate(purchasedAt)),
              _invoiceRow('Valid Until', _formatDate(validUntil)),
              _invoiceRow('Plan', 'Full Access (2 Years)'),
              _invoiceRow('Amount Paid', 'INR $amount'),
              pw.SizedBox(height: 20),
              pw.Text(
                'Customer details',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              _invoiceRow('Signup email', email),
              _invoiceRow(
                'Signup phone',
                phone.isEmpty ? 'Not available' : phone,
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Text('Thank you for your purchase.'),
            ],
          ),
        ),
      ),
    );

    try {
      final safeInvoiceNumber = invoiceNumber.isEmpty
          ? 'alliance-matrimony'
          : invoiceNumber.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      await Printing.sharePdf(
        bytes: await document.save(),
        filename: 'invoice-$safeInvoiceNumber.pdf',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share the invoice: $error')),
      );
    }
  }

  pw.Widget _invoiceRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 130,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
          ),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPurchases() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 32,
              color: AppColors.muted2,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No purchases yet',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textSoft,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your purchase history will appear here after upgrading to premium.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: AppColors.muted2,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
      children: [
        _buildSkeletonBox(height: 200),
        const SizedBox(height: 24),
        _buildSkeletonBox(height: 20, width: 140),
        const SizedBox(height: 12),
        _buildSkeletonBox(height: 140),
        const SizedBox(height: 12),
        _buildSkeletonBox(height: 140),
      ],
    );
  }

  Widget _buildSkeletonBox({double height = 80, double? width}) {
    return Container(
      height: height,
      width: width,
      margin: const EdgeInsets.only(bottom: 0),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
      ),
    );
  }
}
